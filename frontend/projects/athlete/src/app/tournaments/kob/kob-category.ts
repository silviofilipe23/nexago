import {
  buildKobPhasesView,
  isKingOfBeachFormat,
  kobSideIds,
  kobSideOfAthlete,
  kobWords,
  type KobMatchState,
  type KobPhaseMatch,
  type KobPhasesView,
  type KobWordGender,
} from '@nexago/king-of-beach';
import { matchIsCompleted, type TournamentMatch } from '../../data/matches-repository';
import type { TournamentCategoryOffer } from '../../data/tournaments-repository';

/**
 * Rei/Rainha da Praia no portal do atleta: a ponte entre o que o portal carrega (categoria e
 * partidas) e a leitura pura das fases em `@nexago/king-of-beach`. Sem Firestore nem Angular.
 */

const UNKNOWN_GENDER_LABEL = 'Rei/Rainha da Praia';

export function isKingOfBeachCategory(category: Pick<TournamentCategoryOffer, 'bracketFormat'> | null | undefined): boolean {
  return isKingOfBeachFormat(category?.bracketFormat);
}

/** Gênero das palavras da tela. O formato só existe em categoria masculina ou feminina; mista ou
 *  desconhecida fica sem gênero (rótulo neutro no nome do formato, masculino genérico no resto). */
export function kobGenderOf(category: Pick<TournamentCategoryOffer, 'genderType'> | null | undefined): KobWordGender {
  if (category?.genderType === 'F') return 'female';
  if (category?.genderType === 'M') return 'male';
  return category ? 'mixed' : null;
}

/** "Rainha da Praia" / "Rei da Praia"; sem gênero definido, "Rei/Rainha da Praia". */
export function kingOfBeachFormatLabelOf(genderType: TournamentCategoryOffer['genderType'] | null | undefined): string {
  if (genderType === 'F') return kobWords('female').fullTitle;
  if (genderType === 'M') return kobWords('male').fullTitle;
  return UNKNOWN_GENDER_LABEL;
}

/** Uma partida do formato com o que a leitura das fases precisa, guardando a original. */
export interface KobAthleteMatch extends KobPhaseMatch {
  match: TournamentMatch;
}

/** O vencedor é uma chave de lado (`teamAId`/`teamBId`), nunca um atleta. */
function winnerSideOf(m: TournamentMatch): 'A' | 'B' | null {
  if (!matchIsCompleted(m) || !m.winnerId) return null;
  if (m.teamAId && m.winnerId === m.teamAId) return 'A';
  if (m.teamBId && m.winnerId === m.teamBId) return 'B';
  return null;
}

export function kobAthleteMatchOf(m: TournamentMatch): KobAthleteMatch | null {
  if (!m.kob) return null;
  const sum = (side: 'a' | 'b'): number => m.sets.reduce((total, set) => total + set[side], 0);
  return {
    match: m,
    matchNumber: m.matchNumber,
    round: m.round,
    kob: m.kob,
    completed: matchIsCompleted(m),
    winner: winnerSideOf(m),
    pointsA: sum('a'),
    pointsB: sum('b'),
  };
}

/** As fases da categoria como o atleta vê; `null` quando ela não é do formato. */
export function kobPhasesOf(
  category: Pick<TournamentCategoryOffer, 'kob'> | null | undefined,
  categoryMatches: readonly TournamentMatch[],
): KobPhasesView<KobAthleteMatch> | null {
  const plan = category?.kob;
  if (!plan) return null;
  return buildKobPhasesView({
    config: plan.config,
    groups: plan.groups,
    matches: categoryMatches.map(kobAthleteMatchOf).filter((m): m is KobAthleteMatch => m !== null),
    builtStages: plan.builtStages,
    finalSnapshot: plan.final,
  });
}

/** Com quem o atleta joga ESTA partida. `null` fora do formato ou quando ela não é dele. */
export function kobPartnerIdOf(m: { kob?: KobMatchState | null }, myAthleteIds: ReadonlySet<string>): string | null {
  const side = m.kob ? kobSideOfAthlete(m.kob, myAthleteIds) : null;
  if (!m.kob || !side) return null;
  return kobSideIds(m.kob, side).find((id) => !myAthleteIds.has(id)) ?? null;
}

function athletesOf(kob: KobMatchState): string[] {
  return [...kob.sideA, ...kob.sideB, ...kob.sitsOut];
}

/** Atletas já sorteados na categoria (quem joga e quem folga em alguma rodada). */
export function kobAthleteIdsOf(categoryMatches: readonly TournamentMatch[]): string[] {
  return [...new Set(categoryMatches.flatMap((m) => (m.kob ? athletesOf(m.kob) : [])))];
}

/**
 * Ids de `teams` que as telas precisam para dar nome e foto a quem joga.
 *
 * Partida comum: as duas duplas. Rei/Rainha da Praia: a inscrição solo de cada atleta do elenco
 * e dos grupos sorteados — NUNCA `teamAId`/`teamBId`, que ali são chaves de lado sem doc (pedi-las
 * não devolve nada e ainda faz o tempo real achar, a cada snapshot, que falta equipe).
 */
export function teamIdsToHydrateOf(
  matches: readonly TournamentMatch[],
  categories: readonly Pick<TournamentCategoryOffer, 'kob'>[] = [],
): string[] {
  const fromMatches = matches.flatMap((m) => (m.kob ? athletesOf(m.kob) : [m.teamAId, m.teamBId]));
  const fromPlans = categories.flatMap((category) => {
    const plan = category.kob;
    if (!plan) return [];
    const final = plan.final ? [...plan.final.finalists, ...plan.final.partners, plan.final.third ?? ''] : [];
    return [...plan.groups.flatMap((group) => group.teamIds), ...plan.builtStages.flatMap((stage) => stage.qualified), ...final];
  });
  return [...new Set([...fromMatches, ...fromPlans].filter((id) => id.length > 0))];
}
