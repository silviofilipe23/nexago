/**
 * Clubinho — troca de horário das sessões já criadas quando o gestor edita o
 * horário do clubinho.
 *
 * A sessão guarda uma cópia do horário (e o bloqueio de agenda por quadra:
 * `arenaBookings` + `arenaSlots` + `arenaSlotLocks` por hora). Mudar o horário
 * é mover tudo isso junto: as travas das horas novas são tomadas na mesma
 * transação que solta as antigas, então a sessão nunca fica sem bloqueio nem
 * com horário pela metade. Se o horário novo bate em outra reserva fixa em
 * qualquer quadra, a sessão fica como estava e a data volta como conflito.
 */

import {
  FieldValue,
  Timestamp,
  type DocumentSnapshot,
  type Firestore,
  type Transaction,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {ARENA_CLUB_SESSIONS, CLUB_PARTICIPANTS} from "./arena-club-constants";
import {claimCourtLocks, isFloatingLock} from "./arena-floating-booking";
import {
  fmtHourEnd,
  fmtHourStart,
  hasBlockedSlotOverlap,
  lockRefsForOccurrence,
} from "./arena-recurring-booking";
import {deliverNotificationToUser} from "./notification-delivery";

const ARENA_BOOKINGS = "arenaBookings";
const ARENA_SLOTS = "arenaSlots";
const ARENA_TIMEZONE_OFFSET = "-03:00";
/** Folga abaixo do limite de 500 escritas por lote do Firestore. */
const PARTICIPANT_BATCH_SIZE = 400;

export const CLUB_TIME_CHANGED_PUSH_TYPE = "club_session_time_changed";

export interface ClubTimeRange {
  startTime: string;
  endTime: string;
}

export type ClubSessionTimeChangeOutcome =
  | "updated"
  | "unchanged"
  | "conflict"
  | "not_scheduled"
  | "started";

export interface ClubSessionTimeChangeResult {
  outcome: ClubSessionTimeChangeOutcome;
  sessionId: string;
  date: string;
}

export interface ClubSessionTimeChangeDeps {
  notify: (input: {
    userId: string;
    title: string;
    body: string;
    type: string;
    data: Record<string, string>;
  }) => Promise<void>;
}

const defaultDeps: ClubSessionTimeChangeDeps = {
  notify: async (input) => {
    await deliverNotificationToUser({...input, requireInteraction: false});
  },
};

interface BlockBooking {
  bookingId: string;
  courtId: string;
}

function sessionStartAt(dateKey: string, startTime: string): Date {
  return new Date(`${dateKey}T${startTime}:00${ARENA_TIMEZONE_OFFSET}`);
}

function str(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function sameRange(a: ClubTimeRange, b: ClubTimeRange): boolean {
  return a.startTime === b.startTime && a.endTime === b.endTime;
}

/** "Clubinho de sexta de 24/07 agora é das 16:00 às 20:00." Puro. */
export function clubTimeChangedPushBody(
  clubName: string,
  dateKey: string,
  next: ClubTimeRange,
): string {
  const [, m, d] = dateKey.split("-");
  const when = d && m ? ` de ${d}/${m}` : "";
  return `${clubName || "Clubinho"}${when} agora é das ${next.startTime} às ${next.endTime}.`;
}

/** Bloqueios ativos da sessão, com a quadra ATUAL (a equipe pode ter trocado). */
async function loadActiveBlocks(
  db: Firestore,
  blockBookingIds: string[],
): Promise<BlockBooking[]> {
  const blocks: BlockBooking[] = [];
  for (const bookingId of blockBookingIds) {
    const snap = await db.collection(ARENA_BOOKINGS).doc(bookingId).get();
    if (!snap.exists) continue;
    if (str(snap.data()?.["status"]).toLowerCase() !== "active") continue;
    const courtId = str(snap.data()?.["courtId"]);
    if (courtId) blocks.push({bookingId, courtId});
  }
  return blocks;
}

async function anyCourtBlocked(
  db: Firestore,
  arenaId: string,
  blocks: BlockBooking[],
  dateKey: string,
  next: ClubTimeRange,
): Promise<boolean> {
  for (const block of blocks) {
    const blocked = await hasBlockedSlotOverlap(
      db,
      {arenaId, courtId: block.courtId, startTime: next.startTime, endTime: next.endTime},
      dateKey,
    );
    if (blocked) return true;
  }
  return false;
}

/**
 * Move os bloqueios da sessão para o horário novo numa transação: toma as
 * travas novas (reserva flutuante de terceiro vai para outra quadra), apaga as
 * antigas que não valem mais e regrava booking, slot e sessão. `false` = algum
 * conflito; nada foi escrito.
 */
async function moveSessionBlocks(
  db: Firestore,
  sessionId: string,
  arenaId: string,
  blocks: BlockBooking[],
  previous: ClubTimeRange,
  next: ClubTimeRange,
): Promise<boolean> {
  const sessionRef = db.collection(ARENA_CLUB_SESSIONS).doc(sessionId);

  return db.runTransaction(async (tx: Transaction) => {
    // Todas as leituras antes das escritas (exigência do Firestore).
    const fresh = await tx.get(sessionRef);
    const data = fresh.data() ?? {};
    if (
      !fresh.exists ||
      str(data["status"]) !== "scheduled" ||
      !sameRange({startTime: str(data["startTime"]), endTime: str(data["endTime"])}, previous)
    ) {
      return false;
    }
    const dateKey = str(data["date"]);

    const takenLockPaths = new Set<string>();
    const avoidCourtIds = blocks.map((b) => b.courtId);
    const plans: Array<{
      block: BlockBooking;
      newLocks: ReturnType<typeof lockRefsForOccurrence>;
      staleLocks: DocumentSnapshot[];
      floating: boolean;
      slotExists: boolean;
      commit: (writer: Transaction) => void;
    }> = [];

    for (const block of blocks) {
      const court = {arenaId, courtId: block.courtId};
      const newLocks = lockRefsForOccurrence(db, {...court, ...next}, dateKey);
      if (newLocks.length === 0) return false;
      const oldLocks = lockRefsForOccurrence(db, {...court, ...previous}, dateKey);

      const oldSnaps: DocumentSnapshot[] = [];
      for (const lock of oldLocks) oldSnaps.push(await tx.get(lock.ref));
      const owned = oldSnaps.filter((s) => s.exists && str(s.data()?.["bookingId"]) === block.bookingId);

      const claim = await claimCourtLocks(tx, db, {
        ...court,
        lockRefs: newLocks.map((l) => l.ref),
      }, {
        ownBookingId: block.bookingId,
        avoidCourtIds,
        takenLockPaths,
        reason: "Quadra ocupada por clubinho",
      });
      if (!claim.ok) return false;

      const newPaths = new Set(newLocks.map((l) => l.ref.path));
      const slotSnap = await tx.get(db.collection(ARENA_SLOTS).doc(block.bookingId));
      plans.push({
        block,
        newLocks,
        staleLocks: owned.filter((s) => !newPaths.has(s.ref.path)),
        // Arena que define a quadra: o clubinho segue provisório no horário novo.
        floating: owned.some((s) => isFloatingLock(s.data())),
        slotExists: slotSnap.exists,
        commit: claim.commit,
      });
    }

    for (const plan of plans) plan.commit(tx);

    for (const plan of plans) {
      const {bookingId, courtId} = plan.block;
      for (const stale of plan.staleLocks) tx.delete(stale.ref);
      for (const lock of plan.newLocks) {
        tx.set(lock.ref, {
          arenaId,
          courtId,
          date: dateKey,
          startTime: fmtHourStart(lock.hour),
          endTime: fmtHourEnd(lock.hour),
          bookingId,
          bookingAthleteId: null,
          clubSessionId: sessionId,
          ...(plan.floating ? {floating: true} : {}),
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      tx.set(db.collection(ARENA_BOOKINGS).doc(bookingId), {
        startTime: next.startTime,
        endTime: next.endTime,
        updatedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      if (plan.slotExists) {
        tx.set(db.collection(ARENA_SLOTS).doc(bookingId), {
          startTime: next.startTime,
          endTime: next.endTime,
        }, {merge: true});
      }
    }

    tx.set(sessionRef, {
      startTime: next.startTime,
      endTime: next.endTime,
      startAt: Timestamp.fromDate(sessionStartAt(dateKey, next.startTime)),
      timeChangedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
    return true;
  });
}

/** Regrava o horário na cópia de cada participante (agenda e "meus clubinhos"). */
async function updateParticipantTimes(
  db: Firestore,
  sessionId: string,
  dateKey: string,
  next: ClubTimeRange,
): Promise<DocumentSnapshot[]> {
  const snap = await db
    .collection(ARENA_CLUB_SESSIONS).doc(sessionId)
    .collection(CLUB_PARTICIPANTS)
    .get();
  const startAt = Timestamp.fromDate(sessionStartAt(dateKey, next.startTime));
  for (let i = 0; i < snap.docs.length; i += PARTICIPANT_BATCH_SIZE) {
    const batch = db.batch();
    for (const doc of snap.docs.slice(i, i + PARTICIPANT_BATCH_SIZE)) {
      batch.set(doc.ref, {
        startTime: next.startTime,
        endTime: next.endTime,
        startAt,
        updatedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
    }
    await batch.commit();
  }
  return snap.docs;
}

async function notifyParticipants(
  participants: DocumentSnapshot[],
  session: {sessionId: string; arenaId: string; clubName: string; date: string},
  next: ClubTimeRange,
  deps: ClubSessionTimeChangeDeps,
): Promise<void> {
  const body = clubTimeChangedPushBody(session.clubName, session.date, next);
  for (const p of participants) {
    const status = str(p.data()?.["status"]);
    // Convidado sem conta (`guest_*`) não recebe push.
    if ((status !== "confirmed" && status !== "pending_payment") || p.id.startsWith("guest_")) {
      continue;
    }
    try {
      await deps.notify({
        userId: p.id,
        title: "Horário do clubinho mudou",
        body,
        type: CLUB_TIME_CHANGED_PUSH_TYPE,
        data: {
          type: CLUB_TIME_CHANGED_PUSH_TYPE,
          clubSessionId: session.sessionId,
          arenaId: session.arenaId,
          // `url` = rota do app; `webUrl` = portal do atleta.
          url: `/clubinho/${session.sessionId}`,
          webUrl: `/reservar/${session.arenaId}/clubinho/${session.sessionId}`,
        },
      });
    } catch (e) {
      logger.warn("changeClubSessionTime: notificação falhou", {
        sessionId: session.sessionId,
        athleteId: p.id,
        error: e,
      });
    }
  }
}

/**
 * Leva uma sessão agendada para o horário novo: bloqueios, sessão e cópias dos
 * participantes, e avisa quem está na lista. Sessão que já começou (ou cujo
 * horário novo já passou) fica como está.
 */
export async function changeClubSessionTime(
  db: Firestore,
  sessionId: string,
  next: ClubTimeRange,
  nowMs: number,
  deps: ClubSessionTimeChangeDeps = defaultDeps,
): Promise<ClubSessionTimeChangeResult> {
  const sessionSnap = await db.collection(ARENA_CLUB_SESSIONS).doc(sessionId).get();
  const data = sessionSnap.data() ?? {};
  const date = str(data["date"]);
  const result = (outcome: ClubSessionTimeChangeOutcome): ClubSessionTimeChangeResult =>
    ({outcome, sessionId, date});

  if (!sessionSnap.exists || str(data["status"]) !== "scheduled") return result("not_scheduled");
  const previous = {startTime: str(data["startTime"]), endTime: str(data["endTime"])};
  if (sameRange(previous, next)) return result("unchanged");
  if (
    sessionStartAt(date, previous.startTime).getTime() <= nowMs ||
    sessionStartAt(date, next.startTime).getTime() <= nowMs
  ) {
    return result("started");
  }

  const arenaId = str(data["arenaId"]);
  const blockBookingIds = Array.isArray(data["blockBookingIds"]) ?
    (data["blockBookingIds"] as unknown[]).map(String) :
    [];
  const blocks = await loadActiveBlocks(db, blockBookingIds);
  if (await anyCourtBlocked(db, arenaId, blocks, date, next)) return result("conflict");

  let moved: boolean;
  try {
    moved = await moveSessionBlocks(db, sessionId, arenaId, blocks, previous, next);
  } catch (e) {
    logger.error("changeClubSessionTime: transação falhou", {sessionId, error: e});
    return result("conflict");
  }
  if (!moved) return result("conflict");

  const participants = await updateParticipantTimes(db, sessionId, date, next);
  await notifyParticipants(
    participants,
    {sessionId, arenaId, clubName: str(data["clubName"]), date},
    next,
    deps,
  );
  return result("updated");
}

export interface PropagateClubTimeChangeResult {
  /** Sessões que passaram para o horário novo. */
  updatedDates: string[];
  /** Sessões que ficaram no horário antigo: o novo bate em outra reserva. */
  conflictDates: string[];
}

/**
 * Edição do clubinho: leva para o horário do clubinho toda sessão agendada a
 * partir de hoje que esteja fora dele — da série ou avulsa —, menos a aberta
 * com horário próprio (`timeOverride: true`, "Abrir sessão" com outro horário).
 *
 * Compara com o horário ATUAL do clubinho, não com o anterior: a sessão que
 * ficou para trás (conflito numa edição anterior, ou editada antes de existir
 * a propagação) volta a ser tentada quando o gestor salva de novo.
 */
export async function propagateClubTimeChange(
  db: Firestore,
  clubId: string,
  next: ClubTimeRange,
  todayKey: string,
  nowMs: number,
  deps: ClubSessionTimeChangeDeps = defaultDeps,
): Promise<PropagateClubTimeChangeResult> {
  const out: PropagateClubTimeChangeResult = {updatedDates: [], conflictDates: []};

  const sessionsSnap = await db
    .collection(ARENA_CLUB_SESSIONS)
    .where("clubId", "==", clubId)
    .where("date", ">=", todayKey)
    .orderBy("date")
    .get();

  for (const doc of sessionsSnap.docs) {
    const data = doc.data();
    if (str(data["status"]) !== "scheduled") continue;
    if (data["timeOverride"] === true) continue;
    const current = {startTime: str(data["startTime"]), endTime: str(data["endTime"])};
    if (sameRange(current, next)) continue;

    const result = await changeClubSessionTime(db, doc.id, next, nowMs, deps);
    if (result.outcome === "updated") out.updatedDates.push(result.date);
    if (result.outcome === "conflict") out.conflictDates.push(result.date);
  }
  // Várias sessões no mesmo dia: cada data aparece uma vez no aviso ao gestor.
  return {
    updatedDates: [...new Set(out.updatedDates)],
    conflictDates: [...new Set(out.conflictDates)],
  };
}
