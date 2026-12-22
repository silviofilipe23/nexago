import {onCall, HttpsError} from "firebase-functions/v2/https";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";
import {
  getFirestore,
  FieldValue,
  Timestamp,
  type Firestore,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {deliverNotificationToUser} from "./notification-delivery";
import {
  dayKeyFromEventDate,
  eventDateFromDayKeyAndTime,
} from "./event-timezone";
import {
  MatchStatus,
  isDuelMatch,
  isFixedTeamDuelMatch,
  isKingOfBeachMatch,
  isKingOfCourtMatch,
  isMatchCanceled,
  isMatchCompleted,
  isMatchInProgress,
  isVacantKobMatch,
  isWinnerInMatch,
} from "./match-status";
import {LIVE_MATCH_FIELDS} from "./match-live-fields";
import {syncTournamentLiveMatchesNow} from "./tournament-live-matches";
import {kobChampionTeamId} from "./king-of-beach-builder";
import {isSameKobCategory, kobWaitsForLaterDay} from "./king-of-beach-schedule";
import {shouldAdvanceKocPhase, tryAdvanceKocPhase} from "./koc-phase-advance";
import {tryAwardLeagueStagePointsForMatch} from "./league-ranking";
import {applyBracketAdvances, canFillBracketSlot} from "./category-bracket-advance";
import {
  tryFillKnockoutFromGroupStandings,
  type GroupPreview,
} from "./group-standings";
import {assertCanManageTournament, assertCanScoreTournament} from "./tournament-acl";
import {DEFAULT_BEST_OF, parseAndValidateSets} from "./match-scoring";
import {
  legacyScoringProfile,
  matchWinnerSide,
  scoringProfileFromRaw,
  setsWonBy,
} from "./sports/scoring";
import {
  allCategoryFinalsComplete,
  completionCategoryIds,
  isFinalMatchType,
  isTerminalListingStatus,
  type CompletionMatch,
} from "./tournament-completion";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";
import {
  allocateCourtSlots,
  courtOccupancyWindow,
  matchDurationMin,
  matchRosterTeamIds,
  matchTeamIds,
  loadTournamentMatches,
  seedKobSchedule,
} from "./match-schedule-allocation";
import {handleDynamicRescheduleOnMatchUpdate} from "./match-dynamic-reschedule";
import {loadTeamMemberUids} from "./tournament-team-roster";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {closeCategoryVoting} from "./tournament-voting-lifecycle";

export {compareByMatchNumber} from "./match-schedule-allocation";



function parseIsoDate(value: unknown): Date {
  if (typeof value !== "string" || !value.trim()) {
    throw new HttpsError("invalid-argument", "Data inválida");
  }
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) {
    throw new HttpsError("invalid-argument", "Data inválida");
  }
  return d;
}

/** `HH:mm` válido ou [fallback] (ex. matchOps.dayStart). */
function parseDayStartTime(value: unknown, fallback: string): string {
  const fb = typeof fallback === "string" && fallback.trim() ? fallback.trim() : "07:00";
  const raw = typeof value === "string" && value.trim() ? value.trim() : fb;
  const match = /^(\d{1,2}):(\d{2})$/.exec(raw);
  if (!match) return fb;
  const h = Number(match[1]);
  const m = Number(match[2]);
  if (h < 0 || h > 23 || m < 0 || m > 59) return fb;
  return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
}

export interface RestConflict {
  type: string;
  message: string;
  matchId?: string;
}

/** Janela assumida quando a partida não tem `scheduleEndTime` gravado. */
const FALLBACK_SLOT_MIN = 50;

export function detectRestConflict(
  target: FirebaseFirestore.DocumentData,
  scheduleStart: Date,
  scheduleEnd: Date,
  allMatches: FirebaseFirestore.QueryDocumentSnapshot[],
  minRestMin: number,
  excludeMatchId: string,
): RestConflict[] {
  const conflicts: RestConflict[] = [];
  // Elenco, não os dois lados: a rodada KOTC os grava vazios, e sem isto ela
  // nunca acusaria descanso insuficiente — nem para ela, nem para o duelo que
  // caísse em cima dela.
  const teamIds = new Set(matchTeamIds(target));

  for (const doc of allMatches) {
    if (doc.id === excludeMatchId) continue;
    const other = doc.data();
    if (!other.scheduleTime) continue;

    const otherStart = (other.scheduleTime as Timestamp).toDate();
    const otherEnd = other.scheduleEndTime ?
      (other.scheduleEndTime as Timestamp).toDate() :
      new Date(
        otherStart.getTime() +
          matchDurationMin(other, FALLBACK_SLOT_MIN) * 60 * 1000,
      );

    const sharesTeam = matchTeamIds(other).some((id) => teamIds.has(id));
    if (!sharesTeam) continue;

    // Rodízio contínuo: entre jogos da mesma categoria de Rei só a sobreposição conta.
    if (isSameKobCategory(target, other)) {
      const window = courtOccupancyWindow(other, FALLBACK_SLOT_MIN);
      if (window && scheduleStart < window.end && scheduleEnd > window.start) {
        conflicts.push({
          type: "overlap",
          message: "Atleta em outra partida da categoria neste horário.",
          matchId: doc.id,
        });
      }
      continue;
    }

    const gapBefore =
      (scheduleStart.getTime() - otherEnd.getTime()) / 60000;
    const gapAfter =
      (otherStart.getTime() - scheduleEnd.getTime()) / 60000;

    if (gapBefore >= 0 && gapBefore < minRestMin) {
      conflicts.push({
        type: "rest",
        message: `Descanso insuficiente (${Math.round(gapBefore)}min).`,
        matchId: doc.id,
      });
    }
    if (gapAfter >= 0 && gapAfter < minRestMin) {
      conflicts.push({
        type: "rest",
        message: `Descanso insuficiente (${Math.round(gapAfter)}min).`,
        matchId: doc.id,
      });
    }
  }
  return conflicts;
}

export function detectCourtOverlap(
  courtId: string,
  scheduleStart: Date,
  scheduleEnd: Date,
  allMatches: ReadonlyArray<Pick<FirebaseFirestore.QueryDocumentSnapshot, "id" | "data">>,
  excludeMatchId: string,
): RestConflict | null {
  for (const doc of allMatches) {
    if (doc.id === excludeMatchId) continue;
    const m = doc.data();
    if (m.courtId !== courtId) continue;
    const window = courtOccupancyWindow(m, FALLBACK_SLOT_MIN);
    if (!window) continue;

    if (scheduleStart < window.end && scheduleEnd > window.start) {
      return {
        type: "overlap",
        message: "Quadra ocupada neste horário.",
        matchId: doc.id,
      };
    }
  }
  return null;
}

/**
 * Recusa operação de DUELO numa rodada King of the Court.
 *
 * Só vale para as callables que escrevem semântica de dois lados (placar, W.O.,
 * avanço de chave, ranking). As de agenda — `scheduleMatch`, `callMatchToCourt`,
 * `releaseMatchAfterCheckIn`, `revertMatchToScheduled` — ficam de fora de
 * propósito: a rodada KOTC ocupa quadra e horário como qualquer outra e PRECISA
 * delas.
 */
function assertDuelMatch(data: Record<string, unknown>): void {
  if (isDuelMatch(data.matchType)) return;
  throw new HttpsError(
    "failed-precondition",
    "Rodada King of the Court não tem placar de duelo — use a mesa do KOTC.",
    {reason: "not_a_duel_match"},
  );
}

/** Vaga do Rei/Rainha da Praia não vai à quadra nem recebe resultado. */
function assertKobMatchHasRoster(data: Record<string, unknown>): void {
  if (!isVacantKobMatch(data)) return;
  throw new HttpsError(
    "failed-precondition",
    "Esta partida ainda não tem atletas definidos.",
    {reason: "kob_match_vacant"},
  );
}

async function getMatchOrThrow(
  db: Firestore,
  projectId: string,
  matchId: string,
): Promise<{
  ref: FirebaseFirestore.DocumentReference;
  data: FirebaseFirestore.DocumentData;
}> {
  const ref = db.doc(`${artifactsMatchesPath(projectId)}/${matchId}`);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Partida não encontrada");
  }
  return {ref, data: snap.data()!};
}

export async function loadCategoryGroupsPreview(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
): Promise<GroupPreview[]> {
  const snap = await db.doc(`tournaments/${tournamentId}`).get();
  const categoryOps = snap.data()?.categoryOps as
    | Record<string, Record<string, unknown>>
    | undefined;
  const raw = categoryOps?.[categoryId]?.groupsPreview;
  if (!Array.isArray(raw)) return [];

  return raw
    .map((entry) => {
      if (!entry || typeof entry !== "object") return null;
      const group = entry as Record<string, unknown>;
      const id = String(group.id ?? "").trim();
      const teamIds = Array.isArray(group.teamIds)
        ? group.teamIds.map((teamId) => String(teamId).trim()).filter(Boolean)
        : [];
      if (!id || teamIds.length === 0) return null;
      return {id, teamIds};
    })
    .filter((group): group is GroupPreview => group !== null);
}

/**
 * O avanço legado (`round + 1`, `ceil(matchNumber / 2)`) não vale para o
 * qualify: a última rodada dele não tem próxima partida na mesma categoria.
 */
export function usesLegacyBracketAdvance(match: Record<string, unknown>): boolean {
  return match.qualify !== true;
}

export async function advanceBracketWinnerInternal(
  db: Firestore,
  projectId: string,
  data: FirebaseFirestore.DocumentData,
): Promise<{advanced: boolean; nextMatchId?: string; nextMatchIds?: string[]}> {
  // Rei/Rainha da Praia não tem fiação de chave: a fase seguinte sai da
  // classificação. O cálculo legado abaixo acertaria outro jogo do rodízio.
  if (isKingOfBeachMatch(data.matchType)) return {advanced: false};

  const winnerId = data.winnerId as string | undefined;
  if (!winnerId) {
    return {advanced: false};
  }

  const matchTypeNorm = String(data.matchType ?? "")
    .trim()
    .toLowerCase();
  if (data.isGroupMatch === true || matchTypeNorm === "group" || matchTypeNorm === "groups") {
    const tournamentId = data.tournamentId as string;
    const categoryId = data.categoryId as string;
    const groups = await loadCategoryGroupsPreview(db, tournamentId, categoryId);
    if (groups.length === 0) {
      return {advanced: false};
    }

    const fillResult = await tryFillKnockoutFromGroupStandings(
      db,
      artifactsMatchesPath(projectId),
      tournamentId,
      categoryId,
      groups,
    );
    return {advanced: fillResult.filled};
  }

  if (data.winnerAdvance || data.loserAdvance) {
    const metadataResult = await applyBracketAdvances(
      db,
      artifactsMatchesPath(projectId),
      data,
    );
    if (metadataResult.advanced) {
      return {
        advanced: true,
        nextMatchId: metadataResult.nextMatchIds[0],
        nextMatchIds: metadataResult.nextMatchIds,
      };
    }
  }

  if (!usesLegacyBracketAdvance(data)) {
    return {advanced: false};
  }

  const tournamentId = data.tournamentId as string;
  const categoryId = data.categoryId as string;
  const round = (data.round as number) ?? 0;
  const matchNumber = (data.matchNumber as number) ?? 0;

  const nextRound = round + 1;
  const nextMatchNumber = Math.ceil(matchNumber / 2);

  const nextSnap = await db
    .collection(artifactsMatchesPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .where("round", "==", nextRound)
    .where("matchNumber", "==", nextMatchNumber)
    .limit(1)
    .get();

  if (nextSnap.empty) {
    return {advanced: false};
  }

  const nextDoc = nextSnap.docs[0];
  const slot = matchNumber % 2 === 1 ? "teamAId" : "teamBId";
  // Não sobrescreve uma próxima partida já iniciada e é no-op se o slot já
  // estiver correto (reexecução/correção segura — item #2 da auditoria).
  if (!canFillBracketSlot(nextDoc.data(), slot, winnerId)) {
    return {advanced: false, nextMatchId: nextDoc.id};
  }
  const descSlot = matchNumber % 2 === 1 ? "teamADescription" : "teamBDescription";
  const winnerDesc =
    data.teamAId === winnerId ?
      data.teamADescription :
      data.teamBDescription;

  const patch: Record<string, unknown> = {
    [slot]: winnerId,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (winnerDesc) patch[descSlot] = winnerDesc;

  await nextDoc.ref.update(patch);

  return {advanced: true, nextMatchId: nextDoc.id};
}

/**
 * Ao concluir a grande final de uma categoria: registra o campeão na categoria
 * e, se TODAS as categorias já decidiram suas finais, marca o torneio como
 * concluído. Idempotente: não sobrescreve status terminal já gravado.
 */
async function tryCompleteTournamentAfterFinal(
  db: Firestore,
  projectId: string,
  after: FirebaseFirestore.DocumentData,
): Promise<void> {
  if (!isFinalMatchType(String(after.matchType ?? ""))) return;
  const tournamentId = String(after.tournamentId ?? "").trim();
  const categoryId = String(after.categoryId ?? "").trim();
  const isKobFinal = isKingOfBeachMatch(after.matchType);
  const championTeamId = isKobFinal ?
    kobChampionTeamId(after) :
    String(after.winnerId ?? "").trim();
  if (isKobFinal && !championTeamId) {
    logger.error("tryCompleteTournamentAfterFinal: final do Rei/Rainha da Praia sem finalista vencedor", {
      tournamentId, categoryId, winnerId: after.winnerId ?? null,
    });
  }
  if (!tournamentId || !categoryId || !championTeamId) return;

  const tournamentRef = db.doc(`tournaments/${tournamentId}`);

  // Registra o campeão e marca a chave da categoria como concluída.
  await tournamentRef.set(
    {
      categoryOps: {
        [categoryId]: {
          bracketStatus: "completed",
          championTeamId,
          completedAt: FieldValue.serverTimestamp(),
        },
      },
      updatedAt: FieldValue.serverTimestamp(),
    },
    {merge: true},
  );

  // Votação do destaque fecha com a final; falha nela nunca derruba a conclusão.
  try {
    await closeCategoryVoting(db, projectId, tournamentId, categoryId, "final");
  } catch (e) {
    logger.error("tryCompleteTournamentAfterFinal: falha ao fechar a votação do destaque", {tournamentId, categoryId, e});
  }

  const tournamentSnap = await tournamentRef.get();
  const tournamentData = tournamentSnap.data() ?? {};
  if (isTerminalListingStatus(tournamentData.listingStatus ?? tournamentData.status)) {
    return;
  }

  const categoryIds = completionCategoryIds(tournamentData);

  const matchDocs = await loadTournamentMatches(db, projectId, tournamentId);
  const matches: CompletionMatch[] = matchDocs.map((d) => {
    const m = d.data();
    return {
      categoryId: String(m.categoryId ?? ""),
      matchType: String(m.matchType ?? ""),
      status: m.status,
      kobTeamIds: m.kobTeamIds,
    };
  });

  if (!allCategoryFinalsComplete(categoryIds, matches)) return;

  await tournamentRef.set(
    {
      listingStatus: "completed",
      status: "completed",
      completedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    {merge: true},
  );
}

/**
 * Campos de quadra que TODO agendamento (manual ou automático) precisa gravar
 * no doc da partida. `courtName` é o rótulo que as telas exibem — app
 * (`TournamentMatch.courtName`), portal do atleta e portal do organizador leem
 * o nome, não o `courtId` —, então gravar só o id deixa a quadra em branco na
 * lista de jogos, no placar e nos grupos. Quando a quadra não está no doc do
 * torneio (ou está sem nome), o próprio id vira o rótulo.
 */
export function scheduleCourtFields(
  courts: ReadonlyArray<{id?: unknown; name?: unknown}> | undefined,
  courtId: string,
): {courtId: string; courtName: string} {
  const court = courts?.find((c) => c?.id === courtId);
  const name = typeof court?.name === "string" ? court.name.trim() : "";
  return {courtId, courtName: name || courtId};
}

/**
 * O mesário pode DEFINIR a quadra de uma partida que ainda não tem quadra nem
 * horário — é o que a tela de check-in do app faz antes de "Liberar". Mexer em
 * agenda já montada (trocar quadra ou horário) continua sendo só do gestor.
 *
 * Sem isso o mesário levava `permission-denied` ao tocar na quadra, o app
 * desfazia a escolha e o "Liberar" ficava desativado (Goiânia Open, 31/10/2026).
 */
export function scorerMayAssignCourt(match: {
  courtId?: unknown;
  scheduleTime?: unknown;
  status?: unknown;
}): boolean {
  const courtId = typeof match.courtId === "string" ? match.courtId.trim() : "";
  if (courtId) return false;
  if (match.scheduleTime != null) return false;
  return !isMatchCompleted(match.status) && !isMatchCanceled(match.status);
}

async function assertCanScheduleMatch(
  db: Firestore,
  uid: string,
  tournamentId: string,
  match: FirebaseFirestore.DocumentData,
): Promise<void> {
  try {
    await assertCanManageTournament(db, uid, tournamentId);
  } catch (err) {
    const denied = err instanceof HttpsError && err.code === "permission-denied";
    if (!denied || !scorerMayAssignCourt(match)) throw err;
    await assertCanScoreTournament(db, uid, tournamentId);
  }
}

export const scheduleMatch = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  const courtId = (request.data?.courtId as string)?.trim();
  const scheduleTime = parseIsoDate(request.data?.scheduleTime);
  const requestedEndTime = parseIsoDate(request.data?.scheduleEndTime);
  const dayKey =
    (request.data?.dayKey as string)?.trim() || dayKeyFromEventDate(scheduleTime);

  if (!matchId || !courtId) {
    throw new HttpsError("invalid-argument", "matchId e courtId obrigatórios");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  const tournamentId = data.tournamentId as string;
  await assertCanScheduleMatch(db, uid, tournamentId, data);

  const tournamentSnap = await db.doc(`tournaments/${tournamentId}`).get();
  const matchOps = tournamentSnap.data()?.matchOps as Record<string, unknown> | undefined;
  const minRest = (matchOps?.minRestBetweenMatchesMin as number) ?? 45;

  // A rodada KOTC tem duração PRÓPRIA (`kocConfig.durationSec`, que varia por
  // fase). Os três clientes — portal, app e grade de arrastar — mandam o padrão
  // do torneio, então a janela vinha errada por todos os caminhos. Impor aqui
  // blinda os três de uma vez, e o duelo segue com o que o cliente pediu.
  const requestedMin = Math.max(
    1,
    Math.round((requestedEndTime.getTime() - scheduleTime.getTime()) / 60000),
  );
  const scheduleEndTime = isKingOfCourtMatch(data.matchType) ?
    new Date(
      scheduleTime.getTime() + matchDurationMin(data, requestedMin) * 60 * 1000,
    ) :
    requestedEndTime;

  const allMatches = await loadTournamentMatches(db, projectId, tournamentId);
  const overlap = detectCourtOverlap(
    courtId,
    scheduleTime,
    scheduleEndTime,
    allMatches,
    matchId,
  );
  if (overlap) {
    throw new HttpsError("failed-precondition", overlap.message);
  }

  const restWarnings = detectRestConflict(
    data,
    scheduleTime,
    scheduleEndTime,
    allMatches,
    minRest,
    matchId,
  );

  const courts = tournamentSnap.data()?.courts as Array<{id: string; name: string}> | undefined;

  await ref.update({
    ...scheduleCourtFields(courts, courtId),
    scheduleTime: Timestamp.fromDate(scheduleTime),
    scheduleEndTime: Timestamp.fromDate(scheduleEndTime),
    dayKey,
    queueStatus: data.queueStatus || "waiting",
    updatedAt: FieldValue.serverTimestamp(),
  });

  return {
    ok: true,
    warnings: restWarnings,
  };
});

export const rescheduleMatch = scheduleMatch;

/**
 * O que gravar quando o organizador define SÓ a quadra de uma partida, sem
 * horário — pra as atletas já saberem onde jogam enquanto a grade de horários
 * não fecha. `courtId` vazio tira a quadra.
 *
 * Partida que já tem horário fica de fora: trocar a quadra dela é reagendar, e
 * isso passa pelo `scheduleMatch`, que confere a ocupação da quadra no horário.
 */
export function courtOnlyAssignment(
  match: {
    scheduleTime?: unknown;
    status?: unknown;
    queueStatus?: unknown;
    courtId?: unknown;
  },
  courts: ReadonlyArray<{id?: unknown; name?: unknown}> | undefined,
  requestedCourtId: unknown,
): {error: string} | {courtId: string; courtName: string} | {clear: true} {
  if (isMatchCompleted(match.status) || isMatchCanceled(match.status)) {
    return {error: "Partida encerrada ou cancelada não muda de quadra"};
  }
  // Em andamento só dá pra DIZER onde ela está — a partida aberta pela mesa
  // sem check-in nasce sem quadra e some da grade e do telão. Trocar ou tirar a
  // quadra de quem já está jogando, não.
  const currentCourtId =
    typeof match.courtId === "string" ? match.courtId.trim() : "";
  const live = isMatchInProgress(match.status) || match.queueStatus === "on_court";
  if (live && currentCourtId) {
    return {error: "Partida em andamento não muda de quadra por aqui"};
  }
  if (match.scheduleTime != null) {
    return {error: "Partida já tem horário: troque a quadra reagendando na grade"};
  }
  const courtId = typeof requestedCourtId === "string" ? requestedCourtId.trim() : "";
  if (!courtId) return {clear: true};
  if (!courts?.some((c) => c?.id === courtId)) {
    return {error: "Quadra não encontrada no torneio"};
  }
  return scheduleCourtFields(courts, courtId);
}

/**
 * Define (ou tira) a quadra de uma partida sem mexer em horário. Não entra na
 * fila da quadra (`queueStatus` fica como está): sem horário não há ordem.
 */
export const assignMatchCourt = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  const tournamentId = data.tournamentId as string;
  await assertCanManageTournament(db, uid, tournamentId);

  const tournamentSnap = await db.doc(`tournaments/${tournamentId}`).get();
  const courts = tournamentSnap.data()?.courts as Array<{id: string; name: string}> | undefined;
  const result = courtOnlyAssignment(data, courts, request.data?.courtId);
  if ("error" in result) throw new HttpsError("failed-precondition", result.error);

  await ref.update(
    "clear" in result ?
      {
        courtId: FieldValue.delete(),
        courtName: FieldValue.delete(),
        updatedAt: FieldValue.serverTimestamp(),
      } :
      {...result, updatedAt: FieldValue.serverTimestamp()},
  );

  return {ok: true};
});

export const unscheduleMatch = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  const tournamentId = data.tournamentId as string;
  await assertCanManageTournament(db, uid, tournamentId);

  if (isMatchCompleted(data.status)) {
    throw new HttpsError(
      "failed-precondition",
      "Partida concluída não pode ter o agendamento cancelado",
    );
  }
  if (isMatchInProgress(data.status) || data.queueStatus === "on_court") {
    throw new HttpsError(
      "failed-precondition",
      "Partida em andamento não pode ter o agendamento cancelado",
    );
  }

  await ref.update({
    courtId: FieldValue.delete(),
    courtName: FieldValue.delete(),
    scheduleTime: FieldValue.delete(),
    scheduleEndTime: FieldValue.delete(),
    dayKey: FieldValue.delete(),
    queueStatus: FieldValue.delete(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  return {ok: true};
});

/**
 * Campos de quadra a gravar e rótulo do push de `callMatchToCourt`.
 *
 * O organizador pode chamar a partida para uma quadra DIFERENTE da agendada.
 * Nesse caso o `courtName` já gravado na partida está obsoleto: não pode
 * continuar no doc (todas as telas exibem o nome, não o id) nem virar o
 * "Dirija-se à X" da notificação. Sem `courtId` no request, a quadra agendada
 * é mantida (`patch: null`) e o nome só é resolvido pelo id quando o doc não
 * tem `courtName` — por isso, nesse caso, `courts` pode vir `undefined` sem
 * mudar o resultado: a lista não chega a ser consultada.
 */
export function callToCourtFields(
  courts: ReadonlyArray<{id?: unknown; name?: unknown}> | undefined,
  requestedCourtId: unknown,
  match: {courtId?: unknown; courtName?: unknown},
): {patch: {courtId: string; courtName: string} | null; label: string} {
  const requested =
    typeof requestedCourtId === "string" ? requestedCourtId.trim() : "";
  if (requested) {
    const patch = scheduleCourtFields(courts, requested);
    return {patch, label: patch.courtName};
  }

  const scheduledName =
    typeof match.courtName === "string" ? match.courtName.trim() : "";
  if (scheduledName) return {patch: null, label: scheduledName};

  const scheduledId =
    typeof match.courtId === "string" ? match.courtId.trim() : "";
  if (scheduledId) {
    return {
      patch: null,
      label: scheduleCourtFields(courts, scheduledId).courtName,
    };
  }

  return {patch: null, label: "quadra"};
}

/**
 * Push "sua partida está prestes a começar" para os atletas das duas equipes.
 * Best-effort: falha de entrega não derruba a chamada para a quadra.
 */
export async function notifyMatchCalledToCourt(
  db: Firestore,
  projectId: string,
  params: {
    matchId: string;
    tournamentId: string;
    teamIds: ReadonlyArray<unknown>;
    courtId: string;
    courtLabel: string;
  },
): Promise<void> {
  const {matchId, tournamentId, courtId, courtLabel} = params;
  try {
    const teamIds = params.teamIds.filter(Boolean) as string[];
    for (const teamId of teamIds) {
      // Elenco COMPLETO (trio/quarteto/quinteto incluídos), não só player1/2 —
      // mesma fonte usada por `notifyScheduleShifts`.
      const players = await loadTeamMemberUids(db, projectId, teamId);
      for (const playerId of players) {
        await deliverNotificationToUser({
          userId: playerId,
          title: "Sua partida está prestes a começar",
          body: `Sua partida foi chamada. Dirija-se à ${courtLabel}.`,
          type: "match_call",
          data: {type: "match_call", matchId, tournamentId, courtId},
        });
      }
    }
  } catch (e) {
    logger.warn("callMatchToCourt notify failed", e);
  }
}

export const callMatchToCourt = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  const courtId = (request.data?.courtId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  const tournamentId = data.tournamentId as string;
  await assertCanScoreTournament(db, uid, tournamentId);
  assertKobMatchHasRoster(data);

  const checkIn = data.checkIn as Record<string, Record<string, string>> | undefined;
  const a = checkIn?.teamA?.status;
  const b = checkIn?.teamB?.status;
  if (a !== "present" || b !== "present") {
    throw new HttpsError(
      "failed-precondition",
      "Faça check-in das duas equipes antes de chamar para a quadra",
    );
  }

  const update: Record<string, unknown> = {
    queueStatus: "on_court",
    status: MatchStatus.inProgress,
    matchStartedAt: data.matchStartedAt || FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };

  const scheduledCourtId =
    typeof data.courtId === "string" ? data.courtId.trim() : "";
  const scheduledCourtName =
    typeof data.courtName === "string" ? data.courtName.trim() : "";
  const effectiveCourtId = courtId || scheduledCourtId;

  // As quadras do torneio só são lidas quando o nome precisa ser resolvido pelo
  // id: com `courtName` no doc e sem troca de quadra, `callToCourtFields` nem
  // consulta a lista.
  const needsCourtName =
    Boolean(courtId) || Boolean(scheduledCourtId && !scheduledCourtName);
  const courts = needsCourtName ?
    ((await db.doc(`tournaments/${tournamentId}`).get()).data()?.courts as
      | Array<{id: string; name: string}>
      | undefined) :
    undefined;
  const {patch: courtPatch, label: courtLabel} = callToCourtFields(
    courts,
    courtId,
    data,
  );
  if (courtPatch) Object.assign(update, courtPatch);

  await ref.update(update);

  await syncTournamentLiveMatchesNow(db, projectId, tournamentId);

  await notifyMatchCalledToCourt(db, projectId, {
    matchId,
    tournamentId,
    // O elenco cobre a rodada KOTC (dois lados vazios) e o Rei/Rainha da Praia
    // (lados sem doc de equipe): sem ele ninguém seria avisado.
    teamIds: matchRosterTeamIds(data),
    courtId: effectiveCourtId,
    courtLabel,
  });

  return {ok: true};
});

export const releaseMatchAfterCheckIn = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanScoreTournament(db, uid, data.tournamentId as string);
  assertKobMatchHasRoster(data);

  const checkIn = data.checkIn as Record<string, Record<string, string>> | undefined;
  const a = checkIn?.teamA?.status;
  const b = checkIn?.teamB?.status;
  if (a !== "present" || b !== "present") {
    throw new HttpsError(
      "failed-precondition",
      "Ambas equipes precisam estar presentes",
    );
  }

  await ref.update({
    queueStatus: "on_court",
    status: MatchStatus.inProgress,
    matchStartedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  await syncTournamentLiveMatchesNow(
    db,
    projectId,
    data.tournamentId as string,
  );

  return {ok: true};
});

/**
 * Campos do W.O. Pura e exportada para o teste travar o conjunto.
 *
 * Além do resultado ("W.O." pro vencedor) e do check-in do ausente, APAGA o
 * resíduo do ao vivo quando o W.O. cai numa partida já iniciada: as telas e a
 * classificação do grupo (`group-standings.ts`) preferem `sets` a `resultA/B`,
 * então um set parcial deixado no doc contaria saldo para quem levou W.O. A
 * timeline (`pointEvents`) segue com o histórico do que foi jogado.
 */
export function walkoverFields(params: {
  match: Record<string, unknown>;
  winnerTeamId: string;
  uid: string;
}): Record<string, unknown> {
  const {match, winnerTeamId, uid} = params;
  const loserId = match.teamAId === winnerTeamId ? match.teamBId : match.teamAId;
  return {
    winnerId: winnerTeamId,
    status: MatchStatus.completed,
    resultA: match.teamAId === winnerTeamId ? "W.O." : "0",
    resultB: match.teamBId === winnerTeamId ? "W.O." : "0",
    matchEndedAt: FieldValue.serverTimestamp(),
    queueStatus: "completed",
    checkIn: {
      teamA: {
        status: match.teamAId === loserId ? "wo" : "present",
        at: FieldValue.serverTimestamp(),
        byUid: uid,
      },
      teamB: {
        status: match.teamBId === loserId ? "wo" : "present",
        at: FieldValue.serverTimestamp(),
        byUid: uid,
      },
    },
    sets: FieldValue.delete(),
    liveScore: FieldValue.delete(),
    currentGame: FieldValue.delete(),
    currentSetIndex: FieldValue.delete(),
    servingTeamId: FieldValue.delete(),
    servingPlayerSlot: FieldValue.delete(),
    servingPlayerSlots: FieldValue.delete(),
    medicalTimeout: FieldValue.delete(),
    updatedAt: FieldValue.serverTimestamp(),
  };
}

export const declareMatchWalkover = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  const winnerTeamId = (request.data?.winnerTeamId as string)?.trim();
  if (!matchId || !winnerTeamId) {
    throw new HttpsError("invalid-argument", "matchId e winnerTeamId obrigatórios");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanManageTournament(db, uid, data.tournamentId as string);
  assertDuelMatch(data);

  // O vencedor tem que ser um dos dois lados: `winnerId` corrompido premia
  // colocação a um time que não jogou e quebra ranking e rating.
  if (!isWinnerInMatch(winnerTeamId, data.teamAId, data.teamBId)) {
    throw new HttpsError(
      "invalid-argument",
      "winnerTeamId não corresponde a nenhuma das equipes da partida",
    );
  }

  await ref.update(walkoverFields({match: data, winnerTeamId, uid}));

  const tournamentId = data.tournamentId as string;
  await syncTournamentLiveMatchesNow(db, projectId, tournamentId);
  await advanceBracketWinnerInternal(db, projectId, {
    ...data,
    winnerId: winnerTeamId,
    status: MatchStatus.completed,
  });
  await tryAwardLeagueStagePointsForMatch(db, projectId, {
    ...data,
    id: matchId,
    winnerId: winnerTeamId,
    status: MatchStatus.completed,
  });

  return {ok: true, winnerTeamId};
});

/**
 * Campos do resultado (sem timestamps): perfil de placar efetivo da partida (o
 * carimbado; sem carimbo, a regra histórica), com o `bestOf` do lançamento
 * rápido sobrescrevendo quando vier 1 ou 3. Vencedor decidido pelo perfil;
 * `tb` só é gravado em set de games. Lança `Error` com mensagem amigável.
 */
export function matchResultFields(params: {
  match: Record<string, unknown>;
  rawSets: unknown;
  requestBestOf: unknown;
}): {update: Record<string, unknown>; completed: boolean; winnerId: string | null} {
  // Nº de sets com a precedência de sempre: lançamento → doc da partida (a mesa
  // grava `bestOf` no doc ao trocar o formato) → carimbo → MD3. Só 1 ou 3, como
  // o placar das mesas entende. O resto do perfil vem do carimbo, se houver.
  const oneOrThree = (raw: unknown): number | null => {
    const n = Number(raw);
    return n === 1 || n === 3 ? n : null;
  };
  const stamped = scoringProfileFromRaw(params.match.scoringProfile);
  const bestOf = oneOrThree(params.requestBestOf) ??
    oneOrThree(params.match.bestOf) ??
    stamped?.bestOf ??
    DEFAULT_BEST_OF;
  const profile = stamped ? {...stamped, bestOf} : legacyScoringProfile(bestOf);
  const sets = parseAndValidateSets(params.rawSets, profile);
  const teamAId = (params.match.teamAId as string | undefined)?.trim() ?? "";
  const teamBId = (params.match.teamBId as string | undefined)?.trim() ?? "";
  // Mesma semântica de `matchWinnerId`: o id do lado vencedor, mesmo vazio.
  const side = matchWinnerSide(sets, profile);
  const winnerId = side === "A" ? teamAId : side === "B" ? teamBId : null;
  const wins = setsWonBy(sets, profile);
  const completed = winnerId !== null;
  return {
    update: {
      sets: sets.map((s) => (s.tb ? {a: s.a, b: s.b, tb: {a: s.tb.a, b: s.tb.b}} : {a: s.a, b: s.b})),
      bestOf: profile.bestOf,
      status: completed ? MatchStatus.completed : MatchStatus.inProgress,
      resultA: `${wins.a}`,
      resultB: `${wins.b}`,
      // Partida de games: o lançamento substitui os sets, então o game em
      // andamento da mesa (spec multiesporte, 2b2) deixa de existir.
      ...(params.match.currentGame !== undefined ? {currentGame: FieldValue.delete()} : {}),
    },
    completed,
    winnerId,
  };
}

/**
 * Grava o resultado de uma partida validando o placar de forma AUTORITATIVA no
 * servidor (item #5): rejeita sets ilegais/empatados e calcula o vencedor pelas
 * regras (target por set + vantagem), em vez de confiar no que o cliente enviar.
 * O avanço de chave e o ranking são propagados pelo trigger de conclusão.
 */
export const submitMatchResult = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanScoreTournament(db, uid, data.tournamentId as string);
  assertDuelMatch(data);
  assertKobMatchHasRoster(data);

  let result;
  try {
    result = matchResultFields({
      match: data,
      rawSets: request.data?.sets,
      requestBestOf: request.data?.bestOf,
    });
  } catch (e) {
    throw new HttpsError(
      "invalid-argument",
      e instanceof Error ? e.message : "Placar inválido.",
    );
  }
  const {completed, winnerId} = result;

  const update: Record<string, unknown> = {
    ...result.update,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (completed) {
    update.winnerId = winnerId;
    update.matchEndedAt = FieldValue.serverTimestamp();
    // Resultado final gravado: não faz sentido sobrar um placar "ao vivo"
    // desatualizado numa partida já encerrada.
    update.liveScore = FieldValue.delete();
  }

  await ref.update(update);
  await syncTournamentLiveMatchesNow(db, projectId, data.tournamentId as string);

  return {ok: true, completed, winnerId};
});

/**
 * Normaliza um contador de placar ao vivo (games/sets): inteiro entre 0 e 99,
 * ou `null` se inválido — mesma faixa tolerada por `parseAndValidateSets`.
 */
function normalizeLiveScoreCount(raw: unknown): number | null {
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 0 || n > 99) return null;
  return n;
}

/**
 * Núcleo de `updateLiveMatchScore`, testável sem o wrapper `onCall`. Reaproveita
 * o MESMO guard de autorização de `submitMatchResult` (`assertCanScoreTournament`
 * — staff manager/scorer ou dono do torneio) em vez de duplicar a lógica de
 * permissão. Grava o placar parcial (`liveScore`) do set em andamento e garante
 * `status = 'In Progress'` na primeira chamada; nunca sobrescreve uma partida
 * já `Completed`/`Canceled`.
 */
export async function updateLiveMatchScoreCore(
  db: Firestore,
  uid: string,
  input: Record<string, unknown>,
): Promise<{ok: true}> {
  const matchId = (input.matchId as string | undefined)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const setsA = normalizeLiveScoreCount(input.setsA);
  const setsB = normalizeLiveScoreCount(input.setsB);
  const currentGamesA = normalizeLiveScoreCount(input.currentGamesA);
  const currentGamesB = normalizeLiveScoreCount(input.currentGamesB);
  if (setsA === null || setsB === null || currentGamesA === null || currentGamesB === null) {
    throw new HttpsError("invalid-argument", "Placar ao vivo inválido");
  }

  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanScoreTournament(db, uid, data.tournamentId as string);

  assertDuelMatch(data);
  assertKobMatchHasRoster(data);

  if (isMatchCompleted(data.status) || isMatchCanceled(data.status)) {
    throw new HttpsError(
      "failed-precondition",
      "Partida já encerrada não pode receber placar ao vivo",
    );
  }

  const update: Record<string, unknown> = {
    liveScore: {
      setsA,
      setsB,
      currentGamesA,
      currentGamesB,
      updatedAt: FieldValue.serverTimestamp(),
    },
    updatedAt: FieldValue.serverTimestamp(),
  };

  const wasInProgress = isMatchInProgress(data.status);
  if (!wasInProgress) {
    update.status = MatchStatus.inProgress;
    if (!data.matchStartedAt) {
      update.matchStartedAt = FieldValue.serverTimestamp();
    }
  }

  await ref.update(update);

  if (!wasInProgress) {
    await syncTournamentLiveMatchesNow(db, projectId, data.tournamentId as string);
  }

  return {ok: true};
}

/**
 * Callable para o mesário/staff atualizar o placar ao vivo (games/sets do set
 * em andamento) de uma partida `In Progress`. Ver `updateLiveMatchScoreCore`.
 */
export const updateLiveMatchScore = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const db = getFirestore();
  return updateLiveMatchScoreCore(db, uid, request.data ?? {});
});

/**
 * Campos que devolvem a partida ao estado "agendada", desfazendo o início.
 *
 * Pura e exportada para o teste conseguir travar o CONJUNTO de campos limpos:
 * qualquer resíduo do ao vivo que sobre aqui reaparece na mesa quando a partida
 * for reiniciada (placar do jogo anterior, saque da outra dupla, feed replayando
 * pontos que já não existem).
 *
 * O agendamento (`courtId`/`courtName`/`scheduleTime`/`dayKey`) e o `checkIn`
 * ficam de propósito: a ação é "tirar do ao vivo", não "desagendar" — a partida
 * volta para a agenda no mesmo horário e quadra, pronta para recomeçar.
 */
export function revertToScheduledFields(): Record<string, unknown> {
  return {
    status: MatchStatus.scheduled,
    ...Object.fromEntries(LIVE_MATCH_FIELDS.map((field) => [field, FieldValue.delete()])),
    updatedAt: FieldValue.serverTimestamp(),
  };
}

/**
 * Núcleo de `revertMatchToScheduled`, testável sem o wrapper `onCall`.
 *
 * Operação inversa do START da mesa (`updateLiveMatchScoreCore` zerado /
 * `callMatchToCourt`), que não existia: uma partida iniciada por engano ficava
 * presa ao vivo, contando em `tournaments.liveMatchesNow`, e `unscheduleMatch`
 * recusa justamente partida em andamento. Usa o MESMO guard de quem inicia
 * (`assertCanScoreTournament`) — quem pode pôr no ar pode tirar.
 */
export async function revertMatchToScheduledCore(
  db: Firestore,
  uid: string,
  input: Record<string, unknown>,
): Promise<{ok: true}> {
  const matchId = (input.matchId as string | undefined)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  const tournamentId = data.tournamentId as string;
  await assertCanScoreTournament(db, uid, tournamentId);

  // Reverter uma partida encerrada desfaria também o avanço de chave e a
  // pontuação de liga que o trigger de conclusão já propagou — fora de escopo.
  if (isMatchCompleted(data.status)) {
    throw new HttpsError(
      "failed-precondition",
      "Partida já encerrada não pode ser tirada do ao vivo",
    );
  }
  if (!isMatchInProgress(data.status)) {
    throw new HttpsError(
      "failed-precondition",
      "Só uma partida ao vivo pode ser tirada do ar",
    );
  }

  await ref.update(revertToScheduledFields());

  // Sem apagar o histórico, o feed da mesa replaya os pontos da tentativa
  // anterior e o "desfazer último ponto" mira um evento fora do placar atual.
  const events = await ref.collection("pointEvents").get();
  await Promise.all(events.docs.map((doc) => doc.ref.delete()));

  await syncTournamentLiveMatchesNow(db, projectId, tournamentId);

  return {ok: true};
}

/**
 * Callable para o organizador/mesário tirar uma partida do ao vivo e devolvê-la
 * para "agendada". Ver `revertMatchToScheduledCore`.
 */
export const revertMatchToScheduled = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const db = getFirestore();
  return revertMatchToScheduledCore(db, uid, request.data ?? {});
});

export const validateMatchResult = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {ref, data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanScoreTournament(db, uid, data.tournamentId as string);
  assertKobMatchHasRoster(data);

  await ref.update({
    report: {
      ...(data.report as object || {}),
      status: "validated",
      validatedByUid: uid,
      validatedAt: FieldValue.serverTimestamp(),
    },
    updatedAt: FieldValue.serverTimestamp(),
  });

  await db
    .collection(`${artifactsMatchesPath(projectId)}/${matchId}/auditLog`)
    .add({
      type: "result_validated",
      at: FieldValue.serverTimestamp(),
      byUid: uid,
      byRole: "manager",
    });

  return {ok: true};
});

export const advanceBracketWinner = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanManageTournament(db, uid, data.tournamentId as string);

  assertDuelMatch(data);
  if (!data.winnerId) {
    throw new HttpsError("failed-precondition", "Partida sem vencedor");
  }

  const result = await advanceBracketWinnerInternal(db, projectId, data);

  return {ok: true, ...result};
});

export async function updateMatchOpsSettingsCore(
  db: Firestore,
  uid: string,
  tournamentId: string,
  dynamicRescheduleEnabled: boolean,
): Promise<{ok: true; dynamicRescheduleEnabled: boolean}> {
  await assertCanManageTournament(db, uid, tournamentId);
  await db.doc(`tournaments/${tournamentId}`).set(
    {
      matchOps: {dynamicRescheduleEnabled},
      updatedAt: FieldValue.serverTimestamp(),
    },
    {merge: true},
  );
  return {ok: true, dynamicRescheduleEnabled};
}

export const updateMatchOpsSettings = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const tournamentId = (request.data?.tournamentId as string)?.trim();
  if (!tournamentId) {
    throw new HttpsError("invalid-argument", "tournamentId obrigatório");
  }
  const dynamicRescheduleEnabled = request.data?.dynamicRescheduleEnabled === true;

  const db = getFirestore();
  return updateMatchOpsSettingsCore(db, uid, tournamentId, dynamicRescheduleEnabled);
});

export const autoScheduleTournamentDay = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const tournamentId = (request.data?.tournamentId as string)?.trim();
  const dayKey = (request.data?.dayKey as string)?.trim();
  const preview = request.data?.preview !== false;
  const avoidAthleteConflict = request.data?.avoidAthleteConflict !== false;
  const respectBracketDeps = request.data?.respectBracketDeps !== false;
  const categoryId = (request.data?.categoryId as string)?.trim() ?? "";

  if (!tournamentId || !dayKey) {
    throw new HttpsError("invalid-argument", "tournamentId e dayKey obrigatórios");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const tournament = await assertCanManageTournament(db, uid, tournamentId);

  const matchOps = tournament.matchOps as Record<string, unknown> | undefined;
  const duration = (matchOps?.defaultMatchDurationMin as number) ?? 30;
  const minRest = (matchOps?.minRestBetweenMatchesMin as number) ?? 30;
  const configDayStart = (matchOps?.dayStart as string) ?? "07:00";
  const dayStartStr = parseDayStartTime(request.data?.dayStart, configDayStart);
  const [h, m] = dayStartStr.split(":").map(Number);
  const dayStart = eventDateFromDayKeyAndTime(dayKey, h, m);

  const allCourts =
    (tournament.courts as Array<{id: string; name?: string; order: number}>) ?? [];
  if (allCourts.length === 0) {
    throw new HttpsError("failed-precondition", "Configure quadras no torneio");
  }
  // `courtIds` restringe onde o auto-agendamento pode alocar; o que já estava
  // marcado nas quadras de fora continua intocado e segue bloqueando horário.
  const courts = selectAutoScheduleCourts(allCourts, request.data?.courtIds);
  if (courts.length === 0) {
    throw new HttpsError("invalid-argument", "Nenhuma quadra válida selecionada");
  }

  const allMatches = await loadTournamentMatches(db, projectId, tournamentId);
  const allMatchData = allMatches.map((doc) => doc.data());
  const eligible = allMatches.filter((doc) => {
    const d = doc.data();
    if (d.scheduleTime || isMatchCompleted(d.status)) return false;
    return isMatchEligibleForAutoSchedule(d, {
      respectBracketDeps,
      dayKey,
      categoryId,
    });
  });
  const waitsForLaterDay = (doc: FirebaseFirestore.QueryDocumentSnapshot): boolean =>
    kobWaitsForLaterDay(doc.data(), allMatchData, dayKey);
  const unscheduled = eligible.filter((doc) => !waitsForLaterDay(doc));

  const courtBusyUntil: Record<string, Date> = {};
  for (const c of courts) {
    courtBusyUntil[c.id] = new Date(dayStart);
  }

  const teamBusyUntil: Record<string, Date> = {};
  for (const doc of allMatches) {
    const d = doc.data();
    if (!d.scheduleTime) continue;
    if (String(d.dayKey ?? "").trim() !== dayKey) continue;
    const courtId = String(d.courtId ?? "").trim();
    if (!courtId) continue;

    const schedStart = (d.scheduleTime as Timestamp).toDate();
    const schedEnd = d.scheduleEndTime ?
      (d.scheduleEndTime as Timestamp).toDate() :
      new Date(
        schedStart.getTime() + matchDurationMin(d, duration) * 60 * 1000,
      );

    // A quadra se libera no fim real da partida encerrada; o descanso da
    // dupla segue contando do previsto, como antes.
    const courtEnd = courtOccupancyWindow(d, duration)?.end;
    const prevCourt = courtBusyUntil[courtId];
    if (courtEnd && (!prevCourt || courtEnd > prevCourt)) {
      courtBusyUntil[courtId] = courtEnd;
    }

    // Rei/Rainha da Praia tem a sua própria conta (`seedKobSchedule`, abaixo).
    if (isKingOfBeachMatch(d.matchType)) continue;
    const teamRestUntil = new Date(schedEnd.getTime() + minRest * 60 * 1000);
    for (const tid of matchTeamIds(d)) {
      const prevTeam = teamBusyUntil[tid];
      if (!prevTeam || teamRestUntil > prevTeam) {
        teamBusyUntil[tid] = teamRestUntil;
      }
    }
  }

  const slots: Array<{
    matchId: string;
    courtId: string;
    start: string;
    end: string;
  }> = allocateCourtSlots({
    courts,
    unscheduled,
    courtBusyUntil,
    teamBusyUntil,
    durationMin: duration,
    minRestMin: minRest,
    avoidAthleteConflict,
    dayStart,
    kobSchedule: seedKobSchedule(
      allMatchData.filter((d) => String(d.dayKey ?? "").trim() === dayKey),
      duration,
    ),
  }).map((slot) => ({
    matchId: slot.matchId,
    courtId: slot.courtId,
    start: slot.start.toISOString(),
    end: slot.end.toISOString(),
  }));
  const skipped: Array<{matchId: string; reason: string}> = eligible
    .filter(waitsForLaterDay)
    .map((doc) => ({matchId: doc.id, reason: "A fase anterior da categoria termina em outro dia."}));

  let applied = 0;
  if (!preview) {
    const batch = db.batch();
    const matchesById = new Map(
      allMatches.map((d) => [d.id, d] as const),
    );
    for (const slot of slots) {
      const matchDoc = matchesById.get(slot.matchId);
      if (!matchDoc) continue;
      const start = new Date(slot.start);
      const end = new Date(slot.end);
      const overlap = detectCourtOverlap(
        slot.courtId,
        start,
        end,
        allMatches,
        slot.matchId,
      );
      const restWarnings = avoidAthleteConflict ?
        detectRestConflict(
          matchDoc.data(),
          start,
          end,
          allMatches,
          minRest,
          slot.matchId,
        ) :
        [];
      if (overlap || restWarnings.length > 0) {
        skipped.push({
          matchId: slot.matchId,
          reason: overlap?.message ?? restWarnings[0]!.message,
        });
        continue;
      }
      const ref = db.doc(
        `${artifactsMatchesPath(projectId)}/${slot.matchId}`,
      );
      batch.update(ref, {
        ...scheduleCourtFields(courts, slot.courtId),
        scheduleTime: Timestamp.fromDate(start),
        scheduleEndTime: Timestamp.fromDate(end),
        dayKey,
        queueStatus: "waiting",
        // Marca a grade como escrita PELO agendador, não por um organizador
        // mexendo numa partida: sem isso, cada uma das N escritas deste lote
        // pareceria um reagendamento manual externo e dispararia sua própria
        // cascata, embaralhando a grade recém-montada.
        scheduleRecalcAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      applied++;
    }
    if (applied > 0) {
      await batch.commit();
    }
  }

  return {ok: true, preview, slots, skipped, count: slots.length, applied};
});

export const applyLeagueRankingForMatch = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const matchId = (request.data?.matchId as string)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const {data} = await getMatchOrThrow(db, projectId, matchId);
  await assertCanManageTournament(db, uid, data.tournamentId as string);
  assertDuelMatch(data);

  const result = await tryAwardLeagueStagePointsForMatch(db, projectId, {
    ...data,
    id: matchId,
  });
  return {ok: true, ...result};
});

/** Concluída com vencedor, e o resultado acabou de ser definido ou o vencedor mudou. */
function isResultJustDecided(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown>,
): boolean {
  if (!isMatchCompleted(after.status)) return false;
  const winnerId = String(after.winnerId ?? "").trim();
  if (!winnerId) return false;
  if (!before || !isMatchCompleted(before.status)) return true;
  return String(before.winnerId ?? "").trim() !== winnerId;
}

/**
 * Decide se uma partida recém-atualizada deve propagar (avanço de chave +
 * ranking de liga): precisa estar concluída com vencedor, e só quando o
 * resultado acabou de ser definido ou o vencedor mudou (correção).
 */
export function shouldPropagateMatchAdvance(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): boolean {
  if (!after) return false;
  // Rodada KOTC não avança vencedor por fiação de chave: quem classifica sai da
  // TABELA da rodada, não de um `winnerId` único (fase 3 do KOTC cuida disso).
  // No Rei/Rainha da Praia também é a classificação que decide, e ele não pontua.
  if (!isFixedTeamDuelMatch(after.matchType)) return false;
  return isResultJustDecided(before, after);
}

/**
 * A partida de Rei/Rainha da Praia não avança chave nem pontua, mas ao encerrar
 * ainda precisa fechar a categoria (na final) e atualizar o contador de ao vivo.
 */
function shouldSettleKobMatch(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): boolean {
  return after !== undefined && isKingOfBeachMatch(after.matchType) && isResultJustDecided(before, after);
}

/** O placar como a classificação do grupo o lê: sets, `resultA`/`resultB`. */
function groupScoreSignature(match: Record<string, unknown>): string {
  return JSON.stringify([match.sets ?? null, match.resultA ?? null, match.resultB ?? null]);
}

/**
 * Um jogo de GRUPO já encerrado teve só o placar corrigido (mesmo vencedor)?
 *
 * `shouldPropagateMatchAdvance` não dispara nesse caso — não há vencedor novo
 * para avançar. Mas o saldo mudou, e ele decide a classificação do grupo e,
 * na chave por campanha, a ordem entre grupos (quem folga, quem pega quem).
 * Sem reagir aqui, o mata-mata ficaria com a ordem antiga em silêncio. Vencedor
 * trocado já passa pelo avanço normal, que refaz o preenchimento do mesmo jeito.
 */
export function shouldRefillKnockoutAfterGroupCorrection(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): boolean {
  if (!before || !after) return false;
  if (!isFixedTeamDuelMatch(after.matchType)) return false;
  const matchType = String(after.matchType ?? "").trim().toLowerCase();
  const isGroup = after.isGroupMatch === true || matchType === "group" || matchType === "groups";
  if (!isGroup) return false;
  if (!isMatchCompleted(before.status) || !isMatchCompleted(after.status)) return false;
  const winnerId = String(after.winnerId ?? "").trim();
  if (!winnerId || String(before.winnerId ?? "").trim() !== winnerId) return false;
  return groupScoreSignature(before) !== groupScoreSignature(after);
}

/**
 * Partida elegível para o auto-agendamento (H3). Quando `respectBracketDeps`
 * é true, pula partidas cujo lado ainda é um placeholder de chave (ex.:
 * "Vencedor Jogo #7") — só agenda quando as duas duplas já foram decididas
 * pela partida anterior (winner/loser advance já aplicado). Partidas de grupo
 * nunca são afetadas: já nascem com as duas duplas reais.
 */
/**
 * Rodada King of the Court já descrita o bastante para reservar quadra e hora.
 *
 * O análogo do placeholder de chave ("Vencedor Jogo #7") aqui são as VAGAS
 * (`kocQualifiers`: "1º Rodada 1", "2º Rodada 1"…), que a geração já grava na
 * semifinal e na final. Como o placeholder, elas descrevem uma rodada que VAI
 * acontecer — dá para pré-reservar antes de saber quem joga, que é o que a
 * etapa de uma quadra só exige: o dia inteiro na grade logo de manhã.
 *
 * Fica de fora só a rodada sem elenco E sem vagas, que não descreve nada.
 */
export function kocRoundIsPlanned(
  data: {kocTeamIds?: unknown; kocQualifiers?: unknown},
): boolean {
  const hasRoster = Array.isArray(data.kocTeamIds) &&
    data.kocTeamIds.some((id) => typeof id === "string" && id.trim() !== "");
  const hasSlots = Array.isArray(data.kocQualifiers) &&
    data.kocQualifiers.length > 0;
  return hasRoster || hasSlots;
}

/**
 * Partida do Rei/Rainha da Praia já descrita o bastante para reservar quadra e
 * hora: com os atletas definidos ou com os rótulos das vagas (`kobSlots`).
 */
export function kobRoundIsPlanned(
  data: {kobTeamIds?: unknown; kobSlots?: unknown},
): boolean {
  const hasRoster = Array.isArray(data.kobTeamIds) && data.kobTeamIds.length > 0;
  const hasSlots = data.kobSlots !== null && typeof data.kobSlots === "object";
  return hasRoster || hasSlots;
}

export function isMatchAutoSchedulable(
  data: {
    teamAId?: unknown;
    teamBId?: unknown;
    matchType?: unknown;
    kocTeamIds?: unknown;
    kocQualifiers?: unknown;
    kobTeamIds?: unknown;
    kobSlots?: unknown;
  },
  respectBracketDeps: boolean,
): boolean {
  if (!respectBracketDeps) return true;
  // A rodada KOTC nasce com os DOIS LADOS VAZIOS — pela regra do duelo ela
  // nunca seria agendável, e o auto-agendamento pulava a categoria inteira em
  // silêncio. Ver `kocRoundIsPlanned`.
  if (isKingOfCourtMatch(data.matchType)) {
    return kocRoundIsPlanned(data);
  }
  if (isKingOfBeachMatch(data.matchType)) {
    return kobRoundIsPlanned(data);
  }
  const teamA = typeof data.teamAId === "string" ? data.teamAId.trim() : "";
  const teamB = typeof data.teamBId === "string" ? data.teamBId.trim() : "";
  return teamA !== "" && teamB !== "";
}

/**
 * Quadras que o auto-agendamento pode usar. `courtIds` vazio (ou ausente) =
 * todas as quadras do torneio, que é o comportamento histórico e o que o app
 * Flutter continua enviando. Quando vem preenchido, filtra PRESERVANDO a ordem
 * do doc do torneio: a ordem das quadras define o desempate na escolha gulosa
 * (`courts[0]` é o chute inicial), então reordenar mudaria a grade gerada.
 * Ids desconhecidos são ignorados — cabe ao chamador tratar o resultado vazio.
 */
export function selectAutoScheduleCourts<T extends {id: string}>(
  allCourts: T[],
  courtIds: unknown,
): T[] {
  if (!Array.isArray(courtIds)) return allCourts;
  const wanted = new Set(
    courtIds
      .map((v) => (typeof v === "string" ? v.trim() : ""))
      .filter((v) => v !== ""),
  );
  if (wanted.size === 0) return allCourts;
  return allCourts.filter((c) => wanted.has(c.id));
}

/**
 * Partida candidata a receber horário nesta rodada de auto-agendamento.
 * Restringe apenas o conjunto que SERÁ agendado — a leitura de ocupação de
 * quadra/descanso continua varrendo todas as partidas do torneio, senão uma
 * partida de outra categoria seria sobreposta.
 */
export function isMatchEligibleForAutoSchedule(
  data: {
    teamAId?: unknown;
    teamBId?: unknown;
    dayKey?: unknown;
    categoryId?: unknown;
  },
  opts: {respectBracketDeps: boolean; dayKey: string; categoryId: string},
): boolean {
  if (!isMatchAutoSchedulable(data, opts.respectBracketDeps)) return false;
  if (opts.categoryId) {
    const cat = typeof data.categoryId === "string" ? data.categoryId.trim() : "";
    if (cat !== opts.categoryId) return false;
  }
  const matchDayKey = String(data.dayKey ?? "").trim();
  return matchDayKey === "" || matchDayKey === opts.dayKey;
}

/**
 * Propaga avanço de chave e ranking quando a partida é concluída — de forma
 * atômica do ponto de vista do cliente e idempotente. Isso substitui as duas
 * chamadas HTTPS sequenciais que o app fazia após gravar o placar (item #1):
 * mesmo que o app caia/perca rede logo após salvar, a chave continua avançando.
 */
export const onTournamentMatchCompletedAdvance = onDocumentUpdated(
  "artifacts/{appId}/public/data/matches/{matchId}",
  async (event) => {
    const before = event.data?.before.data() as
      | Record<string, unknown>
      | undefined;
    const after = event.data?.after.data() as
      | Record<string, unknown>
      | undefined;

    const db = getFirestore();
    const projectId = event.params.appId;
    const matchId = event.params.matchId;

    try {
      await handleDynamicRescheduleOnMatchUpdate(db, projectId, matchId, before, after);
    } catch (e) {
      logger.error("onTournamentMatchCompletedAdvance: reagendamento dinâmico falhou", {matchId, e});
    }

    // KOTC tem o seu próprio caminho: a fase só é montada quando TODAS as
    // rodadas dela terminam, então não passa pelo gate de duelo abaixo — que a
    // fase 0 fechou para KOTC de propósito.
    if (shouldAdvanceKocPhase(before, after) && after) {
      try {
        const result = await tryAdvanceKocPhase(db, projectId, after);
        if (result.advanced > 0) {
          logger.info("koc: fase montada", {
            matchId, phase: result.phase, rounds: result.advanced,
          });
        }
      } catch (e) {
        logger.error("onTournamentMatchCompletedAdvance: avanço KOTC falhou", {matchId, e});
      }
      try {
        // A final KOTC decide a categoria pela TABELA; daqui para baixo é o
        // mesmo caminho de conclusão das outras (campeão + fechamento).
        await tryCompleteTournamentAfterFinal(db, projectId, after);
      } catch (e) {
        logger.error("onTournamentMatchCompletedAdvance: conclusão KOTC falhou", {matchId, e});
      }
      return;
    }

    // Correção só de placar num jogo de grupo: não há avanço nem ranking a
    // propagar, mas a classificação mudou — refaz (ou marca) as vagas do
    // mata-mata. Para jogo de grupo, `advanceBracketWinnerInternal` é só isso.
    if (shouldRefillKnockoutAfterGroupCorrection(before, after) && after) {
      try {
        await advanceBracketWinnerInternal(db, projectId, after);
      } catch (e) {
        logger.error("onTournamentMatchCompletedAdvance: reclassificação falhou", {matchId, e});
      }
      return;
    }

    // Rei/Rainha da Praia passa por aqui só para concluir a categoria e
    // sincronizar o ao vivo: avanço e liga devolvem cedo para esse tipo.
    if (!after) return;
    if (!shouldPropagateMatchAdvance(before, after) && !shouldSettleKobMatch(before, after)) return;

    try {
      await advanceBracketWinnerInternal(db, projectId, after);
    } catch (e) {
      logger.error("onTournamentMatchCompletedAdvance: avanço falhou", {matchId, e});
    }
    try {
      await tryCompleteTournamentAfterFinal(db, projectId, after);
    } catch (e) {
      logger.error("onTournamentMatchCompletedAdvance: conclusão falhou", {matchId, e});
    }
    try {
      await tryAwardLeagueStagePointsForMatch(db, projectId, {
        ...after,
        id: matchId,
      });
    } catch (e) {
      logger.error("onTournamentMatchCompletedAdvance: ranking falhou", {matchId, e});
    }
    try {
      await syncTournamentLiveMatchesNow(
        db,
        projectId,
        String(after.tournamentId ?? ""),
      );
    } catch (e) {
      logger.warn("onTournamentMatchCompletedAdvance: sync falhou", {matchId, e});
    }
  },
);
