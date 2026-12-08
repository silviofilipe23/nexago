import {
  LOG_KIND_LABELS,
  formatDateTime,
  padLucky,
  type Raffle,
  type RaffleLogEntry,
  type RafflePrize,
  type RaffleWinner,
} from './raffle';

/** Ganhadores de um prêmio, na ordem do sorteio (desclassificados ficam, com o substituto depois). */
export interface PrizeWinners {
  prize: RafflePrize;
  winners: RaffleWinner[];
}

/** Ganhadores agrupados pelo prêmio, na ordem dos prêmios; prêmio sem ganhador fica com a lista vazia. */
export function winnersByPrize(raffle: Pick<Raffle, 'prizes' | 'winners'>): PrizeWinners[] {
  return raffle.prizes.map((prize) => ({
    prize,
    winners: raffle.winners.filter((w) => w.prizeId === prize.id).sort((a, b) => a.slot - b.slot),
  }));
}

/** Quantos o sorteio pulou por terem perdido um requisito automático. */
export function skippedCount(log: readonly RaffleLogEntry[]): number {
  return log.filter((e) => e.kind === 'skipped').length;
}

export interface LogNames {
  /** uid → "Mariana S. · 0427". */
  athletes: ReadonlyMap<string, string>;
  /** prizeId → nome do prêmio. */
  prizes: ReadonlyMap<string, string>;
}

/** Quem é quem no registro: ganhadores e suplentes (os únicos uids que aparecem nele). */
export function logNames(raffle: Pick<Raffle, 'prizes' | 'winners' | 'alternatesList'>): LogNames {
  const athletes = new Map<string, string>();
  for (const a of [...raffle.winners, ...raffle.alternatesList]) {
    athletes.set(a.uid, `${a.publicName} · ${padLucky(a.luckyNumber)}`);
  }
  return { athletes, prizes: new Map(raffle.prizes.map((p) => [p.id, p.name])) };
}

/** "#3 sorteado · Mariana S. · 0427 · Raquete · ganhador". */
export function logLine(entry: RaffleLogEntry, names: LogNames): string {
  const parts = [`#${entry.index} ${LOG_KIND_LABELS[entry.kind]}`];
  if (entry.uid) parts.push(names.athletes.get(entry.uid) ?? 'atleta');
  if (entry.prizeId) parts.push(names.prizes.get(entry.prizeId) ?? 'prêmio');
  if (entry.detail) parts.push(entry.detail);
  return parts.join(' · ');
}

export function logTime(entry: RaffleLogEntry): string {
  return formatDateTime(entry.atMs);
}

/** Texto do botão de sortear conforme o estado (ou por que não dá). */
export function drawBlockReason(raffle: Pick<Raffle, 'status' | 'closesAtMs' | 'entrantCount'>, nowMs: number): string | null {
  if (raffle.status === 'drawn') return 'Já sorteado.';
  if (raffle.status === 'cancelled') return 'Sorteio cancelado.';
  if (raffle.status === 'draft') return 'Publique o sorteio antes.';
  if (raffle.status === 'open' && (raffle.closesAtMs === null || nowMs < raffle.closesAtMs)) {
    return 'As inscrições ainda estão abertas. Encerre antes de sortear.';
  }
  if (raffle.entrantCount === 0) return 'Ninguém entrou neste sorteio.';
  return null;
}
