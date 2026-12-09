/**
 * Clubinho — ajustes do gestor numa sessão já criada:
 * - vagas próprias da sessão (`updateArenaClubSessionCapacity`);
 * - reativar uma sessão cancelada (`reopenArenaClubSession`).
 *
 * Reativar NÃO desfaz o cancelamento: os estornos já saíram e a lista antiga fica como
 * histórico. Abre uma sessão nova no mesmo dia/horário (próximo `seq`) com a configuração
 * da cancelada, e avisa quem estava na lista para entrar de novo.
 */

import {onCall, HttpsError} from "firebase-functions/v2/https";
import {
  getFirestore,
  FieldValue,
  type Firestore,
  type Transaction,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {deliverNotificationToUser} from "./notification-delivery";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {ARENA_CLUBS, ARENA_CLUB_SESSIONS, CLUB_PARTICIPANTS} from "./arena-club-constants";
import {
  type ArenaClubData,
  clubSessionAlreadyStarted,
  clubSessionCapacityError,
  materializeClubSession,
  parseArenaClub,
  requireArenaManager,
  requireClubEntitlement,
  resolveNextSessionSeq,
} from "./arena-club";

// ---------------------------------------------------------------------------
// Vagas próprias da sessão
// ---------------------------------------------------------------------------

/** Troca as vagas de uma sessão agendada; nunca abaixo de confirmados + aguardando PIX. */
export async function updateClubSessionCapacityCore(
  db: Firestore,
  sessionId: string,
  capacity: number,
): Promise<{sessionId: string; capacity: number}> {
  const sessionRef = db.collection(ARENA_CLUB_SESSIONS).doc(sessionId);
  await db.runTransaction(async (tx: Transaction) => {
    const snap = await tx.get(sessionRef);
    if (!snap.exists) {
      throw new HttpsError("not-found", "Sessão do clubinho não encontrada.");
    }
    const data = snap.data() as Record<string, unknown>;
    if (String(data["status"] ?? "") !== "scheduled") {
      throw new HttpsError("failed-precondition", "Só dá para mudar as vagas de uma sessão agendada.");
    }
    const taken = Number(data["confirmedCount"] ?? 0) + Number(data["pendingCount"] ?? 0);
    const error = clubSessionCapacityError(capacity, taken);
    if (error) {
      throw new HttpsError("invalid-argument", error);
    }
    tx.set(sessionRef, {
      capacity,
      capacityUpdatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
  });
  return {sessionId, capacity};
}

async function requireSessionManager(
  db: Firestore,
  sessionId: string,
  uid: string,
): Promise<Record<string, unknown>> {
  const snap = await db.collection(ARENA_CLUB_SESSIONS).doc(sessionId).get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Sessão do clubinho não encontrada.");
  }
  const data = snap.data() as Record<string, unknown>;
  await requireArenaManager(db, String(data["arenaId"] ?? ""), uid);
  return data;
}

export const updateArenaClubSessionCapacity = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Faça login para continuar.");
  }
  const input = (request.data ?? {}) as {sessionId?: string; capacity?: number};
  const sessionId = input.sessionId?.trim() ?? "";
  const capacity = Number(input.capacity);
  if (!sessionId) {
    throw new HttpsError("invalid-argument", "Sessão inválida.");
  }
  const db = getFirestore();
  await requireSessionManager(db, sessionId, uid);
  const result = await updateClubSessionCapacityCore(db, sessionId, capacity);
  logger.info("updateArenaClubSessionCapacity", result);
  return result;
});

// ---------------------------------------------------------------------------
// Reativar sessão cancelada
// ---------------------------------------------------------------------------

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.map(String) : [];
}

/**
 * Configuração da sessão reaberta: a do clubinho (nome, arena) com o snapshot da cancelada
 * (horário, vagas, valor, prazo, pagamento na arena e quadras).
 */
export function clubDataForReopen(
  club: ArenaClubData,
  session: Record<string, unknown>,
): ArenaClubData {
  const courtIds = strings(session["courtIds"]);
  const courtNames = strings(session["courtNames"]);
  const num = (key: string, fallback: number): number => {
    const v = Number(session[key]);
    return Number.isFinite(v) && v > 0 ? v : fallback;
  };
  return {
    ...club,
    startTime: String(session["startTime"] ?? "") || club.startTime,
    endTime: String(session["endTime"] ?? "") || club.endTime,
    capacity: num("capacity", club.capacity),
    priceReais: num("priceReais", club.priceReais),
    cancelWindowHours: Number.isFinite(Number(session["cancelWindowHours"])) ?
      Number(session["cancelWindowHours"]) :
      club.cancelWindowHours,
    allowOnsitePayment: session["allowOnsitePayment"] == null ?
      club.allowOnsitePayment :
      session["allowOnsitePayment"] !== false,
    ...(courtIds.length > 0 ?
      {courtIds, courtNames: courtIds.map((_, i) => courtNames[i] ?? "Quadra")} :
      {}),
  };
}

/** Quem perdeu a vaga no cancelamento (convidado sem conta `guest_*` não recebe push). */
export function participantsToNotifyOnReopen(
  participants: ReadonlyArray<{id: string; data: Record<string, unknown>}>,
): string[] {
  return participants
    .filter(({id, data}) => {
      if (id.startsWith("guest_")) return false;
      const status = String(data["status"] ?? "");
      if (status === "canceled_by_arena_refunded") return true;
      // Confirmado que pagaria na arena: o cancelamento da sessão só troca o status.
      return status === "canceled" && data["confirmedAt"] != null;
    })
    .map(({id, data}) => String(data["athleteId"] ?? id));
}

export interface ReopenClubSessionDeps {
  notify: (input: {
    userId: string;
    title: string;
    body: string;
    type: string;
    data: Record<string, string>;
  }) => Promise<void>;
}

const defaultReopenDeps: ReopenClubSessionDeps = {
  notify: async (input) => {
    await deliverNotificationToUser({...input, requireInteraction: false});
  },
};

export interface ReopenClubSessionResult {
  sessionId: string;
  reopenedFromSessionId: string;
  skippedCourtIds: string[];
  notified: number;
}

function formatDateBr(dateKey: string): string {
  const parts = dateKey.split("-");
  return parts.length === 3 ? `${parts[2]}/${parts[1]}` : dateKey;
}

export async function reopenClubSessionCore(
  db: Firestore,
  sessionId: string,
  now: Date,
  deps: ReopenClubSessionDeps = defaultReopenDeps,
): Promise<ReopenClubSessionResult> {
  const oldRef = db.collection(ARENA_CLUB_SESSIONS).doc(sessionId);
  const oldSnap = await oldRef.get();
  if (!oldSnap.exists) {
    throw new HttpsError("not-found", "Sessão do clubinho não encontrada.");
  }
  const old = oldSnap.data() as Record<string, unknown>;
  if (String(old["status"] ?? "") !== "canceled") {
    throw new HttpsError("failed-precondition", "Só dá para reativar uma sessão cancelada.");
  }
  const reopenedAs = typeof old["reopenedAsSessionId"] === "string" ? old["reopenedAsSessionId"] : "";
  if (reopenedAs) {
    throw new HttpsError("already-exists", "Esta sessão já foi reativada.");
  }
  const date = String(old["date"] ?? "");
  const startTime = String(old["startTime"] ?? "");
  if (clubSessionAlreadyStarted(date, startTime, now)) {
    throw new HttpsError(
      "failed-precondition",
      "O horário desta sessão já passou — cadastre uma sessão em outro horário.",
    );
  }

  const clubId = String(old["clubId"] ?? "");
  const clubSnap = await db.collection(ARENA_CLUBS).doc(clubId).get();
  if (!clubSnap.exists) {
    throw new HttpsError("not-found", "Clubinho não encontrado.");
  }
  const club = parseArenaClub(clubSnap.data() as Record<string, unknown>);
  if (club.status !== "active") {
    throw new HttpsError("failed-precondition", "Reative o clubinho para reabrir sessões.");
  }

  const seq = await resolveNextSessionSeq(db, clubId, date);
  const result = await materializeClubSession(
    db,
    clubId,
    clubDataForReopen(club, old),
    date,
    "manual",
    {seq, reopenedFromSessionId: sessionId, timeOverride: old["timeOverride"] === true},
  );
  if (result.outcome === "exists") {
    throw new HttpsError("already-exists", "Já existe uma sessão deste clubinho nessa data.");
  }
  if (result.outcome === "conflict") {
    throw new HttpsError(
      "failed-precondition",
      "As quadras desta sessão foram ocupadas depois do cancelamento. " +
      "Cadastre outra sessão escolhendo outro horário.",
    );
  }

  await oldRef.set({
    reopenedAsSessionId: result.sessionId,
    reopenedAt: FieldValue.serverTimestamp(),
  }, {merge: true});

  const participantsSnap = await oldRef.collection(CLUB_PARTICIPANTS).get();
  const toNotify = participantsToNotifyOnReopen(
    participantsSnap.docs.map((d) => ({id: d.id, data: d.data() as Record<string, unknown>})),
  );
  let notified = 0;
  for (const userId of toNotify) {
    try {
      await deps.notify({
        userId,
        title: "Clubinho reaberto 🎾",
        body: `A sessão de ${club.name} em ${formatDateBr(date)} foi reaberta pela arena. ` +
          "Entre de novo na lista para garantir sua vaga.",
        type: "club_session_reopened",
        data: {
          clubSessionId: result.sessionId,
          arenaId: club.arenaId,
          url: `/clubinho/${result.sessionId}`,
          webUrl: `/reservar/${club.arenaId}/clubinho/${result.sessionId}`,
        },
      });
      notified += 1;
    } catch (e) {
      logger.warn("reopenClubSessionCore: notificação falhou", {sessionId, userId, error: e});
    }
  }

  return {
    sessionId: result.sessionId,
    reopenedFromSessionId: sessionId,
    skippedCourtIds: result.skippedCourtIds,
    notified,
  };
}

export const reopenArenaClubSession = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Faça login para continuar.");
  }
  const input = (request.data ?? {}) as {sessionId?: string};
  const sessionId = input.sessionId?.trim() ?? "";
  if (!sessionId) {
    throw new HttpsError("invalid-argument", "Sessão inválida.");
  }
  const db = getFirestore();
  const data = await requireSessionManager(db, sessionId, uid);
  const arenaSnap = await db.collection("arenas").doc(String(data["arenaId"] ?? "")).get();
  requireClubEntitlement(arenaSnap.data() ?? {});
  const result = await reopenClubSessionCore(db, sessionId, new Date());
  logger.info("reopenArenaClubSession", result);
  return result;
});
