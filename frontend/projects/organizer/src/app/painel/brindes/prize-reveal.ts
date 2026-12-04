/**
 * Fase da revelação no telão de brindes. Âncora: o `drawnAt` do SERVIDOR, nunca um timer
 * local — TV e espelho do console ficam em fase sem se falar, e um F5 retoma no ponto certo
 * (mesma ideia de `painel/sorteio/draw-reveal-phase.ts`, sem acoplar ao sorteio de chaves).
 *
 * Puro: quem chama passa o `now`.
 */

/** Números da sorte girando antes do nome aparecer. */
export const PRIZE_ROLL_MS = 4000;
/** Troca do número girando — rápido o bastante para parecer roleta, lento para o relógio de 100 ms. */
export const PRIZE_ROLL_TICK_MS = 100;

export type PrizeRevealPhase = 'idle' | 'rolling' | 'revealed';

/**
 * `now` antes de `drawnAt` acontece (relógio do navegador atrasado): conta como começo
 * do giro, nunca pula a revelação.
 */
export function prizeRevealPhaseAt(drawnAt: number | null, now: number): PrizeRevealPhase {
  if (drawnAt == null) return 'idle';
  return now - drawnAt < PRIZE_ROLL_MS ? 'rolling' : 'revealed';
}

/** Progresso do giro, 0 → 1. */
export function prizeRollProgressAt(drawnAt: number | null, now: number): number {
  if (drawnAt == null) return 1;
  return Math.min(1, Math.max(0, (now - drawnAt) / PRIZE_ROLL_MS));
}

/**
 * Número "girando" mostrado durante o giro: determinístico pelo tempo, então TV e espelho
 * mostram o mesmo. Nunca é o número sorteado (o suspense é o ponto), salvo se só existe um.
 */
export function rollingLuckyNumberAt(now: number, maxNumber: number, winner: number): number {
  const max = Math.max(1, Math.floor(maxNumber));
  if (max === 1) return 1;
  const tick = Math.floor(now / PRIZE_ROLL_TICK_MS);
  const value = ((tick * 7919) % max) + 1;
  return value === winner ? (value % max) + 1 : value;
}
