/**
 * Peças de Firestore/Asaas/push comuns às operações que trocam dupla de lado no qualify
 * (`organizerMoveQualifySide`, `organizerSwapQualifySides`, `organizerDistributeQualifyByLevel`).
 */
import {HttpsError} from "firebase-functions/v2/https";
import {
  FieldPath,
  FieldValue,
  type DocumentReference,
  type Firestore,
  type Query,
} from "firebase-admin/firestore";
import {artifactsInscriptionsPath} from "./firebase-paths";
import {cancelOpenPixChargesOrThrow} from "./tournament-registration-pix-cancel";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";
import {deliverNotificationToUser} from "./notification-delivery";
import {resolveCategoryMatchKeys} from "./tournament-registration-guards";
import {qualifySideMoveNotification, type QualifySide} from "./qualify-side-move";

/** Motivo gravado no `pixPending` cancelado pela troca de lado. */
export const PIX_CANCELLED_QUALIFY_SIDE_MOVED = "qualifySideMoved";

const MAX_IN_CLAUSE = 30;

export function sideBlockError(block: {reason: string; message: string}): HttpsError {
  return new HttpsError("failed-precondition", block.message, {reason: block.reason});
}

/** Chaves equivalentes da categoria, já limpas (o `in` do Firestore aceita até 30). */
export function categoryKeysOf(tournament: Record<string, unknown>, categoryId: string): string[] {
  return [...resolveCategoryMatchKeys(tournament, categoryId)].filter((k) => k !== "");
}

/** Inscrições do torneio cujo `categoryId` é uma das chaves (fila de espera inclusive). */
export function inscriptionsInCategoriesQuery(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  keys: readonly string[],
): Query | null {
  const unique = [...new Set(keys)].slice(0, MAX_IN_CLAUSE);
  if (unique.length === 0) return null;
  return db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "in", unique);
}

/** União de equipe e inscrição: com equipe, `registrationAthleteUids` ignora os
 *  `participantUids` da inscrição — doc de equipe incompleto deixaria a checagem cega. */
export function entrantUidsOf(
  registration: Record<string, unknown>,
  team: Record<string, unknown> | null,
): string[] {
  return [...new Set([
    ...registrationAthleteUids(registration, team),
    ...registrationAthleteUids(registration, null),
  ])];
}

/**
 * Cancela as cobranças PIX ABERTAS da inscrição e marca o `pixPending` como `cancelled`; o doc
 * `paid` fica (é o registro do pagamento). Chamar só depois de todas as travas passarem. Falha
 * do Asaas propaga: a inscrição fica intacta e o organizador tenta de novo.
 */
export async function cancelOpenPixForSideMove(
  db: Firestore,
  regRef: DocumentReference,
): Promise<void> {
  const openPix = (await regRef.collection("pixPending").get()).docs.filter((d) => {
    const status = d.data()?.status;
    return status !== "paid" && status !== "cancelled";
  });
  if (openPix.length === 0) return;
  await cancelOpenPixChargesOrThrow({registrationId: regRef.id, pendingDocs: openPix});
  const batch = db.batch();
  for (const doc of openPix) {
    batch.set(doc.ref, {
      status: "cancelled",
      cancelledReason: PIX_CANCELLED_QUALIFY_SIDE_MOVED,
      updatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
  }
  await batch.commit();
}

/** Campos gravados na inscrição que trocou de lado. */
export function sideMovedFields(toCategoryId: string, uid: string): Record<string, unknown> {
  return {
    categoryId: toCategoryId,
    qualifySideMovedAt: FieldValue.serverTimestamp(),
    qualifySideMovedBy: uid,
    updatedAt: FieldValue.serverTimestamp(),
  };
}

/** Push best-effort aos atletas da dupla movida. `mainName` = nome da categoria principal. */
export async function notifySideMoved(params: {
  athleteUids: readonly string[];
  toSide: QualifySide;
  mainName: string;
  tournamentId: string;
}): Promise<void> {
  const notice = qualifySideMoveNotification({toSide: params.toSide, categoryName: params.mainName});
  await Promise.all(params.athleteUids.map((athleteUid) =>
    deliverNotificationToUser({
      userId: athleteUid,
      title: notice.title,
      body: notice.body,
      type: "tournament_registration_side_moved",
      data: {tournamentId: params.tournamentId, url: `/torneios/${params.tournamentId}`},
    }).catch(() => undefined),
  ));
}

/** Docs por id em lotes de `in` (até 30). Ids vazios e repetidos são ignorados. */
export async function fetchDocsByIds(
  db: Firestore,
  path: string,
  ids: readonly string[],
): Promise<Map<string, Record<string, unknown>>> {
  const out = new Map<string, Record<string, unknown>>();
  const unique = [...new Set(ids.filter((id) => id.length > 0))];
  for (let i = 0; i < unique.length; i += MAX_IN_CLAUSE) {
    const snap = await db
      .collection(path)
      .where(FieldPath.documentId(), "in", unique.slice(i, i + MAX_IN_CLAUSE))
      .get();
    for (const doc of snap.docs) out.set(doc.id, doc.data());
  }
  return out;
}
