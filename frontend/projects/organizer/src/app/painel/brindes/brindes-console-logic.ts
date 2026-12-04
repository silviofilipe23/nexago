import type { DrawNextPrizeAwardStatus } from '../data/organizer-ops.service';
import type { Prize, PrizeDraw, PrizeDrawEntry } from '../data/prize-draw.model';
import { pendingAwards, remainingUnits } from '../data/prize-draw-selectors';

/** Lógica pura do console do sorteio de brindes (A3). */

const INSTAGRAM_HANDLE = /^@?([A-Za-z0-9._]{1,30})$/;

/** Link do perfil só a partir de um @ válido — nunca um href montado com texto livre. */
export function instagramProfileUrl(handle: string | null): string | null {
  const match = handle?.trim().match(INSTAGRAM_HANDLE);
  return match ? `https://www.instagram.com/${match[1]}/` : null;
}

export function pickupCodeOf(entry: PrizeDrawEntry | null, prizeId: string, awardIndex: number): string | null {
  return entry?.wins.find((w) => w.prizeId === prizeId && w.awardIndex === awardIndex)?.pickupCode || null;
}

/** Mensagem para cada resultado de `drawNextPrizeAward` que não sorteou ninguém. */
export function drawOutcomeMessage(status: DrawNextPrizeAwardStatus): string | null {
  switch (status) {
    case 'drawn':
      return null;
    case 'stale':
      return 'Esta unidade já foi sorteada em outro aparelho. A tela já mostra o resultado.';
    case 'exhausted':
      return 'Todas as unidades deste brinde já foram sorteadas.';
    case 'no_eligible':
      return 'Ninguém elegível na lista deste brinde. Quem já foi sorteado nele (ou já ganhou outro, com "um brinde por atleta") não concorre de novo.';
  }
}

/** Brindes na fila do console: só publicados, na ordem do cadastro. */
export function prizeQueue(draw: PrizeDraw | null): Prize[] {
  return (draw?.prizes ?? []).filter((p) => p.status === 'published');
}

/** Primeiro brinde que ainda pede ação: ganhador pendente ou unidade sobrando. */
export function defaultPrizeId(draw: PrizeDraw | null): string | null {
  const queue = prizeQueue(draw);
  const active = queue.find((p) => pendingAwards(p).length > 0 || remainingUnits(p) > 0);
  return (active ?? queue[0])?.id ?? null;
}

export type DrawBlock = 'not_live' | 'exhausted' | null;

/** Por que "Sortear próxima unidade" está travado (ou `null` se pode). */
export function drawBlockOf(draw: PrizeDraw, prize: Prize): DrawBlock {
  if (draw.status !== 'live') return 'not_live';
  if (remainingUnits(prize) === 0) return 'exhausted';
  return null;
}

/** "Sortear próxima unidade (2 de 3)" — a unidade que vai sair. */
export function nextUnitLabel(prize: Prize): string {
  const next = Math.min(prize.quantity, prize.quantity - remainingUnits(prize) + 1);
  return `${next} de ${prize.quantity}`;
}
