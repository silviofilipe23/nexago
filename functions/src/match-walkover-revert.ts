import {onCall, HttpsError} from "firebase-functions/v2/https";
import {getFirestore, FieldValue, type Firestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {isDuelMatch, isKingOfBeachMatch, isMatchCompleted, isMatchInProgress} from "./match-status";
import {isWalkoverMatch} from "./rating-engine";
import {syncTournamentLiveMatchesNow} from "./tournament-live-matches";
import {revokeLeagueStagePointsForMatch} from "./league-ranking";
import {revokeTournamentMatchXpAwards} from "./tournament-match-gamification";
import {revokeBracketPredictionCredits} from "./tournament-predictions";
import {
  advanceSlotDescription,
  findMatchByNumber,
  parseAdvanceSlot,
} from "./category-bracket-advance";
import {isGroupStageMatch, isPoolRoundRobinComplete, type GroupMatchData} from "./group-standings";
import {assertCanManageTournament} from "./tournament-acl";
import {isFinalMatchType} from "./tournament-completion";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";
import {loadCategoryGroupsPreview, revertToScheduledFields} from "./organizer-match-ops";
import {CLIENT_FACING_REGIONS} from "./function-regions";

/**
 * Reverter um W.O. lançado por engano.
 *
 * `declareMatchWalkover` encerra a partida e dispara tudo o que um resultado
 * dispara: a dupla vencedora (e, na dupla eliminação, a perdedora) entra na
 * próxima partida, a final carimba campeão e pode encerrar o torneio, e a liga
 * premia a colocação. Desfazer só o doc da partida deixaria a chave com uma
 * dupla que não ganhou nada — por isso a reversão desfaz o que o W.O. propagou,
 * e RECUSA quando a propagação já virou jogo (a próxima partida começou).
 *
 * Fica de fora de propósito, porque já se corrige sozinho quando a partida for
 * jogada: o evento de rating do W.O. é `skipped` e o resultado real o substitui
 * (`rating-engine.ts`, caminho de correção).
 */

type TeamSlot = "teamAId" | "teamBId";

export interface WalkoverSlotClear {
  ref: FirebaseFirestore.DocumentReference;
  field: TeamSlot;
  /** Placeholder que volta pro lugar do nome ("Vencedor Jogo #7"); ausente = mantém o atual. */
  description?: string;
  /** Limpa também o aviso de vaga divergente da chave por campanha. */
  clearDrift?: boolean;
}

/** Na quadra, em andamento ou encerrada — a dupla já jogou ali, não dá pra tirar. */
export function hasMatchStarted(data: Record<string, unknown>): boolean {
  return isMatchInProgress(data.status) ||
    isMatchCompleted(data.status) ||
    data.queueStatus === "on_court";
}

/**
 * O que fazer com a vaga que o W.O. preencheu na partida seguinte.
 * - `skip`: a vaga não tem essa dupla (nunca avançou, ou alguém já trocou).
 * - `blocked`: a dupla já está jogando/jogou ali — reverter apagaria um jogo.
 * - `clear`: volta a vaga para o placeholder.
 */
export function bracketSlotRevertAction(
  target: Record<string, unknown>,
  field: TeamSlot,
  teamId: string,
): "skip" | "blocked" | "clear" {
  if (String(target[field] ?? "").trim() !== teamId) return "skip";
  return hasMatchStarted(target) ? "blocked" : "clear";
}

/** Campos da partida revertida: volta a "agendada" sem resultado e sem o check-in do W.O. */
export function revertWalkoverFields(): Record<string, unknown> {
  return {
    ...revertToScheduledFields(),
    // O W.O. sobrescreve o check-in das duas duplas ("wo" pro ausente); o que
    // havia antes se perdeu, então a mesa refaz a chamada do zero.
    checkIn: FieldValue.delete(),
  };
}

function blockedError(matchNumber: unknown): HttpsError {
  const label = typeof matchNumber === "number" ? `A partida #${matchNumber}` : "A partida seguinte";
  return new HttpsError(
    "failed-precondition",
    `${label} já começou com a dupla que avançou por este W.O. Reverta o resultado dela antes.`,
    {reason: "next_match_started"},
  );
}

/** Mata-mata: as vagas que receberam vencedor/perdedor deste jogo. Lança se alguma já virou jogo. */
async function knockoutSlotClears(
  db: Firestore,
  matchesPath: string,
  match: Record<string, unknown>,
): Promise<WalkoverSlotClear[]> {
  // Rei/Rainha da Praia não avança vencedor (`advanceBracketWinnerInternal`), e a
  // conta sem fiação abaixo cairia em outro jogo do rodízio.
  if (isKingOfBeachMatch(match.matchType)) return [];
  const tournamentId = String(match.tournamentId ?? "").trim();
  const categoryId = String(match.categoryId ?? "").trim();
  const winnerId = String(match.winnerId ?? "").trim();
  const teamAId = String(match.teamAId ?? "").trim();
  const teamBId = String(match.teamBId ?? "").trim();
  const loserId = winnerId === teamAId ? teamBId : teamAId;

  const winnerAdvance = parseAdvanceSlot(match.winnerAdvance);
  const loserAdvance = parseAdvanceSlot(match.loserAdvance);
  const targets: Array<{matchNumber: number; round?: number; field: TeamSlot; teamId: string; kind: "WINNER" | "LOSER"}> = [];
  if (winnerAdvance) targets.push({...winnerAdvance, field: winnerAdvance.teamSlot, teamId: winnerId, kind: "WINNER"});
  if (loserAdvance && loserId) targets.push({...loserAdvance, field: loserAdvance.teamSlot, teamId: loserId, kind: "LOSER"});
  if (!winnerAdvance && !loserAdvance) {
    // Chave sem fiação: o mesmo cálculo de `advanceBracketWinnerInternal`.
    const round = Number(match.round ?? 0);
    const matchNumber = Number(match.matchNumber ?? 0);
    targets.push({
      matchNumber: Math.ceil(matchNumber / 2),
      round: round + 1,
      field: matchNumber % 2 === 1 ? "teamAId" : "teamBId",
      teamId: winnerId,
      kind: "WINNER",
    });
  }

  const clears: WalkoverSlotClear[] = [];
  for (const target of targets) {
    const doc = await findMatchByNumber(db, matchesPath, tournamentId, categoryId, target.matchNumber, target.round);
    if (!doc) continue;
    const action = bracketSlotRevertAction(doc.data(), target.field, target.teamId);
    if (action === "blocked") throw blockedError(doc.data().matchNumber);
    if (action === "skip") continue;
    clears.push({ref: doc.ref, field: target.field, description: advanceSlotDescription(target.kind, match)});
  }
  return clears;
}

/**
 * Fase de grupos: se este W.O. fechou os grupos, o mata-mata foi preenchido
 * pela classificação. Sem ele os grupos voltam a estar incompletos, então TODA
 * vaga por classificação volta a "a definir" (a ordem entre grupos depende de
 * todos eles). Lança se algum jogo do mata-mata preenchido já começou.
 */
async function groupStageSlotClears(
  db: Firestore,
  matchesPath: string,
  match: Record<string, unknown>,
): Promise<WalkoverSlotClear[]> {
  const tournamentId = String(match.tournamentId ?? "").trim();
  const categoryId = String(match.categoryId ?? "").trim();
  const groups = await loadCategoryGroupsPreview(db, tournamentId, categoryId);
  if (groups.length === 0) return [];

  const snap = await db
    .collection(matchesPath)
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .get();
  const groupMatches = snap.docs
    .map((doc) => doc.data() as GroupMatchData)
    .filter(isGroupStageMatch);
  const wasComplete = groups.every((g) => isPoolRoundRobinComplete(g.id, g.teamIds, groupMatches));
  if (!wasComplete) return [];

  const clears: WalkoverSlotClear[] = [];
  for (const doc of snap.docs) {
    const data = doc.data();
    if (isGroupStageMatch(data as GroupMatchData)) continue;
    const filled = (["teamAId", "teamBId"] as const).filter((field) => {
      const qualifier = field === "teamAId" ? data.teamAQualifier : data.teamBQualifier;
      return qualifier != null && String(data[field] ?? "").trim() !== "";
    });
    if (filled.length === 0) continue;
    if (hasMatchStarted(data)) throw blockedError(data.matchNumber);
    for (const field of filled) clears.push({ref: doc.ref, field, clearDrift: true});
  }
  return clears;
}

/** Final revertida: a categoria volta a ter chave em andamento e o torneio sai de "concluído". */
async function revertCategoryCompletion(
  db: Firestore,
  batch: FirebaseFirestore.WriteBatch,
  match: Record<string, unknown>,
): Promise<void> {
  const tournamentId = String(match.tournamentId ?? "").trim();
  const categoryId = String(match.categoryId ?? "").trim();
  const tournamentRef = db.doc(`tournaments/${tournamentId}`);
  const tournament = (await tournamentRef.get()).data() ?? {};
  const patch: Record<string, unknown> = {
    categoryOps: {
      [categoryId]: {
        bracketStatus: "published",
        championTeamId: FieldValue.delete(),
        completedAt: FieldValue.delete(),
      },
    },
    updatedAt: FieldValue.serverTimestamp(),
  };
  // Só desfaz o encerramento automático (`tryCompleteTournamentAfterFinal`):
  // cancelado é decisão do organizador e fica. `closed` é o estado de um
  // evento rodando — inscrições encerradas.
  const listing = String(tournament.listingStatus ?? tournament.status ?? "").trim().toLowerCase();
  if (listing === "completed") {
    patch.listingStatus = "closed";
    patch.status = "closed";
    patch.completedAt = FieldValue.delete();
  }
  batch.set(tournamentRef, patch, {merge: true});
}

/**
 * Prêmios que o W.O. rendeu e que NÃO se corrigem sozinhos se a partida for
 * rejogada com outro vencedor: XP de vitória e crédito de palpite são
 * idempotentes por partida, então o vencedor errado ficaria com eles e o certo
 * ganharia de novo. Pontos de liga: o perdedor do W.O. ficaria com os de
 * eliminado até a partida ser jogada. Falha aqui não desfaz a reversão (a
 * chave já está certa) — fica no log.
 *
 * O ranking geral (`tournament-ranking.ts`) fica: ele sobrescreve a colocação
 * por torneio, e a partida rejogada (ou a fase seguinte) reescreve a entrada.
 */
async function revokeWalkoverRewards(
  db: Firestore,
  projectId: string,
  matchId: string,
  match: Record<string, unknown>,
): Promise<void> {
  const tournamentId = String(match.tournamentId ?? "").trim();
  const steps: Array<[string, () => Promise<unknown>]> = [
    ["liga", () => revokeLeagueStagePointsForMatch(db, projectId, {...match, id: matchId})],
    ["XP", () => revokeTournamentMatchXpAwards({
      db, projectId, matchId, winnerTeamId: String(match.winnerId ?? ""),
    })],
    ["palpites", () => revokeBracketPredictionCredits({db, matchId, tournamentId})],
  ];
  for (const [label, run] of steps) {
    try {
      await run();
    } catch (e) {
      logger.error(`revertMatchWalkover: revogar ${label} falhou`, {matchId, e});
    }
  }
}

/** Núcleo de `revertMatchWalkover`, testável sem o wrapper `onCall`. */
export async function revertMatchWalkoverCore(
  db: Firestore,
  uid: string,
  input: Record<string, unknown>,
): Promise<{ok: true; clearedSlots: number}> {
  const matchId = (input.matchId as string | undefined)?.trim();
  if (!matchId) throw new HttpsError("invalid-argument", "matchId obrigatório");

  const projectId = getFirebaseProjectId();
  const matchesPath = artifactsMatchesPath(projectId);
  const ref = db.doc(`${matchesPath}/${matchId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Partida não encontrada");
  const match = snap.data()!;
  const tournamentId = String(match.tournamentId ?? "").trim();
  // Mesmo guard de quem declara o W.O.
  await assertCanManageTournament(db, uid, tournamentId);

  if (!isDuelMatch(match.matchType) || !isMatchCompleted(match.status) || !isWalkoverMatch(match)) {
    throw new HttpsError(
      "failed-precondition",
      "Só dá pra reverter uma partida encerrada por W.O.",
      {reason: "not_a_walkover"},
    );
  }

  // Tudo o que pode recusar roda ANTES de qualquer escrita.
  const clears = isGroupStageMatch(match as GroupMatchData) ?
    await groupStageSlotClears(db, matchesPath, match) :
    await knockoutSlotClears(db, matchesPath, match);

  const batch = db.batch();
  batch.update(ref, revertWalkoverFields());
  for (const clear of clears) {
    const descField = clear.field === "teamAId" ? "teamADescription" : "teamBDescription";
    batch.update(clear.ref, {
      [clear.field]: "",
      ...(clear.description ? {[descField]: clear.description} : {}),
      ...(clear.clearDrift ? {qualifierDrift: FieldValue.delete()} : {}),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }
  if (isFinalMatchType(String(match.matchType ?? ""))) {
    await revertCategoryCompletion(db, batch, match);
  }
  await batch.commit();

  // W.O. numa partida que estava ao vivo deixa o ponto a ponto da tentativa;
  // sem apagar, a mesa replaya esses pontos quando a partida recomeçar.
  const events = await ref.collection("pointEvents").get();
  await Promise.all(events.docs.map((doc) => doc.ref.delete()));

  await revokeWalkoverRewards(db, projectId, matchId, match);
  await syncTournamentLiveMatchesNow(db, projectId, tournamentId);

  logger.info("revertMatchWalkover", {matchId, uid, clearedSlots: clears.length});
  return {ok: true, clearedSlots: clears.length};
}

/** Callable do organizador para desfazer um W.O. lançado por engano. Ver `revertMatchWalkoverCore`. */
export const revertMatchWalkover = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  return revertMatchWalkoverCore(getFirestore(), uid, request.data ?? {});
});
