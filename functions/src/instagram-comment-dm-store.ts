import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {
  parseKeywordTrigger,
  replyDeadlineMs,
  type IgCommentEvent,
  type KeywordTrigger,
  type SendErrorKind,
} from "./instagram-comment-dm-model";

/**
 * Comentário → DM no Instagram: fila no Firestore.
 *
 * `instagramCommentReplies/{commentId}` — um doc por comentário que casou com
 * um gatilho. O id do doc É o id do comentário: o `create` falha se o webhook
 * chegar de novo, e isso garante uma DM por comentário mesmo com os reenvios
 * da Meta. Estados: `pending` → `sent` | `failed` | `expired`; `skipped`
 * quando a pessoa já recebeu a DM desse gatilho.
 *
 * `instagramKeywordTriggers/{triggerId}/recipients/{igUserId}` — quem já
 * recebeu a DM do gatilho (uma por pessoa). Sai quando o envio falha ou
 * expira, para um novo comentário da pessoa ainda poder dar certo.
 */

export const TRIGGERS_COLLECTION = "instagramKeywordTriggers";
export const REPLIES_COLLECTION = "instagramCommentReplies";
const RECIPIENTS_SUBCOLLECTION = "recipients";
/** O texto do comentário fica no doc só para auditoria. */
const MAX_STORED_COMMENT_CHARS = 300;
const MAX_STORED_ERROR_CHARS = 500;

export type EnqueueOutcome = "queued" | "duplicate_comment" | "already_sent_to_user";
export type ProcessOutcome = "sent" | "failed" | "expired" | "ignored";

export interface PrivateReplyInput {
  igAccountId: string;
  commentId: string;
  message: string;
}

export type SendResult =
  | {ok: true; messageId: string | null}
  | {ok: false; kind: SendErrorKind; code: number | null; message: string};

export type SendPrivateReply = (input: PrivateReplyInput) => Promise<SendResult>;

export interface ProcessDeps {
  send: SendPrivateReply;
  nowMs: number;
}

/** Lançado em erro passageiro: o gatilho do Firestore tenta de novo. */
export class RetryableSendError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "RetryableSendError";
  }
}

function recipientPath(triggerId: string, igUserId: string): string {
  return `${TRIGGERS_COLLECTION}/${triggerId}/${RECIPIENTS_SUBCOLLECTION}/${igUserId}`;
}

export async function loadActiveTriggers(db: Firestore): Promise<KeywordTrigger[]> {
  const snap = await db.collection(TRIGGERS_COLLECTION).where("active", "==", true).get();
  return snap.docs
    .map((doc) => parseKeywordTrigger(doc.id, doc.data()))
    .filter((t): t is KeywordTrigger => t != null);
}

/** Registra o comentário na fila. Idempotente: o mesmo comentário nunca entra duas vezes. */
export async function enqueueCommentReply(
  db: Firestore,
  event: IgCommentEvent,
  trigger: KeywordTrigger,
  nowMs: number,
): Promise<EnqueueOutcome> {
  const replyRef = db.doc(`${REPLIES_COLLECTION}/${event.commentId}`);
  const recipientRef = db.doc(recipientPath(trigger.id, event.fromId));
  const now = Timestamp.fromMillis(nowMs);
  return db.runTransaction(async (tx) => {
    const [reply, recipient] = [await tx.get(replyRef), await tx.get(recipientRef)];
    if (reply.exists) return "duplicate_comment";
    const base = {
      triggerId: trigger.id,
      tournamentId: trigger.tournamentId,
      igAccountId: event.igAccountId,
      mediaId: event.mediaId,
      fromId: event.fromId,
      fromUsername: event.fromUsername,
      commentText: event.text.slice(0, MAX_STORED_COMMENT_CHARS),
      parentId: event.parentId,
      commentAt: Timestamp.fromMillis(event.eventAtMs),
      createdAt: now,
    };
    if (recipient.exists) {
      tx.create(replyRef, {...base, status: "skipped", reason: "already_sent_to_user"});
      return "already_sent_to_user";
    }
    tx.create(replyRef, {
      ...base,
      status: "pending",
      message: trigger.message,
      deadlineAt: Timestamp.fromMillis(replyDeadlineMs(event.eventAtMs)),
      attempts: 0,
    });
    tx.create(recipientRef, {commentId: event.commentId, createdAt: now});
    return "queued";
  });
}

function lastError(code: number | null, message: string) {
  return {code, message: message.slice(0, MAX_STORED_ERROR_CHARS)};
}

/**
 * Envia a DM de um pedido pendente. Erro passageiro lança `RetryableSendError`
 * (o gatilho tenta de novo até o prazo); os outros desfechos ficam gravados.
 *
 * Se a função cair depois de enviar e antes de gravar `sent`, a nova tentativa
 * reenvia; a Meta recusa a segunda private reply do mesmo comentário, então a
 * pessoa nunca recebe duas DMs (o doc fica `failed` nesse caso raro).
 */
export async function processCommentReply(
  db: Firestore,
  commentId: string,
  deps: ProcessDeps,
): Promise<ProcessOutcome> {
  const replyRef = db.doc(`${REPLIES_COLLECTION}/${commentId}`);
  const data = (await replyRef.get()).data();
  if (!data || data.status !== "pending") return "ignored";

  const recipientRef = db.doc(recipientPath(String(data.triggerId), String(data.fromId)));
  const now = Timestamp.fromMillis(deps.nowMs);
  if (deps.nowMs > (data.deadlineAt as Timestamp).toMillis()) {
    await replyRef.update({status: "expired", finishedAt: now});
    await recipientRef.delete();
    return "expired";
  }

  const result = await deps.send({
    igAccountId: String(data.igAccountId),
    commentId,
    message: String(data.message),
  });
  const attempts = (typeof data.attempts === "number" ? data.attempts : 0) + 1;
  if (result.ok) {
    await replyRef.update({status: "sent", messageId: result.messageId, sentAt: now, attempts});
    return "sent";
  }
  if (result.kind === "retry") {
    await replyRef.update({attempts, lastError: lastError(result.code, result.message)});
    throw new RetryableSendError(`private reply ${commentId}: ${result.message}`);
  }
  await replyRef.update({
    status: "failed",
    attempts,
    lastError: lastError(result.code, result.message),
    finishedAt: now,
  });
  await recipientRef.delete();
  return "failed";
}
