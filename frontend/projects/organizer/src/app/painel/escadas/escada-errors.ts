import { friendlyPrizeDrawError } from '../data/prize-draw-errors';

/** Mensagem amigável para erro da `ladderOrganizerAction`. Mesma triagem do sorteio (nunca o
 *  erro cru; frase do servidor só nos códigos em que ele escreve para o organizador), com o
 *  texto de permissão falando de ranking, não de torneio. */
export function friendlyLadderError(error: unknown, fallback?: string): string {
  const code = String((error as { code?: unknown } | null)?.code ?? '').replace(/^functions\//, '');
  if (code === 'permission-denied') return 'Só o organizador deste ranking pode fazer isso.';
  return friendlyPrizeDrawError(error, fallback);
}
