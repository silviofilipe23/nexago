import {onCall, HttpsError} from "firebase-functions/v2/https";
import {getFirestore, type QuerySnapshot} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {assertCanManageTournament} from "./tournament-acl";
import {artifactsInscriptionsPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {asaasArenaSecrets} from "./asaas-client";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";
import {
  findCategory,
  resolveCategoryCapacity,
  resolveCategoryMatchKeys,
} from "./tournament-registration-guards";
import {
  qualifySideAthleteClashBlock,
  qualifySideCapacityBlock,
  qualifySideMoveTarget,
  qualifySideTeamPatch,
  type QualifySideMoveTarget,
} from "./qualify-side-move";
import {
  cancelOpenPixForSideMove,
  categoryKeysOf,
  entrantUidsOf,
  inscriptionsInCategoriesQuery,
  notifySideMoved,
  sideBlockError,
  sideMovedFields,
} from "./qualify-side-move-io";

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
  if (!target.ok) throw sideBlockError(target);

  const docs = (destination?.docs ?? []).map((d) => d.data() ?? {});
  const capacityBlock = qualifySideCapacityBlock({
    toSide: target.toSide,
    capacity: resolveCategoryCapacity(findCategory(tournament, target.toCategoryId)),
    occupied: docs.filter((d) => d.waitlist !== true).length,
  });
  if (capacityBlock) throw sideBlockError(capacityBlock);

  const clash = qualifySideAthleteClashBlock({
    entrantUids: entrantUidsOf(registration, team),
    destinationInscriptions: docs,
  });
  if (clash) throw sideBlockError(clash);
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

  const destinationOf = (tournament: Record<string, unknown>, reg: Record<string, unknown>) => {
    const pre = qualifySideMoveTarget(tournament, reg);
    if (!pre.ok) throw sideBlockError(pre);
    return inscriptionsInCategoriesQuery(db, projectId, tournamentId, categoryKeysOf(tournament, pre.toCategoryId));
  };

  // Checagem completa ANTES de mexer em cobrança: troca que vai ser recusada (lotado, atleta do
  // outro lado) não pode matar o QR do atleta. A transação abaixo checa de novo.
  {
    const tournament = (await tournamentRef.get()).data() ?? {};
    const query = destinationOf(tournament, registration);
    const teamSnap = teamRef ? await teamRef.get() : null;
    assertMovable({
      tournament,
      registration,
      team: teamSnap?.exists ? teamSnap.data() ?? null : null,
      destination: query ? await query.get() : null,
    });
  }

  await cancelOpenPixForSideMove(db, regRef);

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

    const query = destinationOf(tournament, reg);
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

    tx.update(regRef, sideMovedFields(target.toCategoryId, uid));
    if (teamRef && teamPatch) tx.update(teamRef, teamPatch);

    const main = findCategory(tournament, target.toSide === "main" ? target.toCategoryId : target.fromCategoryId);
    return {
      target,
      mainName: String(main?.name ?? main?.categoryName ?? "").trim(),
      athleteUids: registrationAthleteUids(reg, team),
    };
  });

  await notifySideMoved({
    athleteUids: result.athleteUids,
    toSide: result.target.toSide,
    mainName: result.mainName,
    tournamentId,
  });

  logger.info("Organizer moved registration across qualify sides", {
    registrationId, tournamentId, uid, ...result.target,
  });
  return {ok: true, toCategoryId: result.target.toCategoryId, toSide: result.target.toSide};
});
