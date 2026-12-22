import { kobSideText, type KobWordGender } from '@nexago/king-of-beach';
import { duoAvatarsOf, duoInitialsOf, type DuoPlayer, type ProfilesById, type TeamsById } from '../duo-identity';

/**
 * Rei/Rainha da Praia: como um atleta e um lado de partida se apresentam.
 *
 * O lado de uma partida do formato NÃO é uma equipe: `teamAId`/`teamBId` guardam uma chave
 * sintética sem doc em `teams`. Quem existe é a inscrição solo de cada atleta (uma equipe de um
 * membro só), e é por ela que nome e foto são resolvidos.
 */

const UNKNOWN_PLAYER: DuoPlayer = { initial: '—', photo: null };
const FALLBACK_ATHLETE = 'Atleta';
const FALLBACK_SLOT = 'A definir';

/** Nome do atleta de uma inscrição solo; `null` enquanto equipe ou perfil não chegaram. A barra
 *  vira hífen, como no servidor: as telas separam a dupla por ela. */
export function kobAthleteNameOf(teams: TeamsById, profiles: ProfilesById, soloTeamId: string): string | null {
  const team = teams.get(soloTeamId);
  const name = team ? (profiles.get(team.player1Id)?.displayName?.trim() ?? '') : '';
  return name ? name.replace(/\//g, '-') : null;
}

export function kobAthletePlayerOf(teams: TeamsById, profiles: ProfilesById, soloTeamId: string): DuoPlayer {
  return { initial: duoInitialsOf(teams, profiles, soloTeamId)[0], photo: duoAvatarsOf(teams, profiles, soloTeamId)[0] };
}

export interface KobSideIdentity {
  name: string;
  players: [DuoPlayer, DuoPlayer];
  /** Lado ainda sem elenco ("1º e 4º classificados"). */
  tbd: boolean;
}

/**
 * Um lado da partida pelos dois atletas dele. `description` é o que o servidor gravou no doc
 * ("Nome1 / Nome2" ou o rótulo da vaga): vale enquanto os nomes não chegam e é tudo o que existe
 * numa vaga — aí reescrita no gênero da categoria, sem retrato de ninguém.
 */
export function kobSideIdentityOf(
  teams: TeamsById,
  profiles: ProfilesById,
  athleteIds: readonly string[],
  description: string | null,
  gender: KobWordGender,
): KobSideIdentity {
  const [first, second] = athleteIds;
  if (!first || !second) {
    return { name: description ? kobSideText(description, gender) : FALLBACK_SLOT, players: [UNKNOWN_PLAYER, UNKNOWN_PLAYER], tbd: true };
  }
  const names = [first, second].map((id) => kobAthleteNameOf(teams, profiles, id));
  const isHydrated = names.every((name) => name !== null);
  return {
    name: isHydrated || !description ? names.map((name) => name ?? FALLBACK_ATHLETE).join(' / ') : description,
    players: [kobAthletePlayerOf(teams, profiles, first), kobAthletePlayerOf(teams, profiles, second)],
    tbd: false,
  };
}
