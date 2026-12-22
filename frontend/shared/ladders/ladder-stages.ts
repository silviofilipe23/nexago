import type { LadderSummary } from './ladder.model';

/** Liga em escada: cada rodada do ranking é uma etapa da liga. */
export type LadderStageState = 'done' | 'current' | 'upcoming';

export interface LadderStageRow {
  round: number;
  /** Segunda-feira de início, `YYYY-MM-DD`. */
  startsOn: string;
  /** Último dia de jogo (domingo). */
  lastDay: string;
  state: LadderStageState;
}

export const LADDER_STAGE_LABEL: Record<LadderStageState, string> = {
  done: 'Concluída',
  current: 'Em andamento',
  upcoming: 'Programada',
};

const DAY_MS = 86_400_000;
const DAY_KEY = /^\d{4}-\d{2}-\d{2}$/;

/** Aritmética de calendário, sem fuso (meio-dia UTC). */
function addDays(key: string, days: number): string {
  return new Date(Date.parse(`${key}T12:00:00Z`) + days * DAY_MS).toISOString().slice(0, 10);
}

/** As etapas da liga: uma por rodada. Mesma conta do espelho do servidor (`ladder-league.ts`):
 *  sem fim definido, mostra a rodada atual e a próxima; encerrada, só as que aconteceram. */
export function ladderStages(ladder: LadderSummary): LadderStageRow[] {
  if (!DAY_KEY.test(ladder.firstRoundStartsOn)) return [];
  const over = ladder.status === 'closed' || ladder.status === 'cancelled';
  const total = over ? ladder.currentRound : Math.max(ladder.finalRound ?? ladder.currentRound + 1, ladder.currentRound);
  return Array.from({ length: total }, (_, i) => {
    const round = i + 1;
    const startsOn = addDays(ladder.firstRoundStartsOn, i * ladder.roundDurationDays);
    const past = round < ladder.currentRound || (round === ladder.currentRound && ladder.status !== 'running');
    return {
      round,
      startsOn,
      lastDay: addDays(startsOn, ladder.roundDurationDays - 1),
      state: past ? 'done' : round === ladder.currentRound ? 'current' : 'upcoming',
    };
  });
}

/** `01/02 – 21/02` */
export function ladderStageDates(stage: LadderStageRow): string {
  const day = (key: string) => `${key.slice(8, 10)}/${key.slice(5, 7)}`;
  return `${day(stage.startsOn)} – ${day(stage.lastDay)}`;
}
