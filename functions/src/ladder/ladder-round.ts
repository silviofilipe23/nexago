/**
 * Ranking Escada: publicar e fechar rodada (Firestore).
 *
 * O fechamento trava a rodada numa transação (`open` → `closing`) para o
 * sweeper e o botão do organizador não fecharem duas vezes; o resto grava em
 * lotes (100+ atletas por divisão).
 */
import {HttpsError} from "firebase-functions/v2/https";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {localDateKey, roundStartDate, roundWindow, shortDayLabel, type RoundWindow} from "./ladder-calendar";
import {closeDivision, type ClosingEntry, type ClosingGroup} from "./ladder-close";
import {cutIntoGroups, rotationFor} from "./ladder-groups";
import {responsibleOf} from "./ladder-schedule";
import {
  ENTRIES,
  GROUPS,
  LADDERS,
  ROUNDS,
  groupId,
  hasResult,
  ladderGamesOf,
  nextSweepAtMs,
  parseGroup,
  parseLadder,
  timestampOrNull,
  type Data,
  type GroupDoc,
  type LadderDoc,
  type StoredGame,
} from "./ladder-model";
import type {LadderNotification} from "./ladder-notify";

const BATCH_LIMIT = 400;
/** Um fechamento que travou no meio pode ser retomado depois disto. */
const STALE_CLOSING_MS = 10 * 60 * 1000;

type Write = {path: string; data: Data; merge: boolean};

export async function commitWrites(db: Firestore, writes: readonly Write[]): Promise<void> {
  for (let i = 0; i < writes.length; i += BATCH_LIMIT) {
    const batch = db.batch();
    for (const w of writes.slice(i, i + BATCH_LIMIT)) {
      batch.set(db.doc(w.path), w.data, {merge: w.merge});
    }
    await batch.commit();
  }
}

export function windowOf(ladder: LadderDoc, round: number): RoundWindow {
  const start = roundStartDate(ladder.firstRoundStartsOn, round, ladder.roundDurationDays);
  return roundWindow(start, ladder.roundDurationDays, ladder.timezone);
}

/** "sex, 08/01": último dia para propor. O prazo é a virada do dia 5 para o 6. */
export function proposalDayLabel(ladder: LadderDoc, round: number): string {
  return shortDayLabel(localDateKey(windowOf(ladder, round).proposalDeadlineMs - 1, ladder.timezone));
}

export interface EntrySnapshot {
  readonly id: string;
  readonly data: Data;
}

export async function loadEntries(db: Firestore, ladderId: string): Promise<EntrySnapshot[]> {
  const snap = await db.collection(`${LADDERS}/${ladderId}/${ENTRIES}`).get();
  return snap.docs.map((d) => ({id: d.id, data: (d.data() ?? {}) as Data}));
}

export async function loadRoundGroups(db: Firestore, ladderId: string, round: number): Promise<{id: string; group: GroupDoc}[]> {
  const snap = await db.collection(`${LADDERS}/${ladderId}/${GROUPS}`).where("round", "==", round).get();
  return snap.docs.map((d) => ({id: d.id, group: parseGroup(d.data() as Data)}));
}

function gamesFor(athleteIds: readonly string[]): StoredGame[] {
  return rotationFor(athleteIds.length).map((g) => ({
    sideA: [athleteIds[g.sideA[0]]!, athleteIds[g.sideA[1]]!],
    sideB: [athleteIds[g.sideB[0]]!, athleteIds[g.sideB[1]]!],
    sitsOut: g.sitsOut == null ? null : athleteIds[g.sitsOut]!,
    sets: [],
    interrupted: false,
  }));
}

export interface DivisionLineup {
  readonly divisionId: string;
  readonly groups: readonly (readonly string[])[];
  readonly idle: readonly string[];
}

/** Docs da rodada nova (round + grupos) e os avisos do dia 1. */
export function roundPublication(params: {
  ladderId: string;
  ladder: LadderDoc;
  round: number;
  lineups: readonly DivisionLineup[];
  athletes: ReadonlyMap<string, {name: string; photoUrl: string | null; category: string}>;
  nowMs: number;
}): {writes: Write[]; notifications: LadderNotification[]} {
  const {ladderId, ladder, round, lineups, athletes, nowMs} = params;
  const window = windowOf(ladder, round);
  const proposalDay = proposalDayLabel(ladder, round);
  const writes: Write[] = [];
  const notifications: LadderNotification[] = [];
  const orderSnapshot: Record<string, string[]> = {};
  const idle: Record<string, string[]> = {};

  for (const lineup of lineups) {
    orderSnapshot[lineup.divisionId] = [...lineup.groups.flat(), ...lineup.idle];
    idle[lineup.divisionId] = [...lineup.idle];
    lineup.groups.forEach((athleteIds, i) => {
      const index = i + 1;
      const id = groupId(round, lineup.divisionId, index);
      const base: GroupDoc = {
        ladderId, round, divisionId: lineup.divisionId, index,
        athleteIds: [...athleteIds],
        games: gamesFor(athleteIds),
        proposals: [], fixed: null, walkovers: {}, deadlines: {}, schedulerRemindedAt: null,
        resultStatus: "none", reportedBy: null, reportedAt: null, contestedBy: null,
        tiebreak: [], manualOrder: null, status: "open",
      };
      writes.push({
        path: `${LADDERS}/${ladderId}/${GROUPS}/${id}`,
        merge: false,
        data: {
          ...base,
          walkovers: [],
          athletes: athleteIds.map((uid) => ({uid, ...(athletes.get(uid) ?? {name: "Atleta", photoUrl: null, category: ""})})),
          responsibleId: responsibleOf(athleteIds),
          nextSweepAt: timestampOrNull(nextSweepAtMs(base, window)),
          createdAt: Timestamp.fromMillis(nowMs),
        },
      });
      const responsible = responsibleOf(athleteIds);
      for (const uid of athleteIds) {
        notifications.push({
          userId: uid,
          type: "ladder_round_published",
          title: `${ladder.name}: rodada ${round}`,
          body: uid === responsible ?
            `Você está no Grupo ${index} e é quem marca o jogo. Proponha a data até ${proposalDay}.` :
            `Você está no Grupo ${index}. ${athletes.get(responsible)?.name ?? "O último do grupo"} vai propor a data.`,
          data: {ladderId, groupId: id, round: String(round)},
        });
      }
    });
  }

  writes.push({
    path: `${LADDERS}/${ladderId}/${ROUNDS}/${round}`,
    merge: false,
    data: {
      round,
      startDate: window.startDate,
      startsAt: Timestamp.fromMillis(window.startsAtMs),
      endsAt: Timestamp.fromMillis(window.endsAtMs),
      closesAt: Timestamp.fromMillis(window.closesAtMs),
      pendingNoticeAt: Timestamp.fromMillis(window.pendingNoticeAtMs),
      pendingNoticeSent: false,
      status: "open",
      orderSnapshot,
      idle,
      createdAt: Timestamp.fromMillis(nowMs),
    },
  });
  writes.push({
    path: `${LADDERS}/${ladderId}`,
    merge: true,
    data: {
      currentRound: round,
      status: "running",
      currentRoundClosesAt: Timestamp.fromMillis(window.closesAtMs),
      updatedAt: Timestamp.fromMillis(nowMs),
    },
  });
  return {writes, notifications};
}

function athleteCard(data: Data, category?: string): {name: string; photoUrl: string | null; category: string} {
  return {
    name: typeof data.name === "string" ? data.name : "Atleta",
    photoUrl: typeof data.photoUrl === "string" ? data.photoUrl : null,
    category: category ?? (typeof data.category === "string" ? data.category : ""),
  };
}

/** Rodada 1: a lista importada vira grupos. Convidado sem conta perde a posição. */
export async function publishFirstRoundCore(db: Firestore, ladderId: string, nowMs: number): Promise<{notifications: LadderNotification[]; round: number}> {
  const ladderRef = db.doc(`${LADDERS}/${ladderId}`);
  // Trava contra clique duplo: só uma publicação da 1ª rodada por vez.
  const ladder = await db.runTransaction(async (tx) => {
    const data = (await tx.get(ladderRef)).data() as Data | undefined;
    const parsed = parseLadder(data);
    if (parsed.status !== "draft") throw new HttpsError("failed-precondition", "O ranking já começou.");
    const publishingAt = data?.publishingAt instanceof Timestamp ? data.publishingAt.toMillis() : 0;
    if (nowMs - publishingAt < STALE_CLOSING_MS) throw new HttpsError("failed-precondition", "A 1ª rodada já está sendo publicada.");
    tx.set(ladderRef, {publishingAt: Timestamp.fromMillis(nowMs)}, {merge: true});
    return parsed;
  });
  const window = windowOf(ladder, 1);
  if (nowMs >= window.reminderAtMs) {
    throw new HttpsError("failed-precondition", "A 1ª rodada já passou do 2º dia. Ajuste a data de início.");
  }
  const entries = await loadEntries(db, ladderId);
  const writes: Write[] = [];
  const lineups: DivisionLineup[] = [];
  const athletes = new Map<string, {name: string; photoUrl: string | null; category: string}>();

  for (const division of ladder.divisions) {
    const own = entries.filter((e) => e.data.divisionId === division.id);
    const active = own
      .filter((e) => e.data.status === "active")
      .sort((x, y) => (Number(x.data.position) || Infinity) - (Number(y.data.position) || Infinity));
    const order = active.map((e) => e.id);
    const {groups, idle} = cutIntoGroups(order);
    lineups.push({divisionId: division.id, groups, idle});
    order.forEach((uid, i) => {
      const entry = active[i]!;
      athletes.set(uid, athleteCard(entry.data));
      writes.push({
        path: `${LADDERS}/${ladderId}/${ENTRIES}/${uid}`, merge: true,
        data: {position: i + 1, startsAtRound: 1, newcomer: false},
      });
    });
    for (const invited of own.filter((e) => e.data.status === "invited")) {
      writes.push({path: `${LADDERS}/${ladderId}/${ENTRIES}/${invited.id}`, merge: true, data: {position: null}});
    }
  }
  if (lineups.every((l) => l.groups.length === 0)) {
    throw new HttpsError("failed-precondition", "São precisos ao menos 4 atletas com conta numa divisão.");
  }
  const publication = roundPublication({ladderId, ladder, round: 1, lineups, athletes, nowMs});
  await commitWrites(db, [...writes, ...publication.writes]);
  return {notifications: publication.notifications, round: 1};
}

async function lockRound(db: Firestore, ladderId: string, nowMs: number, actor: string): Promise<{ladder: LadderDoc; round: number; roundData: Data}> {
  return db.runTransaction(async (tx) => {
    const ladderSnap = await tx.get(db.doc(`${LADDERS}/${ladderId}`));
    const ladder = parseLadder(ladderSnap.data() as Data | undefined);
    if (ladder.status !== "running") throw new HttpsError("failed-precondition", "O ranking não está em andamento.");
    const roundRef = db.doc(`${LADDERS}/${ladderId}/${ROUNDS}/${ladder.currentRound}`);
    const roundSnap = await tx.get(roundRef);
    const roundData = (roundSnap.data() ?? {}) as Data;
    const closingAt = roundData.closingAt instanceof Timestamp ? roundData.closingAt.toMillis() : 0;
    const staleClosing = roundData.status === "closing" && nowMs - closingAt > STALE_CLOSING_MS;
    if (roundData.status !== "open" && !staleClosing) {
      throw new HttpsError("failed-precondition", "Esta rodada já está sendo fechada.");
    }
    tx.set(roundRef, {status: "closing", closingAt: Timestamp.fromMillis(nowMs), closingBy: actor}, {merge: true});
    return {ladder, round: ladder.currentRound, roundData};
  });
}

function closingEntryOf(data: Data): ClosingEntry {
  return {
    category: typeof data.category === "string" ? data.category : "",
    consecutiveWalkovers: typeof data.consecutiveWalkovers === "number" ? data.consecutiveWalkovers : 0,
  };
}

/** Fecha a rodada atual, aplica o sobe e desce e publica a próxima. */
export async function closeRoundCore(
  db: Firestore,
  ladderId: string,
  actor: string,
  nowMs: number,
): Promise<{notifications: LadderNotification[]; closedRound: number; nextRound: number | null}> {
  const {ladder, round, roundData} = await lockRound(db, ladderId, nowMs, actor);
  const [groups, entries] = await Promise.all([loadRoundGroups(db, ladderId, round), loadEntries(db, ladderId)]);
  const entryById = new Map(entries.map((e) => [e.id, e.data]));
  const idleByDivision = (roundData.idle ?? {}) as Record<string, string[]>;
  const isFinal = ladder.finalRound != null && round >= ladder.finalRound;
  const nextRound = isFinal ? null : round + 1;

  const writes: Write[] = [];
  const notifications: LadderNotification[] = [];
  const lineups: DivisionLineup[] = [];
  const athletes = new Map<string, {name: string; photoUrl: string | null; category: string}>();

  for (const division of ladder.divisions) {
    const own = groups.filter((g) => g.group.divisionId === division.id).sort((a, b) => a.group.index - b.group.index);
    const divisionEntries = entries.filter((e) => e.data.divisionId === division.id);
    const withdrawn = new Set(divisionEntries.filter((e) => e.data.status === "withdrawn" || e.data.status === "excluded").map((e) => e.id));
    const newcomers = divisionEntries
      .filter((e) => e.data.status === "active" && e.data.position == null)
      .sort((x, y) => (Number((x.data.joinedAt as Timestamp | undefined)?.toMillis?.()) || 0) - (Number((y.data.joinedAt as Timestamp | undefined)?.toMillis?.()) || 0))
      .map((e) => e.id);
    const closingGroups: ClosingGroup[] = own.map(({group}) => ({
      athleteIds: group.athleteIds,
      games: ladderGamesOf(group),
      walkovers: Object.keys(group.walkovers),
      hasResult: hasResult(group),
      tiebreak: group.tiebreak,
      manualOrder: group.manualOrder ?? undefined,
    }));
    const entriesMap = new Map(divisionEntries.map((e) => [e.id, closingEntryOf(e.data)]));
    const result = closeDivision({
      round,
      profile: ladder.scoringProfile,
      categories: division.categories,
      groups: closingGroups,
      idle: (idleByDivision[division.id] ?? []).filter((uid) => !withdrawn.has(uid)),
      entries: entriesMap,
      withdrawn,
      newcomers,
    });

    own.forEach(({id, group}, i) => {
      writes.push({
        path: `${LADDERS}/${ladderId}/${GROUPS}/${id}`, merge: true,
        data: {
          status: "closed",
          nextSweepAt: null,
          outcome: result.outcomes[i]!.kind,
          standings: result.outcomes[i]!.athletes,
          closedWithDispute: group.resultStatus === "contested",
          closedAt: Timestamp.fromMillis(nowMs),
        },
      });
    });
    for (const update of result.updates) {
      const previous = entryById.get(update.uid) ?? {};
      const history = Array.isArray(previous.history) ? previous.history as Data[] : [];
      writes.push({
        path: `${LADDERS}/${ladderId}/${ENTRIES}/${update.uid}`, merge: true,
        data: {
          position: update.position,
          category: update.category,
          consecutiveWalkovers: update.consecutiveWalkovers,
          ...(update.excluded ? {status: "excluded", excludedAt: Timestamp.fromMillis(nowMs)} : {}),
          ...(update.history ? {history: [...history, update.history]} : {}),
          ...(newcomers.includes(update.uid) ? {startsAtRound: round + 1} : {}),
        },
      });
      athletes.set(update.uid, athleteCard(previous, update.category));
    }
    for (const uid of result.excluded) {
      notifications.push({
        userId: uid, type: "ladder_excluded", title: ladder.name,
        body: "Você levou 3 W.O. seguidos e saiu do ranking. Fale com o organizador.",
        data: {ladderId},
      });
    }
    if (result.excluded.length > 0) {
      notifications.push({
        userId: ladder.managerId, type: "ladder_excluded_manager", title: ladder.name,
        body: `${result.excluded.length} atleta(s) saíram do ranking por 3 W.O. seguidos na rodada ${round}.`,
        data: {ladderId},
      });
    }
    // Excluídos e quem saiu durante a rodada não ficam com posição.
    for (const uid of withdrawn) {
      writes.push({path: `${LADDERS}/${ladderId}/${ENTRIES}/${uid}`, merge: true, data: {position: null}});
    }
    lineups.push({divisionId: division.id, groups: result.nextGroups, idle: result.nextIdle});
  }

  writes.push({
    path: `${LADDERS}/${ladderId}/${ROUNDS}/${round}`, merge: true,
    data: {status: "closed", closedAt: Timestamp.fromMillis(nowMs), closedBy: actor},
  });

  if (nextRound == null) {
    writes.push({
      path: `${LADDERS}/${ladderId}`, merge: true,
      data: {status: "closed", currentRoundClosesAt: null, updatedAt: Timestamp.fromMillis(nowMs)},
    });
    await commitWrites(db, writes);
    return {notifications, closedRound: round, nextRound: null};
  }

  const publication = roundPublication({ladderId, ladder, round: nextRound, lineups, athletes, nowMs});
  await commitWrites(db, [...writes, ...publication.writes]);
  return {notifications: [...notifications, ...publication.notifications], closedRound: round, nextRound};
}
