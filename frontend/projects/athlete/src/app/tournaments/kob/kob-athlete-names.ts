import type { Firestore } from 'firebase/firestore';
import { kobAthleteNameOf } from './kob-identity';
import { matchRosterTeamIds } from './kob-history';
import { fetchPublicProfilesByIds } from '../../data/public-profiles-repository';
import { fetchTeamsByIds, type ArenaMatch } from '../../data/teams-repository';

/** Nomes de quem jogou as partidas do Rei/Rainha da Praia da lista. Sem nenhuma, não lê nada. Falha
 *  de leitura não derruba a tela: ela cai no nome que o servidor gravou no jogo. */
export async function fetchKobAthleteNames(
  db: Firestore,
  projectId: string,
  matches: readonly ArenaMatch[],
): Promise<(soloTeamId: string) => string | null> {
  const ids = [...new Set(matches.filter((m) => m.kob).flatMap(matchRosterTeamIds))];
  if (ids.length === 0) return () => null;
  try {
    const teams = await fetchTeamsByIds(db, projectId, ids);
    const profiles = await fetchPublicProfilesByIds(
      db,
      [...teams.values()].map((team) => team.player1Id),
    );
    return (soloTeamId) => kobAthleteNameOf(teams, profiles, soloTeamId);
  } catch {
    return () => null;
  }
}
