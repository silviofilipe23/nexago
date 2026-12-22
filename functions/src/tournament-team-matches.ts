/**
 * "Esta equipe já entrou em alguma chave?" — a pergunta que separa o doc de
 * equipe descartável do que sustenta partida publicada.
 *
 * Queries de campo único (mesmo padrão de index-avoidance do resto do repo) em
 * vez de um `or`: a partida guarda a equipe em `teamAId` OU `teamBId`, e no
 * Rei/Rainha da Praia, em que os lados são duplas de um jogo só, a equipe solo
 * está em `kobTeamIds`. O índice automático de campo único cobre as três.
 */

import type {Firestore} from "firebase-admin/firestore";
import {artifactsMatchesPath} from "./firebase-paths";

export async function teamAppearsInAnyMatch(
  db: Firestore,
  projectId: string,
  teamId: string,
): Promise<boolean> {
  const id = teamId.trim();
  if (!id) return false;
  const matches = db.collection(artifactsMatchesPath(projectId));
  const [comoA, comoB, noRei] = await Promise.all([
    matches.where("teamAId", "==", id).limit(1).get(),
    matches.where("teamBId", "==", id).limit(1).get(),
    matches.where("kobTeamIds", "array-contains", id).limit(1).get(),
  ]);
  return !comoA.empty || !comoB.empty || !noRei.empty;
}
