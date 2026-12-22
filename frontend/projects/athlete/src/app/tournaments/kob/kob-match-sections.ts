import { kobPhaseLabel, kobPhaseOrder } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';

/** Uma seção da lista "Partidas" de uma categoria de Rei/Rainha da Praia. */
export interface KobMatchSection {
  id: string;
  /** "Classificatória · Rodada 2", "Segunda fase · Rodada 1", "Final". */
  title: string;
  /** A rodada mistura grupos: cada card precisa dizer de qual é. */
  showGroup: boolean;
  matches: TournamentMatch[];
}

/**
 * As partidas do formato em seções por fase e rodada, na ordem de disputa. Substitui as colunas
 * de mata-mata, que não existem aqui: a rodada recomeça em cada fase e as duplas mudam a cada
 * jogo. Partidas de outro formato são ignoradas.
 */
export function kobMatchSectionsOf(matches: readonly TournamentMatch[]): KobMatchSection[] {
  const games = matches.filter((m) => m.kob != null);
  // A letra se repete entre fases: os grupos contam dentro de cada uma.
  const groupCountOf = (phase: number): number =>
    new Set(games.filter((m) => kobPhaseOrder(m.kob!) === phase).map((m) => m.kob!.groupId)).size;
  const keys = [...new Set(games.map(sectionKeyOf))].sort((a, b) => a.localeCompare(b, 'en', { numeric: true }));

  return keys.map((key) => {
    const inSection = games.filter((m) => sectionKeyOf(m) === key).sort(byGroupThenNumber);
    const first = inSection[0]!;
    const kob = first.kob!;
    return {
      id: `kob-${key}`,
      title: kob.isFinal ? kobPhaseLabel(kob) : `${kobPhaseLabel(kob)} · Rodada ${first.round}`,
      showGroup: groupCountOf(kobPhaseOrder(kob)) > 1,
      matches: inSection,
    };
  });
}

/** "1-2" = classificatória, rodada 2. A final é uma seção só, qualquer que seja a rodada dela. */
function sectionKeyOf(m: TournamentMatch): string {
  const kob = m.kob!;
  return kob.isFinal ? `${kobPhaseOrder(kob)}-0` : `${kobPhaseOrder(kob)}-${m.round}`;
}

function byGroupThenNumber(a: TournamentMatch, b: TournamentMatch): number {
  return (a.kob?.groupId ?? '').localeCompare(b.kob?.groupId ?? '') || a.matchNumber - b.matchNumber;
}
