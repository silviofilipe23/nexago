import {onCall, HttpsError} from "firebase-functions/v2/https";
import {
  FieldValue,
  getFirestore,
  type Firestore,
  type Query,
  type QuerySnapshot,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {assertCanManageTournament} from "./tournament-acl";
import {artifactsInscriptionsPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {asaasArenaSecrets} from "./asaas-client";
import {cancelOpenPixChargesOrThrow} from "./tournament-registration-pix-cancel";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";
import {deliverNotificationToUser} from "./notification-delivery";
import {
  findCategory,
  resolveCategoryCapacity,
  resolveCategoryMatchKeys,
} from "./tournament-registration-guards";
import {
  qualifySideAthleteClashBlock,
  qualifySideCapacityBlock,
  qualifySideMoveNotification,
  qualifySideMoveTarget,
  qualifySideTeamPatch,
  type QualifySideMoveBlock,
  type QualifySideMoveTarget,
} from "./qualify-side-move";

/** Motivo gravado no `pixPending` cancelado pela troca de lado. */
const PIX_CANCELLED_QUALIFY_SIDE_MOVED = "qualifySideMoved";

function blockError(block: QualifySideMoveBlock): HttpsError {
  return new HttpsError("failed-precondition", block.message, {reason: block.reason});
}

/** Inscrições da categoria de destino (todas as chaves equivalentes, fila de espera inclusive). */
function destinationQuery(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  tournament: Record<string, unknown>,
  toCategoryId: string,
): Query | null {
  // `in` aceita no máximo 10 valores; as chaves de uma categoria são 4 no pior caso.
  const keys = [...resolveCategoryMatchKeys(tournament, toCategoryId)].filter((k) => k !== "").slice(0, 10);
  if (keys.length === 0) return null;
  return db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "in", keys);
}

/**
 * Todas as travas da troca para o estado lido: lado/chave/fila, vagas do destino (mesma conta do
 * guard de inscrição — fora da fila de espera) e atleta que já está do outro lado. Lança.
 */
function assertMovable(params: {
  tournament: Record<string, unknown>;
  registration: Record<string, unknown>;
  team: Record<string, unknown> | null;
  destination: QuerySnapshot | null;
}): QualifySideMoveTarget {
  const {tournament, registration, team, destination} = params;
  const target = qualifySideMoveTarget(tournament, registration);
  if (!target.ok) throw blockError(target);

  const docs = (destination?.docs ?? []).map((d) => d.data() ?? {});
  const capacityBlock = qualifySideCapacityBlock({
    toSide: target.toSide,
    capacity: resolveCategoryCapacity(findCategory(tournament, target.toCategoryId)),
    occupied: docs.filter((d) => d.waitlist !== true).length,
  });
  if (capacityBlock) throw blockError(capacityBlock);

  // União de equipe e inscrição: com equipe, `registrationAthleteUids` ignora os
  // `participantUids` da inscrição — doc de equipe incompleto deixaria a checagem cega.
  const clash = qualifySideAthleteClashBlock({
    entrantUids: [
      ...registrationAthleteUids(registration, team),
      ...registrationAthleteUids(registration, null),
    ],
    destinationInscriptions: docs,
  });
  if (clash) throw blockError(clash);
  return target;
}

/**
 * O organizador troca a dupla de lado: da chave principal para o qualify da mesma categoria, ou
 * do qualify direto para a principal. Muda só o `categoryId` da inscrição (e do doc da equipe,
 * quando é deste torneio); vagas e vínculo do torneio ficam como estão. O valor já pago fica
 * onde está — a diferença de taxa é acertada à mão pelo organizador (decisão de 02/12/2026).
 *
 * `secrets`: cobrança PIX em aberto é cancelada antes da troca, para a próxima sair com a taxa
 * do novo lado — sem o segredo, `getAsaasApiKey()` lança.
 */
export const organizerMoveQualifySide = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const registrationId = String(request.data?.registrationId ?? "").trim();
  if (!registrationId) throw new HttpsError("invalid-argument", "registrationId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const regRef = db.doc(`${artifactsInscriptionsPath(projectId)}/${registrationId}`);
  const regSnap = await regRef.get();
  if (!regSnap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");
  const registration = regSnap.data() ?? {};
  const tournamentId = String(registration.tournamentId ?? "").trim();
  if (!tournamentId) throw new HttpsError("failed-precondition", "Torneio inválido");

  await assertCanManageTournament(db, uid, tournamentId);
  const tournamentRef = db.doc(`tournaments/${tournamentId}`);
  const teamId = String(registration.teamId ?? "").trim();
  const teamRef = teamId ? db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`) : null;

  // Checagem completa ANTES de mexer em cobrança: troca que vai ser recusada (lotado, atleta do
  // outro lado) não pode matar o QR do atleta. A transação abaixo checa de novo.
  {
    const tournament = (await tournamentRef.get()).data() ?? {};
    const preTarget = qualifySideMoveTarget(tournament, registration);
    if (!preTarget.ok) throw blockError(preTarget);
    const query = destinationQuery(db, projectId, tournamentId, tournament, preTarget.toCategoryId);
    const teamSnap = teamRef ? await teamRef.get() : null;
    assertMovable({
      tournament,
      registration,
      team: teamSnap?.exists ? teamSnap.data() ?? null : null,
      destination: query ? await query.get() : null,
    });
  }

  // Só as cobranças ABERTAS morrem (o doc `paid` é o registro do pagamento e fica). Falha do
  // Asaas propaga: a inscrição fica intacta e o organizador tenta de novo.
  const openPix = (await regRef.collection("pixPending").get()).docs.filter((d) => {
    const status = d.data()?.status;
    return status !== "paid" && status !== "cancelled";
  });
  await cancelOpenPixChargesOrThrow({registrationId, pendingDocs: openPix});
  if (openPix.length > 0) {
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

  const result = await db.runTransaction(async (tx) => {
    const [tSnap, rSnap, teamSnap] = await Promise.all([
      tx.get(tournamentRef),
      tx.get(regRef),
      teamRef ? tx.get(teamRef) : Promise.resolve(null),
    ]);
    if (!rSnap.exists) throw new HttpsError("not-found", "Inscrição não encontrada");
    const tournament = tSnap.data() ?? {};
    const reg = rSnap.data() ?? {};
    const team = teamSnap?.exists ? teamSnap.data() ?? null : null;

    const pre = qualifySideMoveTarget(tournament, reg);
    if (!pre.ok) throw blockError(pre);
    const query = destinationQuery(db, projectId, tournamentId, tournament, pre.toCategoryId);
    const target = assertMovable({
      tournament,
      registration: reg,
      team,
      destination: query ? await tx.get(query) : null,
    });

    const teamPatch = qualifySideTeamPatch({
      team,
      tournamentId,
      fromKeys: resolveCategoryMatchKeys(tournament, String(reg.categoryId ?? "")),
      toCategoryId: target.toCategoryId,
    });

    tx.update(regRef, {
      categoryId: target.toCategoryId,
      qualifySideMovedAt: FieldValue.serverTimestamp(),
      qualifySideMovedBy: uid,
      updatedAt: FieldValue.serverTimestamp(),
    });
    if (teamRef && teamPatch) tx.update(teamRef, teamPatch);

    const main = findCategory(tournament, target.toSide === "main" ? target.toCategoryId : target.fromCategoryId);
    return {
      target,
      mainName: String(main?.name ?? main?.categoryName ?? "").trim(),
      athleteUids: registrationAthleteUids(reg, team),
    };
  });

  const notice = qualifySideMoveNotification({toSide: result.target.toSide, categoryName: result.mainName});
  await Promise.all(result.athleteUids.map((athleteUid) =>
    deliverNotificationToUser({
      userId: athleteUid,
      title: notice.title,
      body: notice.body,
      type: "tournament_registration_side_moved",
      data: {tournamentId, url: `/torneios/${tournamentId}`},
    }).catch(() => undefined),
  ));

  logger.info("Organizer moved registration across qualify sides", {
    registrationId, tournamentId, uid, ...result.target,
  });
  return {ok: true, toCategoryId: result.target.toCategoryId, toSide: result.target.toSide};
});
