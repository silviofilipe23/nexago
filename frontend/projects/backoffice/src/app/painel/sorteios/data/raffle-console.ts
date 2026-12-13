import {
  LOG_KIND_LABELS,
  formatDateTime,
  padLucky,
  totalWinners,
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
  /** uid → "Mariana S. · 0427" (sem número no `everyone`: só o nome). */
  athletes: ReadonlyMap<string, string>;
  /** prizeId → nome do prêmio. */
  prizes: ReadonlyMap<string, string>;
}

/** Quem é quem no registro: ganhadores e suplentes (os únicos uids que aparecem nele). */
export function logNames(raffle: Pick<Raffle, 'prizes' | 'winners' | 'alternatesList'>): LogNames {
  const athletes = new Map<string, string>();
  for (const a of [...raffle.winners, ...raffle.alternatesList]) {
    athletes.set(a.uid, a.luckyNumber === null ? a.publicName : `${a.publicName} · ${padLucky(a.luckyNumber)}`);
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

/**
 * Por que ainda não dá para sortear (`null` = pode). No `everyone` não há entradas: a lista sai na
 * hora do sorteio, e o servidor avisa se ninguém cumprir os requisitos.
 */
export function drawBlockReason(
  raffle: Pick<Raffle, 'status' | 'closesAtMs' | 'entrantCount' | 'entryMode'>,
  nowMs: number,
): string | null {
  const everyone = raffle.entryMode === 'everyone';
  const noSignup = raffle.entryMode !== 'signup';
  if (raffle.status === 'drawn') return 'Já sorteado.';
  if (raffle.status === 'cancelled') return 'Sorteio cancelado.';
  if (raffle.status === 'draft') return 'Publique o sorteio antes.';
  if (raffle.status === 'open' && (raffle.closesAtMs === null || nowMs < raffle.closesAtMs)) {
    return noSignup
      ? 'O sorteio ainda está aberto. Encerre antes de sortear.'
      : 'As inscrições ainda estão abertas. Encerre antes de sortear.';
  }
  if (raffle.entryMode === 'selected' && raffle.entrantCount === 0) return 'Nenhum atleta foi escolhido.';
  if (!everyone && raffle.entrantCount === 0) return 'Ninguém entrou neste sorteio.';
  return null;
}

/** "Concorreram 1.234 atletas" (depois do sorteio `everyone`); antes, `null`. */
export function everyoneEntrantsLine(raffle: Pick<Raffle, 'drawProof'>): string | null {
  const proof = raffle.drawProof;
  if (proof === null) return null;
  const n = proof.entrantCount;
  return `${n === 1 ? 'Concorreu' : 'Concorreram'} ${n.toLocaleString('pt-BR')} ${n === 1 ? 'atleta' : 'atletas'}.`;
}

/** Texto da confirmação de sortear, conforme a modalidade. */
export function drawDescription(
  raffle: Pick<Raffle, 'status' | 'entryMode' | 'entrantCount' | 'alternates' | 'prizes'>,
): string {
  const winners = totalWinners(raffle.prizes);
  const head = `${winners} ganhador(es) e ${raffle.alternates} suplente(s) saem agora`;
  const tail = 'Os ganhadores recebem push. Não dá para refazer.';
  if (raffle.entryMode === 'everyone') {
    const closing = raffle.status === 'open' ? 'O sorteio é encerrado e ' : '';
    return `${closing}${head}, entre todos os atletas ativos com o app instalado que cumprem os requisitos (1 chance cada). ${tail}`;
  }
  if (raffle.entryMode === 'selected') {
    const closing = raffle.status === 'open' ? 'O sorteio é encerrado e ' : '';
    return `${closing}${head}, entre os ${raffle.entrantCount.toLocaleString('pt-BR')} atletas escolhidos (1 chance cada). ${tail}`;
  }
  const closing = raffle.status === 'open' ? 'As inscrições são encerradas e ' : '';
  return `${closing}${head}, ponderados pelas chances, entre ${raffle.entrantCount.toLocaleString('pt-BR')} participantes. ${tail}`;
}
