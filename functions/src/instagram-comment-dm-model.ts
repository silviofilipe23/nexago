import {createHmac, timingSafeEqual} from "node:crypto";

/**
 * Comentário → DM no Instagram: regras puras (sem rede nem Firestore).
 *
 * Quem comenta a palavra-chave de um gatilho (ex.: "INSCREVER") recebe uma
 * private reply com o link do torneio. Números da documentação da Meta
 * (Instagram API with Instagram Login), conferidos em 15/12/2026:
 * - private reply: UMA mensagem por comentário, em até 7 dias do comentário;
 * - texto da mensagem: até 1000 bytes em UTF-8;
 * - 750 private replies por hora por conta (posts e reels);
 * - webhook que falhou é reenviado por até 36h: o mesmo evento pode chegar
 *   mais de uma vez.
 * Setup e operação: `docs/instagram-comment-dm.md`.
 */

export const IG_GRAPH_HOST = "https://graph.instagram.com";
export const IG_GRAPH_API_VERSION = "v27.0";

const HOUR_MS = 60 * 60 * 1000;
export const PRIVATE_REPLY_WINDOW_MS = 7 * 24 * HOUR_MS;
/** Folga para não encostar no limite da Meta (relógios, fila, novas tentativas). */
export const PRIVATE_REPLY_SAFETY_MARGIN_MS = HOUR_MS;
export const MAX_MESSAGE_BYTES = 1000;

/** `time` do webhook vem em segundos; abaixo disso não é um epoch em ms. */
const EPOCH_MS_THRESHOLD = 1e12;
/** Ids da Meta são numéricos; isto também os torna ids de documento seguros. */
const SAFE_ID = /^[A-Za-z0-9_-]{1,128}$/;
const SIGNATURE_PREFIX = "sha256=";
const SHA256_HEX_LENGTH = 64;

/** Códigos de erro da Graph API que pedem nova tentativa: temporário e limites de uso. */
const RETRYABLE_GRAPH_CODES = new Set([1, 2, 4, 17, 32, 613]);
const SERVER_ERROR_STATUS = 500;

export interface IgCommentEvent {
  /** Conta profissional que recebeu o comentário (`entry.id`). */
  igAccountId: string;
  commentId: string;
  mediaId: string;
  fromId: string;
  fromUsername: string | null;
  text: string;
  /** Preenchido quando o comentário é resposta a outro. */
  parentId: string | null;
  eventAtMs: number;
}

export interface KeywordTrigger {
  id: string;
  active: boolean;
  /** Já normalizadas (`normalizeForMatch`). */
  keywords: string[];
  /** Posts em que o gatilho vale; vazio = todos. */
  mediaIds: string[];
  /** Texto final da DM, com o link. */
  message: string;
  tournamentId: string | null;
}

export type SendErrorKind = "retry" | "permanent";

export interface PrivateReplyRequest {
  url: string;
  init: RequestInit;
}

type Raw = Record<string, unknown>;

function asRecord(value: unknown): Raw | null {
  return value != null && typeof value === "object" && !Array.isArray(value) ? value as Raw : null;
}

function safeId(value: unknown): string | null {
  const id = typeof value === "number" ? String(value) : value;
  return typeof id === "string" && SAFE_ID.test(id) ? id : null;
}

export function utf8Bytes(text: string): number {
  return Buffer.byteLength(text, "utf8");
}

/** Confere `X-Hub-Signature-256`: HMAC-SHA256 do corpo bruto com o app secret. */
export function verifyMetaSignature(
  rawBody: Buffer,
  header: string | undefined,
  appSecret: string,
): boolean {
  if (!appSecret || !header?.startsWith(SIGNATURE_PREFIX)) return false;
  const received = header.slice(SIGNATURE_PREFIX.length);
  if (received.length !== SHA256_HEX_LENGTH) return false;
  const expected = createHmac("sha256", appSecret).update(rawBody).digest("hex");
  return timingSafeEqual(Buffer.from(received, "utf8"), Buffer.from(expected, "utf8"));
}

/** Verificação do webhook (GET): devolve o `hub.challenge` ou `null` para recusar. */
export function verifyWebhookChallenge(query: Raw, expectedToken: string): string | null {
  const challenge = query["hub.challenge"];
  if (!expectedToken || query["hub.mode"] !== "subscribe") return null;
  if (query["hub.verify_token"] !== expectedToken) return null;
  return typeof challenge === "string" && challenge ? challenge : null;
}

function parseChange(igAccountId: string, eventAtMs: number, change: unknown): IgCommentEvent | null {
  const record = asRecord(change);
  if (record?.field !== "comments") return null;
  const value = asRecord(record.value);
  if (!value) return null;
  // A Meta documenta os dois formatos: `comment_id` (Business Login) e `id`.
  const commentId = safeId(value.comment_id ?? value.id);
  const from = asRecord(value.from);
  const fromId = safeId(from?.id);
  const mediaId = safeId(asRecord(value.media)?.id);
  const text = typeof value.text === "string" ? value.text : "";
  if (!commentId || !fromId || !mediaId || !text.trim()) return null;
  return {
    igAccountId,
    commentId,
    mediaId,
    fromId,
    fromUsername: typeof from?.username === "string" ? from.username : null,
    text,
    parentId: safeId(value.parent_id),
    eventAtMs,
  };
}

/** Lê os comentários de um POST do webhook. Ignora live, menções e qualquer coisa malformada. */
export function parseCommentEvents(body: unknown, nowMs: number = Date.now()): IgCommentEvent[] {
  const root = asRecord(body);
  if (root?.object !== "instagram" || !Array.isArray(root.entry)) return [];
  const events: IgCommentEvent[] = [];
  for (const rawEntry of root.entry) {
    const entry = asRecord(rawEntry);
    const igAccountId = safeId(entry?.id);
    if (!entry || !igAccountId || !Array.isArray(entry.changes)) continue;
    const time = typeof entry.time === "number" && entry.time > 0 ? entry.time : null;
    const eventAtMs = time == null ? nowMs : time < EPOCH_MS_THRESHOLD ? time * 1000 : time;
    for (const change of entry.changes) {
      const event = parseChange(igAccountId, eventAtMs, change);
      if (event) events.push(event);
    }
  }
  return events;
}

/** Sem acento, maiúsculas, só letras e números separados por um espaço. */
export function normalizeForMatch(text: string): string {
  return text
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toUpperCase()
    .split(/[^A-Z0-9]+/)
    .filter(Boolean)
    .join(" ");
}

/** A palavra-chave aparece como palavra(s) inteira(s): "INSCREVER!" casa, "reinscrever" não. */
export function commentMatchesKeyword(text: string, keyword: string): boolean {
  const needle = normalizeForMatch(keyword);
  if (!needle) return false;
  return ` ${normalizeForMatch(text)} `.includes(` ${needle} `);
}

function stringList(value: unknown): string[] | null {
  if (value == null) return [];
  if (!Array.isArray(value) || !value.every((v) => typeof v === "string")) return null;
  return value as string[];
}

/** Valida um `instagramKeywordTriggers/{id}`. `null` = gatilho inválido, não usar. */
export function parseKeywordTrigger(id: string, data: unknown): KeywordTrigger | null {
  const record = asRecord(data);
  if (!record || typeof record.active !== "boolean") return null;
  const rawKeywords = stringList(record.keywords);
  const mediaIds = stringList(record.mediaIds);
  if (!rawKeywords || !mediaIds) return null;
  const keywords = rawKeywords.map(normalizeForMatch).filter(Boolean);
  const message = typeof record.message === "string" ? record.message.trim() : "";
  if (keywords.length === 0 || !message || utf8Bytes(message) > MAX_MESSAGE_BYTES) return null;
  const tournamentId = typeof record.tournamentId === "string" && record.tournamentId ?
    record.tournamentId : null;
  return {id, active: record.active, keywords, mediaIds, message, tournamentId};
}

/**
 * O gatilho que responde a este comentário: primeiro os do próprio post, depois
 * os gerais. Comentário da própria conta nunca dispara.
 */
export function findMatchingTrigger(
  event: IgCommentEvent,
  triggers: readonly KeywordTrigger[],
): KeywordTrigger | null {
  if (event.fromId === event.igAccountId) return null;
  const matches = (t: KeywordTrigger) =>
    t.active && t.keywords.some((k) => commentMatchesKeyword(event.text, k));
  const forPost = triggers.find((t) => t.mediaIds.includes(event.mediaId) && matches(t));
  return forPost ?? triggers.find((t) => t.mediaIds.length === 0 && matches(t)) ?? null;
}

/** Último instante em que ainda mandamos a DM. */
export function replyDeadlineMs(commentAtMs: number): number {
  return commentAtMs + PRIVATE_REPLY_WINDOW_MS - PRIVATE_REPLY_SAFETY_MARGIN_MS;
}

export function buildPrivateReplyRequest(
  igAccountId: string,
  commentId: string,
  message: string,
  accessToken: string,
): PrivateReplyRequest {
  return {
    url: `${IG_GRAPH_HOST}/${IG_GRAPH_API_VERSION}/${igAccountId}/messages`,
    init: {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${accessToken}`,
      },
      body: JSON.stringify({recipient: {comment_id: commentId}, message: {text: message}}),
    },
  };
}

/** Erro da Graph API → tentar de novo (passageiro) ou desistir (permanente). */
export function classifySendError(status: number, body: unknown): SendErrorKind {
  if (status >= SERVER_ERROR_STATUS) return "retry";
  const error = asRecord(asRecord(body)?.error);
  if (error?.is_transient === true) return "retry";
  return typeof error?.code === "number" && RETRYABLE_GRAPH_CODES.has(error.code) ? "retry" : "permanent";
}
