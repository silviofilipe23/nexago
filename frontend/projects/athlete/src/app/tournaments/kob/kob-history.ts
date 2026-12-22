import { kobPhaseLabel, kobSideIds, type KobMatchState } from '@nexago/king-of-beach';
import { sideOf, type MatchSide, type MatchSideFields } from '../tournament-live.selectors';

/**
 * Um jogo do Rei/Rainha da Praia numa lista FORA do torneio (histórico, perfil público): com quem o
 * atleta jogou, contra quem e em que fase. A dupla só existe naquele jogo, então não há equipe
 * para nomear nem para abrir. Puro.
 */

const FALLBACK_ATHLETE = 'Atleta';

export type KobHistoryMatch = MatchSideFields & { teamADescription: string | null; teamBDescription: string | null };

export interface KobHistoryText {
  /** "Classificatória", "Segunda fase", "Final". */
  phaseLabel: string;
  /** "com Bia". */
  partnerLabel: string;
  /** "Cida / Duda". */
  opponentName: string;
}

/** Os docs de `teams` que dão nome a quem jogou: as duas equipes, ou a inscrição individual de cada
 *  atleta quando os lados são duplas de uma rodada. */
export function matchRosterTeamIds(m: MatchSideFields): string[] {
  const ids = m.kob ? [...m.kob.sideA, ...m.kob.sideB] : [m.teamAId, m.teamBId];
  return ids.filter((id) => id.length > 0);
}

/** O nome de cada atleta de um lado: o do perfil, senão o que o servidor gravou no jogo, que segue a
 *  ordem do elenco ("Ana / Bia"). */
function sideNamesOf(m: KobHistoryMatch, kob: KobMatchState, side: MatchSide, nameOf: (soloTeamId: string) => string | null) {
  const ids = kobSideIds(kob, side);
  const written = ((side === 'A' ? m.teamADescription : m.teamBDescription) ?? '').split(' / ');
  const isPair = written.length === ids.length;
  return ids.map((id, i) => ({ id, name: nameOf(id) ?? ((isPair && written[i]?.trim()) || FALLBACK_ATHLETE) }));
}

/** `null` em partida comum e em jogo do formato que não é do atleta. */
export function kobHistoryTextOf(
  m: KobHistoryMatch,
  myTeamIds: ReadonlySet<string>,
  nameOf: (soloTeamId: string) => string | null,
): KobHistoryText | null {
  const side = sideOf(m, myTeamIds);
  if (!m.kob || !side) return null;
  const partner = sideNamesOf(m, m.kob, side, nameOf).find(({ id }) => !myTeamIds.has(id));
  const opponents = sideNamesOf(m, m.kob, side === 'A' ? 'B' : 'A', nameOf);
  return {
    phaseLabel: kobPhaseLabel(m.kob),
    partnerLabel: `com ${partner?.name ?? FALLBACK_ATHLETE}`,
    opponentName: opponents.map(({ name }) => name).join(' / '),
  };
}
