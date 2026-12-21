import {getFirestore, Timestamp, type Firestore} from "firebase-admin/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import * as logger from "firebase-functions/logger";
import {EVENT_TIME_ZONE} from "./event-timezone";
import {getFirebaseProjectId} from "./firebase-paths";
import {
  deliverNotificationToUser,
  type DeliverNotificationInput,
  WEB_PUSH_PRIVATE_KEY,
  WEB_PUSH_PUBLIC_KEY,
  WEB_PUSH_SUBJECT,
} from "./notification-delivery";
import {organizerTournamentNotificationLinks} from "./organizer-notification-links";
import {tournamentManagerUids} from "./tournament-acl";
import {findCategory} from "./tournament-registration-guards";
import {tournamentOverAtMs} from "./tournament-review-window";
import {announceCategoryVoting} from "./tournament-voting-announce";
import {
  ballotWatermark,
  buildStandingsDoc,
  buildTallyDoc,
  computeTally,
  finalStateFromMatches,
  loadCategoryMatches,
  type VotingMatchData,
  type VotingTally,
  votingPaths,
} from "./tournament-voting-data";
import {
  nextPhase,
  pickWinners,
  placementFromMatches,
  recountKey,
  sameFields,
  votingClosedMessage,
  type VotingPhase,
} from "./tournament-voting-logic";
import {
  cancelledStandings,
  isActivePhase,
  isBracketCompleted,
  isBracketPublished,
  openCategoryVoting,
  writeIfPhase,
} from "./tournament-voting-ops";

/**
 * Ciclo de vida da votação do destaque: fechar (pela final ou pela rede de
 * segurança da meia-noite) e a recontagem de cada minuto, que atualiza a
 * parcial, entra na reta final e anuncia sozinha 2 h depois do fechamento.
 * Toda transição relê a fase numa transação: trigger e agendador correndo
 * juntos nunca fecham duas vezes nem reabrem. A abertura é `openCategoryVoting`
 * (na publicação da chave; a recontagem cura quem ficou em `waiting`).
 */

export type LifecycleDeps = {
  deliver: (input: DeliverNotificationInput) => Promise<unknown>;
  now: () => number;
  /** Injetáveis para os testes contarem leituras; ausentes = implementação real. */
  loadMatches?: typeof loadCategoryMatches;
  computeTally?: typeof computeTally;
};

const defaultLifecycleDeps: LifecycleDeps = {deliver: deliverNotificationToUser, now: () => Date.now()};

/**
 * Refaz a apuração completa ao menos a cada 15 min mesmo sem voto novo: pega
 * mudança de elenco ou de nome/foto no perfil, que a marca d'água não enxerga.
 */
export const RECOUNT_REFRESH_MS = 15 * 60 * 1000;

const RECOUNT_PHASES: readonly VotingPhase[] = ["waiting", "open", "final_stretch", "closed"];
const RECOUNT_CONCURRENCY = 5;
const STANDINGS_FIELDS = [
  "phase", "awardLabel", "prizeText", "candidateCount", "voterCount", "candidates",
  "leaders", "othersCount", "othersPct",
] as const;
const TALLY_FIELDS = [
  "rows", "totalPoints", "athleteVoters", "athleteTotal", "publicVoters", "newAccountVoters",
  "winnerUids", "sharedPrize", "closedBy", "closedAt",
] as const;

function str(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

function millis(v: unknown): number | null {
  return v instanceof Timestamp ? v.toMillis() : null;
}

/** Base do standings a partir do doc atual: rótulo e prêmio são editáveis pela gestão até fechar. */
function baseFrom(current: Record<string, unknown>, phase: VotingPhase, closedAt: Timestamp | null) {
  return {
    phase,
    awardLabel: str(current.awardLabel),
    prizeText: str(current.prizeText),
    openedAt: (current.openedAt as Timestamp | null | undefined) ?? null,
    closedAt,
    announcedAt: null,
  };
}

/**
 * `open`/`final_stretch` → `closed`, com o tally final em `votingTallies` e o
 * standings público só com candidatos (sem números). Devolve `true` só na
 * chamada que fechou; depois avisa a gestão (best-effort).
 */
export async function closeCategoryVoting(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  by: "final" | "deadline",
  deps: LifecycleDeps = defaultLifecycleDeps,
): Promise<boolean> {
  const paths = votingPaths(tournamentId);
  const standingsRef = db.doc(paths.standings(categoryId));
  const tallyRef = db.doc(paths.tallies(categoryId));
  // Final de torneio sem votação (o caso comum) não paga a apuração.
  if (!isActivePhase((await standingsRef.get()).get("phase"))) return false;
  const tallyOf = deps.computeTally ?? computeTally;
  const closedAt = Timestamp.fromMillis(deps.now());
  const extra = {closedBy: by, closedAt};
  const preTally = await tallyOf(db, projectId, tournamentId, categoryId);

  const awardLabel = await db.runTransaction(async (tx) => {
    const snap = await tx.get(standingsRef);
    if (!snap.exists || !isActivePhase(snap.get("phase"))) return null;
    const base = baseFrom(snap.data() as Record<string, unknown>, "closed", closedAt);
    tx.set(standingsRef, buildStandingsDoc(tournamentId, categoryId, preTally, base));
    tx.set(tallyRef, buildTallyDoc(preTally, extra));
    return base.awardLabel;
  });
  if (awardLabel === null) return false;
  logger.info(`votação ${tournamentId}/${categoryId} fechada (${by})`);

  // Um voto pode ter entrado entre a leitura e o fechamento; depois de `closed` nenhum entra.
  let finalTally = preTally;
  try {
    finalTally = await tallyOf(db, projectId, tournamentId, categoryId);
    await tallyRef.set(buildTallyDoc(finalTally, extra));
  } catch (err) {
    logger.error(`votação ${tournamentId}/${categoryId}: falha na apuração final`, err);
  }
  await notifyClosed(db, tournamentId, categoryId, awardLabel, finalTally, deps);
  return true;
}

async function notifyClosed(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  awardLabel: string,
  tally: VotingTally,
  deps: LifecycleDeps,
): Promise<void> {
  try {
    const tournament = (await db.doc(`tournaments/${tournamentId}`).get()).data() ?? {};
    const category = findCategory(tournament, categoryId);
    const {winnerUids, sharedPrize} = pickWinners(tally.rows);
    const names = new Map(tally.rows.map((r) => [r.uid, r.name]));
    const message = votingClosedMessage({
      awardLabel,
      categoryName: str(category?.categoryName) || str(category?.name) || categoryId,
      winnerNames: winnerUids.map((uid) => names.get(uid) ?? ""),
      sharedPrize,
    });
    // `url` é rota do app (o tipo decide a tela da votação); a do portal vai em `webUrl`.
    const data = {
      tournamentId,
      categoryId,
      url: organizerTournamentNotificationLinks(tournamentId).url,
      webUrl: `/painel/eventos/${tournamentId}/destaque/${categoryId}`,
    };
    const managers = await tournamentManagerUids(db, tournamentId, tournament);
    const results = await Promise.allSettled(managers.map((userId) =>
      deps.deliver({userId, ...message, type: "tournament_voting_closed", data})));
    results.forEach((r, i) => {
      if (r.status === "rejected") {
        logger.warn(`votação ${tournamentId}/${categoryId}: aviso de fechamento para ${managers[i]} falhou`, r.reason);
      }
    });
  } catch (err) {
    logger.warn(`votação ${tournamentId}/${categoryId}: aviso de fechamento falhou`, err);
  }
}

/**
 * Parcial pública + apuração da gestão de uma categoria ativa. Relê a fase na
 * transação: se fechou entre a leitura dos votos e a escrita, não grava nada
 * (`false`). Conteúdo igual ao atual não é regravado.
 */
export async function writeActiveStandings(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  phase: "open" | "final_stretch",
  stamp?: RecountStamp,
): Promise<boolean> {
  return (await applyActiveRecount(db, tournamentId, categoryId, tally, phase, stamp)) !== "inactive";
}

/** Marca gravada no tally (só gestão lê): com ela a próxima recontagem sabe se há algo novo. */
export type RecountStamp = {key: string; nowMs: number};

async function applyActiveRecount(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  phase: "open" | "final_stretch",
  stamp?: RecountStamp,
): Promise<"inactive" | "same" | "written"> {
  const paths = votingPaths(tournamentId);
  const standingsRef = db.doc(paths.standings(categoryId));
  const tallyRef = db.doc(paths.tallies(categoryId));
  return db.runTransaction(async (tx) => {
    const [standingsSnap, tallySnap] = await Promise.all([tx.get(standingsRef), tx.get(tallyRef)]);
    if (!standingsSnap.exists || !isActivePhase(standingsSnap.get("phase"))) return "inactive";
    const current = standingsSnap.data() as Record<string, unknown>;
    const standings = buildStandingsDoc(tournamentId, categoryId, tally, baseFrom(current, phase, null));
    const tallyDoc = buildTallyDoc(tally, {closedBy: null, closedAt: null});
    // `set` completo: números de `open` nunca sobram em `final_stretch` (campo a mais = diferente).
    const standingsChanged = !sameFields(current, standings, STANDINGS_FIELDS);
    const tallyChanged = !sameFields(tallySnap.data(), tallyDoc, TALLY_FIELDS);
    if (standingsChanged) tx.set(standingsRef, standings);
    // Com marca, o tally sempre grava: só se chega aqui com voto novo, fase nova ou refresh vencido.
    if (tallyChanged || stamp) {
      tx.set(tallyRef, stamp ?
        {...tallyDoc, recountKey: stamp.key, recountedAt: Timestamp.fromMillis(stamp.nowMs)} :
        tallyDoc);
    }
    return standingsChanged || tallyChanged ? "written" : "same";
  });
}

export type RecountOutcome = "updated" | "unchanged" | "closed" | "announced" | "cancelled" | "skipped";

/**
 * Torneio apagado com votação ativa nunca progrediria: vira `cancelled` (doc
 * mínimo, ruling T4-b) e sai da consulta, em vez de custar leitura todo minuto.
 */
async function cancelOrphan(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  current: Record<string, unknown>,
): Promise<RecountOutcome> {
  const ref = db.doc(votingPaths(tournamentId).standings(categoryId));
  const label = {awardLabel: str(current.awardLabel), prizeText: str(current.prizeText)};
  const cancelled = await writeIfPhase(db, ref, ["open", "final_stretch"],
    {mode: "set", data: cancelledStandings(tournamentId, categoryId, label)});
  if (cancelled) logger.warn(`votação ${tournamentId}/${categoryId}: torneio não existe; votação cancelada`);
  return cancelled ? "cancelled" : "unchanged";
}

/** Nada mudou desde a última apuração gravada (mesma marca, mesma fase, refresh em dia). */
async function upToDate(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  storedPhase: VotingPhase,
  next: VotingPhase,
  key: string,
  nowMs: number,
): Promise<boolean> {
  if (storedPhase !== next) return false;
  const tally = await db.doc(votingPaths(tournamentId).tallies(categoryId)).get();
  const recountedAtMs = millis(tally.get("recountedAt"));
  return tally.get("recountKey") === key && recountedAtMs !== null && nowMs - recountedAtMs < RECOUNT_REFRESH_MS;
}

async function recountActive(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  current: Record<string, unknown>,
  deps: LifecycleDeps,
): Promise<RecountOutcome> {
  const phase = current.phase as VotingPhase;
  const nowMs = deps.now();
  // Partidas lidas uma vez: decidem a fase, entram na chave e na apuração.
  const [tournamentSnap, matches] = await Promise.all([
    db.doc(`tournaments/${tournamentId}`).get(),
    (deps.loadMatches ?? loadCategoryMatches)(db, projectId, tournamentId, categoryId),
  ]);
  if (!tournamentSnap.exists) return cancelOrphan(db, tournamentId, categoryId, current);

  const final = finalStateFromMatches(matches);
  const endAt = millis(tournamentSnap.get("endAt"));
  const next = nextPhase({
    phase,
    bracketPublished: true,
    finalHasBothTeams: final.hasBothTeams,
    finalCompleted: final.completed,
    nowMs,
    overAtMs: endAt === null ? null : tournamentOverAtMs(endAt),
    closedAtMs: null,
  });
  if (next === "closed") {
    const closed = await closeCategoryVoting(
      db, projectId, tournamentId, categoryId, final.completed ? "final" : "deadline", deps);
    return closed ? "closed" : "unchanged";
  }
  const active = next as "open" | "final_stretch";
  const key = await keyFor(db, tournamentId, categoryId, active, matches);
  if (await upToDate(db, tournamentId, categoryId, phase, active, key, nowMs)) return "unchanged";

  const tally = await (deps.computeTally ?? computeTally)(db, projectId, tournamentId, categoryId, matches);
  const written = await applyActiveRecount(db, tournamentId, categoryId, tally, active, {key, nowMs});
  return written === "written" ? "updated" : "unchanged";
}

async function keyFor(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  phase: VotingPhase,
  matches: readonly VotingMatchData[],
): Promise<string> {
  const watermark = await ballotWatermark(db, tournamentId, categoryId);
  return recountKey({
    phase,
    latestBallotMs: watermark.latestMs,
    ballotCount: watermark.count,
    placement: placementFromMatches(matches),
  });
}

/** Um passo do ciclo de vida para uma categoria, conforme `nextPhase`. */
export async function recountCategoryVoting(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  deps: LifecycleDeps = defaultLifecycleDeps,
  standings?: Record<string, unknown>,
): Promise<RecountOutcome> {
  // A consulta do agendador já traz o doc; sem ele (chamada avulsa), lê.
  const current = standings ??
    (await db.doc(votingPaths(tournamentId).standings(categoryId)).get()).data() ?? {};
  const phase = current.phase as VotingPhase | undefined;
  const nowMs = deps.now();
  const idle = {bracketPublished: true, finalHasBothTeams: false, finalCompleted: false, overAtMs: null};

  if (phase === "closed") {
    const next = nextPhase({...idle, phase, nowMs, closedAtMs: millis(current.closedAt)});
    if (next !== "announced") return "unchanged";
    await announceCategoryVoting(db, projectId, tournamentId, categoryId, "auto", {deliver: deps.deliver});
    return "announced";
  }
  if (!phase || !isActivePhase(phase)) return "skipped";
  return recountActive(db, projectId, tournamentId, categoryId, current, deps);
}

export type RecountStats = {
  processed: number; updated: number; closed: number; announced: number; cancelled: number; failed: number;
  /** `waiting` curadas: abertas (chave publicada) ou removidas (chave concluída, nunca abre). */
  opened: number; dropped: number;
};

type RecountTarget = {tournamentId: string; categoryId: string; data: Record<string, unknown>};

/**
 * Rede de segurança da abertura: `waiting` com a chave já publicada abre aqui
 * (a abertura inline na publicação da chave pode ter falhado). Com a chave já
 * concluída, nunca abre (ruling T4-a): o doc sai, em vez de mostrar "Aguardando
 * a chave" para sempre. Barato: um doc de torneio por torneio, e
 * `openCategoryVoting` só roda para quem já está publicada.
 */
async function healWaiting(
  db: Firestore,
  projectId: string,
  targets: readonly RecountTarget[],
  stats: RecountStats,
): Promise<void> {
  const byTournament = new Map<string, RecountTarget[]>();
  for (const t of targets) byTournament.set(t.tournamentId, [...(byTournament.get(t.tournamentId) ?? []), t]);
  for (const [tournamentId, list] of byTournament) {
    try {
      const snap = await db.doc(`tournaments/${tournamentId}`).get();
      if (!snap.exists) continue;
      const tournament = snap.data() as Record<string, unknown>;
      for (const {categoryId} of list) {
        if (isBracketPublished(tournament, categoryId)) {
          if (await openCategoryVoting(db, projectId, tournamentId, categoryId)) {
            stats.opened += 1;
            logger.info(`votação ${tournamentId}/${categoryId}: aberta pela recontagem (estava em waiting)`);
          }
        } else if (isBracketCompleted(tournament, categoryId)) {
          const ref = db.doc(votingPaths(tournamentId).standings(categoryId));
          if (await writeIfPhase(db, ref, ["waiting"], {mode: "delete"})) stats.dropped += 1;
        }
      }
    } catch (err) {
      stats.failed += 1;
      logger.error(`votação ${tournamentId}: cura das categorias em waiting falhou`, err);
    }
  }
}

/** Todas as categorias em andamento; o erro de uma não para as outras. */
export async function runTournamentVotingRecount(
  db: Firestore,
  projectId: string,
  deps: LifecycleDeps = defaultLifecycleDeps,
): Promise<RecountStats> {
  const snap = await db.collectionGroup("votingStandings").where("phase", "in", RECOUNT_PHASES).get();
  const stats: RecountStats = {
    processed: 0, updated: 0, closed: 0, announced: 0, cancelled: 0, failed: 0, opened: 0, dropped: 0,
  };
  const all: RecountTarget[] = snap.docs
    .map((d) => ({tournamentId: d.ref.parent.parent?.id ?? "", categoryId: d.id, data: d.data()}))
    .filter((t) => t.tournamentId !== "");
  await healWaiting(db, projectId, all.filter((t) => t.data.phase === "waiting"), stats);
  const targets = all.filter((t) => t.data.phase !== "waiting");
  for (let i = 0; i < targets.length; i += RECOUNT_CONCURRENCY) {
    const chunk = targets.slice(i, i + RECOUNT_CONCURRENCY);
    const results = await Promise.allSettled(chunk.map((t) =>
      recountCategoryVoting(db, projectId, t.tournamentId, t.categoryId, deps, t.data)));
    results.forEach((r, j) => {
      stats.processed += 1;
      if (r.status === "rejected") {
        stats.failed += 1;
        logger.error(`votação ${chunk[j].tournamentId}/${chunk[j].categoryId}: recontagem falhou`, r.reason);
        return;
      }
      if (r.value === "updated") stats.updated += 1;
      if (r.value === "closed") stats.closed += 1;
      if (r.value === "announced") stats.announced += 1;
      if (r.value === "cancelled") stats.cancelled += 1;
    });
  }
  return stats;
}

/**
 * Todo minuto. Os secrets de Web Push fazem os avisos do anúncio automático e
 * do fechamento pela meia-noite chegarem também no navegador. A chave de
 * lançamento só barra ligar votação: a que já está rodando vai até o fim.
 */
export const tournamentVotingRecount = onSchedule(
  {
    schedule: "* * * * *",
    timeZone: EVENT_TIME_ZONE,
    timeoutSeconds: 120,
    secrets: [WEB_PUSH_PUBLIC_KEY, WEB_PUSH_PRIVATE_KEY, WEB_PUSH_SUBJECT],
  },
  async () => {
    const stats = await runTournamentVotingRecount(getFirestore(), getFirebaseProjectId());
    if (stats.processed > 0 || stats.opened > 0 || stats.dropped > 0 || stats.failed > 0) {
      logger.info("tournamentVotingRecount", stats);
    }
  },
);
