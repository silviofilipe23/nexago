import type {Firestore} from "firebase-admin/firestore";

/**
 * Chave de lançamento da votação do destaque da categoria — doc `appConfig/tournamentVoting`.
 * Ausente ou inválido = desligado (`functions/scripts/set-tournament-voting-flag.js`).
 */
export const TOURNAMENT_VOTING_CONFIG_PATH = "appConfig/tournamentVoting";

export function parseTournamentVotingFlag(raw: unknown): boolean {
  const data = (raw ?? {}) as Record<string, unknown>;
  return data.enabled === true;
}

export async function loadTournamentVotingFlag(db: Firestore): Promise<boolean> {
  const snap = await db.doc(TOURNAMENT_VOTING_CONFIG_PATH).get();
  return parseTournamentVotingFlag(snap.exists ? snap.data() : undefined);
}
