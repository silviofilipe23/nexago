import type {Firestore, Timestamp} from "firebase-admin/firestore";
import {FieldValue} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {dayKeyFromEventDate, dayKeyFromStoredEventDate} from "./event-timezone";
import {tournamentSportToLevelSportCode} from "./category-level-eligibility";
import {deliverNotificationToUser, type DeliverNotificationInput} from "./notification-delivery";
import {findCategory} from "./tournament-registration-guards";
import {publicLeaders, type Candidate, type TallyRow} from "./tournament-voting-logic";
import {computeTally, votingPaths, writeTally} from "./tournament-voting-data";
import {votingError} from "./tournament-voting-ops";

/**
 * Anúncio do destaque: `closed` → `announced` a partir do `votingTallies` gravado
 * no fechamento (ruling T4-b), selo `votingAwards` por vencedor e avisos.
 * Push é best-effort: falha de entrega só vai para o log.
 */

export type AnnounceDeps = {
  deliver: (input: DeliverNotificationInput) => Promise<unknown>;
};

const defaultAnnounceDeps: AnnounceDeps = {deliver: deliverNotificationToUser};
const PUSH_BATCH = 20;

type StoredTally = {
  rows: TallyRow[];
  winnerUids: string[];
  sharedPrize: boolean;
  athleteVoters: number;
  athleteTotal: number;
  publicVoters: number;
  closedAt: Timestamp | null;
};

type Winner = {uid: string; name: string; photoUrl: string | null; teamLabel: string; pct: number};

type Announcement = {
  winners: Winner[];
  sharedPrize: boolean;
  awardLabel: string;
  categoryName: string;
  tournamentName: string;
};

function num(v: unknown): number {
  return typeof v === "number" && Number.isFinite(v) ? v : 0;
}

function str(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

function parseTally(raw: Record<string, unknown> | undefined): StoredTally {
  const d = raw ?? {};
  return {
    rows: Array.isArray(d.rows) ? d.rows as TallyRow[] : [],
    winnerUids: Array.isArray(d.winnerUids) ? (d.winnerUids as unknown[]).map(String) : [],
    sharedPrize: d.sharedPrize === true,
    athleteVoters: num(d.athleteVoters),
    athleteTotal: num(d.athleteTotal),
    publicVoters: num(d.publicVoters),
    closedAt: (d.closedAt as Timestamp | null | undefined) ?? null,
  };
}

/** "Como ficou": top 3 + "Outros N" agregado. */
function finalRowsOf(rows: readonly TallyRow[]): {uid: string; name: string; pct: number}[] {
  const {leaders, othersCount, othersPct} = publicLeaders(rows);
  const top = leaders.map((r) => ({uid: r.uid, name: r.name, pct: r.pct}));
  return othersCount > 0 ? [...top, {uid: "", name: `Outros ${othersCount}`, pct: othersPct}] : top;
}

function winnersOf(tally: StoredTally, candidates: readonly Candidate[]): Winner[] {
  const rows = new Map(tally.rows.map((r) => [r.uid, r]));
  const photos = new Map(candidates.map((c) => [c.uid, c.photoUrl ?? null]));
  return tally.winnerUids.map((uid) => {
    const row = rows.get(uid);
    return {
      uid,
      name: row?.name ?? "",
      photoUrl: photos.get(uid) ?? null,
      teamLabel: row?.teamLabel ?? "",
      pct: row?.pct ?? 0,
    };
  });
}

function eventYear(tournament: Record<string, unknown>): number {
  for (const field of ["startAt", "startDate"]) {
    const value = tournament[field] as Timestamp | undefined;
    if (value && typeof value.toDate === "function") {
      return Number(dayKeyFromStoredEventDate(value.toDate()).slice(0, 4));
    }
  }
  return Number(dayKeyFromEventDate(new Date()).slice(0, 4));
}

/** Tally ausente num `closed` (não deveria acontecer): apura e grava antes de anunciar. */
async function ensureTally(db: Firestore, projectId: string, tournamentId: string, categoryId: string) {
  const paths = votingPaths(tournamentId);
  const [tallySnap, standingsSnap] = await Promise.all([
    db.doc(paths.tallies(categoryId)).get(),
    db.doc(paths.standings(categoryId)).get(),
  ]);
  if (tallySnap.exists || standingsSnap.get("phase") !== "closed") return;
  logger.warn(`votação ${tournamentId}/${categoryId}: fechada sem apuração; apurando no anúncio`);
  const tally = await computeTally(db, projectId, tournamentId, categoryId);
  await writeTally(db, tournamentId, categoryId, tally, {
    closedBy: null,
    closedAt: (standingsSnap.get("closedAt") as Timestamp | null | undefined) ?? null,
  });
}

/**
 * `closed` → `announced`. Já anunciada: não faz nada (sem aviso repetido).
 * Outra fase: `not_closed`; sem votação: `voting_disabled`.
 */
export async function announceCategoryVoting(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  by: "organizer" | "auto",
  deps: AnnounceDeps = defaultAnnounceDeps,
): Promise<void> {
  const paths = votingPaths(tournamentId);
  const tournament = (await db.doc(`tournaments/${tournamentId}`).get()).data() ?? {};
  await ensureTally(db, projectId, tournamentId, categoryId);

  const standingsRef = db.doc(paths.standings(categoryId));
  const tallyRef = db.doc(paths.tallies(categoryId));
  const announcement = await db.runTransaction(async (tx): Promise<Announcement | null> => {
    const [standingsSnap, tallySnap] = await Promise.all([tx.get(standingsRef), tx.get(tallyRef)]);
    const phase = standingsSnap.get("phase");
    if (!standingsSnap.exists || phase === "cancelled") {
      throw votingError("voting_disabled", "Esta categoria não tem votação.");
    }
    if (phase === "announced") return null;
    if (phase !== "closed") throw votingError("not_closed", "A votação ainda não fechou.");

    const standings = standingsSnap.data() as Record<string, unknown>;
    const tally = parseTally(tallySnap.data());
    const candidates = Array.isArray(standings.candidates) ? standings.candidates as Candidate[] : [];
    const winners = winnersOf(tally, candidates);
    const awardLabel = str(standings.awardLabel);
    const prizeText = str(standings.prizeText);
    tx.set(standingsRef, {
      tournamentId,
      categoryId,
      phase: "announced",
      awardLabel,
      prizeText,
      candidateCount: candidates.length,
      candidates,
      winners,
      sharedPrize: tally.sharedPrize,
      finalRows: finalRowsOf(tally.rows),
      athleteVoters: tally.athleteVoters,
      athleteTotal: tally.athleteTotal,
      publicVoters: tally.publicVoters,
      openedAt: standings.openedAt ?? null,
      closedAt: standings.closedAt ?? tally.closedAt,
      announcedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    const category = findCategory(tournament, categoryId);
    const categoryName = str(category?.categoryName) || str(category?.name) || categoryId;
    const tournamentName = str(tournament.name) || "Torneio";
    for (const winner of winners) {
      tx.set(db.doc(paths.award(categoryId, winner.uid)), {
        uid: winner.uid,
        tournamentId,
        tournamentName,
        categoryId,
        categoryName,
        awardLabel,
        prizeText,
        sharedPrize: tally.sharedPrize,
        sportCode: tournamentSportToLevelSportCode(tournament.sport) ?? "",
        year: eventYear(tournament),
        announcedAt: FieldValue.serverTimestamp(),
      });
    }
    return {winners, sharedPrize: tally.sharedPrize, awardLabel, categoryName, tournamentName};
  });

  if (!announcement) return;
  logger.info(`votação ${tournamentId}/${categoryId} anunciada (${by}): ${announcement.winners.length} vencedor(es)`);
  // O anúncio já está salvo: falha nos avisos (consulta dos votantes, entrega) só vai para o log.
  try {
    await notifyAnnouncement(db, tournamentId, categoryId, announcement, deps);
  } catch (err) {
    logger.warn(`votação ${tournamentId}/${categoryId}: avisos do anúncio falharam`, err);
  }
}

function joinNames(names: string[]): string {
  if (names.length <= 1) return names[0] ?? "";
  return `${names.slice(0, -1).join(", ")} e ${names[names.length - 1]}`;
}

async function resultVoterUids(db: Firestore, tournamentId: string, categoryId: string): Promise<string[]> {
  const snap = await db.collection(`${votingPaths(tournamentId).config}/votingBallots`)
    .where("categoryId", "==", categoryId).get();
  return snap.docs
    .filter((d) => d.get("pendingPhone") !== true)
    .map((d) => str(d.get("voterUid")))
    .filter((uid) => uid !== "");
}

async function notifyAnnouncement(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  a: Announcement,
  deps: AnnounceDeps,
): Promise<void> {
  if (a.winners.length === 0) return;
  const data = {
    tournamentId,
    categoryId,
    url: `/torneios/${tournamentId}/destaque/${categoryId}`,
    webUrl: `/votacao/${tournamentId}/${categoryId}`,
  };
  const names = joinNames(a.winners.map((w) => w.name));
  const shared = a.sharedPrize ? " O prêmio será dividido entre os destaques." : "";
  const winnerUids = new Set(a.winners.map((w) => w.uid));
  const voters = (await resultVoterUids(db, tournamentId, categoryId)).filter((uid) => !winnerUids.has(uid));

  const inputs: DeliverNotificationInput[] = [
    ...a.winners.map((w) => ({
      userId: w.uid,
      title: a.awardLabel,
      body: `Os votos escolheram você na categoria ${a.categoryName} do ${a.tournamentName}. Parabéns!${shared}`,
      type: "tournament_voting_winner",
      data,
    })),
    ...voters.map((uid) => ({
      userId: uid,
      title: `Saiu o resultado: ${a.awardLabel}`,
      body: a.sharedPrize ?
        `Prêmio dividido na categoria ${a.categoryName}: ${names}. Veja como ficou a votação.` :
        `Destaque da categoria ${a.categoryName}: ${names}. Veja como ficou a votação.`,
      type: "tournament_voting_result",
      data,
    })),
  ];
  for (let i = 0; i < inputs.length; i += PUSH_BATCH) {
    const batch = inputs.slice(i, i + PUSH_BATCH);
    const results = await Promise.allSettled(batch.map((input) => deps.deliver(input)));
    results.forEach((r, j) => {
      if (r.status === "rejected") {
        logger.warn(`votação ${tournamentId}/${categoryId}: aviso para ${batch[j].userId} falhou`, r.reason);
      }
    });
  }
}
