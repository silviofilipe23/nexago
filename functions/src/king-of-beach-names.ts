import type {Firestore} from "firebase-admin/firestore";
import {artifactsTeamsPath} from "./firebase-paths";
import {chunkList} from "./test-data-cleanup";
import {extractTeamMemberUids} from "./tournament-team-category";

/**
 * Nome de cada atleta do Rei/Rainha da Praia. A inscrição é uma equipe solo sem
 * nome próprio; quem aparece no jogo é o atleta, pelo perfil público.
 */

const FALLBACK_NAME = "Atleta";
const READ_CHUNK = 100;

type Data = Record<string, unknown>;

function text(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

/** Apelido, senão nome completo. A barra vira hífen: as telas separam a dupla por ela. */
export function kobAthleteName(profile: Data | undefined): string {
  const name = text(profile?.nickname) || text(profile?.fullName) || FALLBACK_NAME;
  return name.replace(/\//g, "-");
}

/** Lê os docs em lotes, por caminho; os que não existem ficam de fora. */
async function loadDocs(db: Firestore, paths: readonly string[]): Promise<Map<string, Data>> {
  const chunks = await Promise.all(
    chunkList([...paths], READ_CHUNK).map((chunk) =>
      db.getAll(...chunk.map((path) => db.doc(path)))),
  );
  return new Map(
    chunks.flat().filter((snap) => snap.exists).map((snap) => [snap.id, snap.data() as Data]),
  );
}

/** Id da equipe solo → nome do atleta dela. */
export async function loadKobAthleteNames(
  db: Firestore,
  projectId: string,
  teamIds: readonly string[],
): Promise<Map<string, string>> {
  const teams = await loadDocs(db, teamIds.map((id) => `${artifactsTeamsPath(projectId)}/${id}`));
  const uidOf = (teamId: string): string => extractTeamMemberUids(teams.get(teamId))[0] ?? "";
  const uids = [...new Set(teamIds.map(uidOf).filter(Boolean))];
  const profiles = await loadDocs(db, uids.map((uid) => `public_profiles/${uid}`));
  return new Map(teamIds.map((id) => [id, kobAthleteName(profiles.get(uidOf(id)))]));
}
