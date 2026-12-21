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
  buildStandingsDoc,
  buildTallyDoc,
  computeTally,
  finalMatchState,
  type VotingTally,
  votingPaths,
} from "./tournament-voting-data";
import {nextPhase, pickWinners, sameFields, votingClosedMessage, type VotingPhase} from "./tournament-voting-logic";
import {isActivePhase} from "./tournament-voting-ops";

/**
 * Ciclo de vida da votação do destaque: fechar (pela final ou pela rede de
 * segurança da meia-noite) e a recontagem de cada minuto, que atualiza a
 * parcial, entra na reta final e anuncia sozinha 2 h depois do fechamento.
 * Toda transição relê a fase numa transação: trigger e agendador correndo
 * juntos nunca fecham duas vezes nem reabrem. A abertura é `openCategoryVoting`.
 */

export type LifecycleDeps = {
  deliver: (input: DeliverNotificationInput) => Promise<unknown>;
  now: () => number;
};

const defaultLifecycleDeps: LifecycleDeps = {deliver: deliverNotificationToUser, now: () => Date.now()};

const RECOUNT_PHASES: readonly VotingPhase[] = ["open", "final_stretch", "closed"];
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
  const closedAt = Timestamp.fromMillis(deps.now());
  const extra = {closedBy: by, closedAt};
  const preTally = await computeTally(db, projectId, tournamentId, categoryId);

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
    finalTally = await computeTally(db, projectId, tournamentId, categoryId);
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
): Promise<boolean> {
  return (await applyActiveRecount(db, tournamentId, categoryId, tally, phase)) !== "inactive";
}

async function applyActiveRecount(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  phase: "open" | "final_stretch",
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
    if (tallyChanged) tx.set(tallyRef, tallyDoc);
    return standingsChanged || tallyChanged ? "written" : "same";
  });
}

export type RecountOutcome = "updated" | "unchanged" | "closed" | "announced" | "skipped";

async function overAtMsOf(db: Firestore, tournamentId: string): Promise<number | null> {
  const endAt = millis((await db.doc(`tournaments/${tournamentId}`).get()).get("endAt"));
  return endAt === null ? null : tournamentOverAtMs(endAt);
}

/** Um passo do ciclo de vida para uma categoria, conforme `nextPhase`. */
export async function recountCategoryVoting(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  deps: LifecycleDeps = defaultLifecycleDeps,
): Promise<RecountOutcome> {
  const snap = await db.doc(votingPaths(tournamentId).standings(categoryId)).get();
  const phase = snap.get("phase") as VotingPhase | undefined;
  const nowMs = deps.now();
  const idle = {bracketPublished: true, finalHasBothTeams: false, finalCompleted: false, overAtMs: null};

  if (phase === "closed") {
    const next = nextPhase({...idle, phase, nowMs, closedAtMs: millis(snap.get("closedAt"))});
    if (next !== "announced") return "unchanged";
    await announceCategoryVoting(db, projectId, tournamentId, categoryId, "auto", {deliver: deps.deliver});
    return "announced";
  }
  if (!phase || !isActivePhase(phase)) return "skipped";

  const [final, overAtMs] = await Promise.all([
    finalMatchState(db, projectId, tournamentId, categoryId),
    overAtMsOf(db, tournamentId),
  ]);
  const next = nextPhase({
    phase,
    bracketPublished: true,
    finalHasBothTeams: final.hasBothTeams,
    finalCompleted: final.completed,
    nowMs,
    overAtMs,
    closedAtMs: null,
  });
  if (next === "closed") {
    const closed = await closeCategoryVoting(
      db, projectId, tournamentId, categoryId, final.completed ? "final" : "deadline", deps);
    return closed ? "closed" : "unchanged";
  }
  const tally = await computeTally(db, projectId, tournamentId, categoryId);
  const written = await applyActiveRecount(db, tournamentId, categoryId, tally, next as "open" | "final_stretch");
  return written === "written" ? "updated" : "unchanged";
}

export type RecountStats = {processed: number; updated: number; closed: number; announced: number; failed: number};

/** Todas as categorias em andamento; o erro de uma não para as outras. */
export async function runTournamentVotingRecount(
  db: Firestore,
  projectId: string,
  deps: LifecycleDeps = defaultLifecycleDeps,
): Promise<RecountStats> {
  const snap = await db.collectionGroup("votingStandings").where("phase", "in", RECOUNT_PHASES).get();
  const stats: RecountStats = {processed: 0, updated: 0, closed: 0, announced: 0, failed: 0};
  const targets = snap.docs
    .map((d) => ({tournamentId: d.ref.parent.parent?.id ?? "", categoryId: d.id}))
    .filter((t) => t.tournamentId !== "");
  for (let i = 0; i < targets.length; i += RECOUNT_CONCURRENCY) {
    const chunk = targets.slice(i, i + RECOUNT_CONCURRENCY);
    const results = await Promise.allSettled(chunk.map((t) =>
      recountCategoryVoting(db, projectId, t.tournamentId, t.categoryId, deps)));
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
    if (stats.processed > 0) logger.info("tournamentVotingRecount", stats);
  },
);
