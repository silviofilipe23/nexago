/** Prévia da chave do qualify — espelho de `qualifyBracketShape` (functions/src/qualify-bracket-builder.ts):
 *  `spots` seções de eliminação simples; o vencedor de cada seção se classifica. */
export interface QualifyPlan {
  sections: number;
  rounds: number;
  byes: number;
  matches: number;
}

/** `null` quando há vaga para todos (`teamCount <= spots`) ou `spots` é inválido. */
export function planQualify(teamCount: number, spots: number): QualifyPlan | null {
  if (!Number.isInteger(spots) || spots < 1 || teamCount <= spots) return null;
  let rounds = 1;
  while (spots * 2 ** rounds < teamCount) rounds++;
  // Eliminação simples: cada jogo elimina uma dupla, e saem `teamCount - spots`.
  return { sections: spots, rounds, byes: spots * 2 ** rounds - teamCount, matches: teamCount - spots };
}

export interface QualifyMatchLite {
  roundNumber: number;
  status: string;
  /** Vazio enquanto a partida não tem vencedor. */
  winnerTeamId: string;
}

export interface QualifyClassified {
  /** Última rodada inteira decidida — mesma regra de `decideByBracket` no servidor. */
  decided: boolean;
  /** Vencedores da última rodada (os já decididos) mais quem passou direto. */
  teamIds: string[];
}

/** Classificados do qualify a partir das partidas. A última rodada é a maior gravada nas partidas
 *  (o servidor gera todas as rodadas de uma vez). */
export function qualifyClassified(matches: readonly QualifyMatchLite[], directQualifiers: readonly string[]): QualifyClassified {
  const lastRound = matches.reduce((max, m) => Math.max(max, m.roundNumber), 0);
  const last = matches.filter((m) => m.roundNumber === lastRound && m.status !== 'canceled');
  const winners = last.filter((m) => m.status === 'completed' && m.winnerTeamId !== '').map((m) => m.winnerTeamId);
  const direct = directQualifiers.filter((id) => id.trim() !== '');
  const decided = (last.length > 0 || direct.length > 0) && winners.length === last.length;
  return { decided, teamIds: [...winners, ...direct] };
}

/** "4 seções · 2 rodadas · 7 folgas · 5 jogos". */
export function qualifyPlanLabel(plan: QualifyPlan): string {
  return `${plan.sections} seções · ${plan.rounds} rodadas · ${plan.byes} folgas · ${plan.matches} jogos`;
}

/** Sem qualify a jogar: todos os inscritos cabem na principal. */
export const QUALIFY_ALL_FIT_MESSAGE = 'Há vagas para todos os inscritos.';

/** Qualify sem chave já concluído pelo "Classificar todos": não há mais o que classificar. */
export const QUALIFY_ALL_CLASSIFIED_MESSAGE = 'Todos os inscritos já foram classificados.';
