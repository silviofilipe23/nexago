/**
 * Clubinho — gestor confirma o pagamento feito NA ARENA (dinheiro, maquininha, PIX direto).
 *
 * - Vaga `confirmed` + `onsite` (reservou "pago na arena" ou foi adicionada pela equipe):
 *   marca `onsitePaid` — a vaga já era do atleta, só registra que o dinheiro entrou.
 * - Vaga `pending_payment` (gerou o PIX e acabou pagando no balcão): a cobrança online é
 *   cancelada ANTES de converter, e a vaga vira `confirmed` + `onsite` já paga. Se o Asaas
 *   recusar o cancelamento (o PIX pode ter sido pago agora), nada muda — o webhook confirma.
 * - PIX já confirmado: recusa — o pagamento entrou online.
 *
 * Pagamento na arena não passa pela plataforma: sem taxa e sem crédito na carteira.
 * `paid: false` desfaz a marcação de uma vaga onsite (clique errado); não volta para PIX.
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
import {asaasArenaSecrets} from "./asaas-client";
import {deleteAsaasPaymentOrThrow} from "./asaas-booking-payment";
import {ARENA_CLUB_SESSIONS, CLUB_PARTICIPANTS} from "./arena-club-constants";
import {parseClubSession, requireArenaManager} from "./arena-club";

export interface ConfirmOnsitePaymentDeps {
  /** Cancela a cobrança PIX aberta; lança se ela não puder ser cancelada (ex.: já paga). */
  deletePayment: (paymentId: string) => Promise<void>;
  notify: (input: {
    userId: string;
    title: string;
    body: string;
    type: string;
    data: Record<string, string>;
  }) => Promise<void>;
}

const defaultDeps: ConfirmOnsitePaymentDeps = {
  deletePayment: (paymentId) => deleteAsaasPaymentOrThrow(paymentId),
  notify: async (input) => {
    await deliverNotificationToUser({...input, requireInteraction: false});
  },
};

export type ConfirmOnsitePaymentOutcome = "marked_paid" | "converted" | "unmarked" | "unchanged";

export interface ConfirmOnsitePaymentResult {
  participantId: string;
  outcome: ConfirmOnsitePaymentOutcome;
}

function trimmedString(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

function formatDateBr(dateKey: string): string {
  const [y, m, d] = dateKey.split("-");
  return y && m && d ? `${d}/${m}` : dateKey;
}

export async function confirmClubParticipantPaymentCore(
  db: Firestore,
  sessionId: string,
  participantId: string,
  input: {paid: boolean; byUid: string},
  deps: ConfirmOnsitePaymentDeps = defaultDeps,
): Promise<ConfirmOnsitePaymentResult> {
  const sessionRef = db.collection(ARENA_CLUB_SESSIONS).doc(sessionId);
  const participantRef = sessionRef.collection(CLUB_PARTICIPANTS).doc(participantId);

  const participantSnap = await participantRef.get();
  if (!participantSnap.exists) {
    throw new HttpsError("not-found", "Participante não encontrado.");
  }
  const before = participantSnap.data() as Record<string, unknown>;
  const statusBefore = String(before["status"] ?? "");

  // PIX pendente pago no balcão: solta a cobrança online primeiro. Se o Asaas recusar,
  // o PIX pode ter acabado de ser pago — não converte, o webhook resolve.
  if (input.paid && statusBefore === "pending_payment") {
    const asaasPaymentId = trimmedString(before["asaasPaymentId"]);
    if (asaasPaymentId) {
      try {
        await deps.deletePayment(asaasPaymentId);
      } catch (e) {
        logger.warn("confirmClubParticipantPayment: cobrança PIX não cancelada", {
          sessionId, participantId, asaasPaymentId, error: e,
        });
        throw new HttpsError(
          "failed-precondition",
          "Não deu para cancelar o PIX deste atleta — ele pode ter acabado de pagar. " +
          "Aguarde alguns instantes e confira a lista.",
        );
      }
    }
  }

  let sessionInfo = {clubName: "clubinho", date: "", arenaId: ""};
  const outcome = await db.runTransaction(async (tx: Transaction) => {
    const sessionSnap = await tx.get(sessionRef);
    if (!sessionSnap.exists) {
      throw new HttpsError("not-found", "Sessão do clubinho não encontrada.");
    }
    const session = parseClubSession(sessionSnap.data() as Record<string, unknown>);
    sessionInfo = {clubName: session.clubName, date: session.date, arenaId: session.arenaId};
    if (session.status === "canceled") {
      throw new HttpsError("failed-precondition", "Esta sessão foi cancelada.");
    }

    const pSnap = await tx.get(participantRef);
    const p = (pSnap.data() ?? {}) as Record<string, unknown>;
    const status = String(p["status"] ?? "");
    const method = p["paymentMethod"] === "onsite" ? "onsite" : "pix";
    const alreadyPaid = p["onsitePaid"] === true;

    if (!input.paid) {
      if (status !== "confirmed" || method !== "onsite") {
        throw new HttpsError("failed-precondition", "Só dá para desfazer pagamento feito na arena.");
      }
      if (!alreadyPaid) return "unchanged" as const;
      tx.set(participantRef, {
        onsitePaid: false,
        onsitePaidAt: null,
        onsitePaidByUid: null,
        updatedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      return "unmarked" as const;
    }

    const paidFields = {
      onsitePaid: true,
      onsitePaidAt: FieldValue.serverTimestamp(),
      onsitePaidByUid: input.byUid,
      updatedAt: FieldValue.serverTimestamp(),
    };

    if (status === "confirmed") {
      if (method === "pix") {
        throw new HttpsError("failed-precondition", "Este atleta já pagou pelo PIX.");
      }
      if (alreadyPaid) return "unchanged" as const;
      tx.set(participantRef, paidFields, {merge: true});
      return "marked_paid" as const;
    }

    if (status === "pending_payment") {
      if (session.status !== "scheduled") {
        throw new HttpsError("failed-precondition", "Esta sessão não está mais aberta.");
      }
      tx.set(participantRef, {
        ...paidFields,
        status: "confirmed",
        paymentMethod: "onsite",
        amountReais: session.priceReais,
        platformFeeReais: 0,
        netReais: 0,
        asaasPaymentId: null,
        pixCopyPaste: null,
        paymentExpiresAt: null,
        confirmedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      tx.set(sessionRef, {
        confirmedCount: session.confirmedCount + 1,
        pendingCount: Math.max(0, session.pendingCount - 1),
      }, {merge: true});
      return "converted" as const;
    }

    throw new HttpsError("failed-precondition", "Este participante já saiu da lista.");
  });

  const athleteId = trimmedString(before["athleteId"]);
  if (outcome === "converted" && athleteId) {
    const {clubName, date, arenaId} = sessionInfo;
    try {
      await deps.notify({
        userId: athleteId,
        title: "Vaga confirmada! 🎾",
        body: `A arena registrou seu pagamento do ${clubName}` +
          (date ? ` (${formatDateBr(date)})` : "") + ". Seu nome está na lista.",
        type: "club_join_confirmed",
        data: {clubSessionId: sessionId, arenaId},
      });
    } catch (e) {
      logger.warn("confirmClubParticipantPayment: notificação falhou", {sessionId, error: e});
    }
  }

  return {participantId, outcome};
}

interface ConfirmPaymentCallableInput {
  sessionId?: string;
  participantId?: string;
  paid?: boolean;
}

export const confirmArenaClubParticipantPayment = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Faça login para continuar.");
  }
  const input = (request.data ?? {}) as ConfirmPaymentCallableInput;
  const sessionId = input.sessionId?.trim() ?? "";
  const participantId = input.participantId?.trim() ?? "";
  if (!sessionId || !participantId) {
    throw new HttpsError("invalid-argument", "Sessão ou participante inválido.");
  }

  const db = getFirestore();
  const sessionSnap = await db.collection(ARENA_CLUB_SESSIONS).doc(sessionId).get();
  if (!sessionSnap.exists) {
    throw new HttpsError("not-found", "Sessão do clubinho não encontrada.");
  }
  const session = parseClubSession(sessionSnap.data() as Record<string, unknown>);
  await requireArenaManager(db, session.arenaId, uid);

  const result = await confirmClubParticipantPaymentCore(db, sessionId, participantId, {
    paid: input.paid !== false,
    byUid: uid,
  });
  logger.info("confirmArenaClubParticipantPayment", {sessionId, ...result});
  return {sessionId, ...result};
});
