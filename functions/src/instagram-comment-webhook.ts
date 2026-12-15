import {onRequest} from "firebase-functions/v2/https";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {defineSecret} from "firebase-functions/params";
import {getFirestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {
  findMatchingTrigger,
  parseCommentEvents,
  verifyMetaSignature,
  verifyWebhookChallenge,
  type KeywordTrigger,
} from "./instagram-comment-dm-model";
import {
  REPLIES_COLLECTION,
  enqueueCommentReply,
  loadActiveTriggers,
  processCommentReply,
  type EnqueueOutcome,
} from "./instagram-comment-dm-store";
import {rotateInstagramAccessToken, sendPrivateReply} from "./instagram-graph-client";

/**
 * Comentário → DM no Instagram: os endpoints.
 *
 * 1. `instagramWebhook` recebe os eventos da Meta, confere a assinatura e põe
 *    na fila cada comentário que casa com um gatilho. Responde 200 logo.
 * 2. `onInstagramCommentReplyCreated` manda a private reply de cada pedido.
 * 3. `refreshInstagramAccessToken` renova o token de 60 dias todo mês.
 * Regras e números da Meta: `instagram-comment-dm-model.ts`.
 * Setup: `docs/instagram-comment-dm.md`.
 */

const IG_APP_SECRET = defineSecret("IG_APP_SECRET");
const IG_WEBHOOK_VERIFY_TOKEN = defineSecret("IG_WEBHOOK_VERIFY_TOKEN");

const TRIGGERS_CACHE_MS = 60 * 1000;
let triggersCache: {value: KeywordTrigger[]; expiresAtMs: number} | null = null;

async function activeTriggers(nowMs: number): Promise<KeywordTrigger[]> {
  if (triggersCache && triggersCache.expiresAtMs > nowMs) return triggersCache.value;
  const value = await loadActiveTriggers(getFirestore());
  triggersCache = {value, expiresAtMs: nowMs + TRIGGERS_CACHE_MS};
  return value;
}

function secretValue(secret: {value: () => string}): string {
  try {
    return secret.value().trim();
  } catch {
    return "";
  }
}

export const instagramWebhook = onRequest({
  region: CLIENT_FACING_REGIONS,
  secrets: [IG_APP_SECRET, IG_WEBHOOK_VERIFY_TOKEN],
}, async (req, res) => {
  if (req.method === "GET") {
    const challenge = verifyWebhookChallenge(req.query as Record<string, unknown>, secretValue(IG_WEBHOOK_VERIFY_TOKEN));
    if (challenge == null) {
      logger.warn("instagramWebhook: verificação recusada");
      res.status(403).send("Forbidden");
      return;
    }
    res.status(200).send(challenge);
    return;
  }
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }
  if (!verifyMetaSignature(req.rawBody, req.get("X-Hub-Signature-256"), secretValue(IG_APP_SECRET))) {
    logger.warn("instagramWebhook: assinatura inválida");
    res.status(403).send("Forbidden");
    return;
  }

  const nowMs = Date.now();
  const events = parseCommentEvents(req.body, nowMs);
  try {
    const triggers = events.length > 0 ? await activeTriggers(nowMs) : [];
    const outcomes: Partial<Record<EnqueueOutcome | "no_match", number>> = {};
    for (const event of events) {
      const trigger = findMatchingTrigger(event, triggers);
      const outcome = trigger ? await enqueueCommentReply(getFirestore(), event, trigger, nowMs) : "no_match";
      outcomes[outcome] = (outcomes[outcome] ?? 0) + 1;
    }
    if (events.length > 0) logger.info("instagramWebhook: comentários processados", outcomes);
    res.status(200).send("EVENT_RECEIVED");
  } catch (error) {
    // 500 faz a Meta reenviar; a fila é idempotente, então reprocessar é seguro.
    logger.error("instagramWebhook: falha ao enfileirar comentários", error);
    res.status(500).send("Internal Server Error");
  }
});

export const onInstagramCommentReplyCreated = onDocumentCreated({
  document: `${REPLIES_COLLECTION}/{commentId}`,
  // Erro passageiro lança e o Eventarc tenta de novo; o prazo da Meta encerra as tentativas.
  retry: true,
}, async (event) => {
  const commentId = event.params.commentId;
  const outcome = await processCommentReply(getFirestore(), commentId, {send: sendPrivateReply, nowMs: Date.now()});
  if (outcome === "failed") {
    logger.error("onInstagramCommentReplyCreated: DM não enviada", {commentId});
  } else if (outcome !== "ignored") {
    logger.info("onInstagramCommentReplyCreated", {commentId, outcome});
  }
});

export const refreshInstagramAccessToken = onSchedule({
  // Todo dia 1º: o token vale 60 dias, então sobra um mês de margem se uma rodada falhar.
  schedule: "0 9 1 * *",
  timeZone: "America/Sao_Paulo",
}, async () => {
  const expiresInSec = await rotateInstagramAccessToken();
  logger.info("refreshInstagramAccessToken: token renovado", {expiresInDays: Math.floor(expiresInSec / 86400)});
});
