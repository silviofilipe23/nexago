import { environment } from '../../../environments/environment';
import { organizerFirestore } from '../data/firestore';
import { isKingOfBeachCategory } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import { fetchProfileDisplays, fetchTeamsByIds, teamMemberIds } from '../data/teams-repository';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { getTournament } from '../data/tournaments-repository';
import { isKobFinalStale, latestKobFinal, type PodioTeamSource } from './podio';

/** Elenco (nome + foto) das equipes do pódio — `teams` e `public_profiles`, como no telão. */
export async function fetchPodioSources(teamIds: readonly string[]): Promise<Map<string, PodioTeamSource>> {
  const projectId = environment.firebase.projectId;
  if (!projectId || teamIds.length === 0) return new Map();
  const db = organizerFirestore();
  const teams = await fetchTeamsByIds(db, projectId, teamIds);
  const profiles = await fetchProfileDisplays(db, [...teams.values()].flatMap((t) => teamMemberIds(t)));
  const out = new Map<string, PodioTeamSource>();
  for (const [id, team] of teams) {
    out.set(id, {
      teamName: team.teamName,
      members: teamMemberIds(team).map((uid) => ({
        name: profiles.get(uid)?.name ?? '',
        photoUrl: profiles.get(uid)?.photoUrl ?? null,
      })),
    });
  }
  return out;
}

/** `true` quando a categoria em memória é de antes da final: falta o 3º lugar gravado. */
export function needsFreshKobCategory(
  matches: readonly TournamentMatch[],
  category: Pick<OrganizerTournamentCategory, 'id' | 'bracketFormat' | 'kobOps'> | null | undefined,
): boolean {
  if (!category || !isKingOfBeachCategory(category)) return false;
  const final = latestKobFinal(matches.filter((m) => m.categoryId === category.id));
  return final != null && isKobFinalStale(final, category.kobOps?.final ?? null);
}

/** Relê a categoria do torneio. `null` se ele ou ela não existir mais. */
export async function fetchCategory(tournamentId: string, categoryId: string): Promise<OrganizerTournamentCategory | null> {
  const tournament = await getTournament(tournamentId);
  return tournament?.categories.find((c) => c.id === categoryId) ?? null;
}
