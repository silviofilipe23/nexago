import { raffleFromDoc, type RaffleLogEntry, type RaffleWinner } from './raffle';
import {
  drawBlockReason,
  drawDescription,
  everyoneEntrantsLine,
  logLine,
  logNames,
  skippedCount,
  winnersByPrize,
} from './raffle-console';
import { raffleErrorMessage } from './raffle-error';
import { raffleImageError, raffleImageExtension } from './raffle-image';

function winner(slot: number, prizeId: string, over: Partial<RaffleWinner> = {}): RaffleWinner {
  return {
    slot,
    prizeId,
    uid: `u${slot}`,
    publicName: `Atleta ${slot}`,
    photoUrl: null,
    luckyNumber: slot + 1,
    tickets: 1,
    status: 'pending',
    fromAlternate: false,
    reason: null,
    resolvedAtMs: null,
    ...over,
  };
}

function log(index: number, over: Partial<RaffleLogEntry>): RaffleLogEntry {
  return { index, atMs: null, kind: 'drawn', uid: null, prizeId: null, detail: null, hash: 'h', ...over };
}

const PRIZES = [
  { id: 'p1', name: 'Raquete', quantity: 1, sponsorName: null, imageUrl: null },
  { id: 'p2', name: 'Bolas', quantity: 2, sponsorName: null, imageUrl: null },
];

describe('raffle-console', () => {
  it('agrupa ganhadores por prêmio, na ordem do sorteio', () => {
    const groups = winnersByPrize({
      prizes: PRIZES,
      winners: [winner(2, 'p2'), winner(0, 'p1'), winner(1, 'p2'), winner(3, 'p2', { fromAlternate: true })],
    });
    expect(groups.map((g) => g.prize.id)).toEqual(['p1', 'p2']);
    expect(groups[0]!.winners.map((w) => w.slot)).toEqual([0]);
    expect(groups[1]!.winners.map((w) => w.slot)).toEqual([1, 2, 3]);
    expect(winnersByPrize({ prizes: PRIZES, winners: [] })[1]!.winners).toEqual([]);
  });

  it('linha do registro com nome, número e prêmio', () => {
    const names = logNames({
      prizes: PRIZES,
      winners: [winner(0, 'p1', { uid: 'ana', publicName: 'Ana P.', luckyNumber: 427 })],
      alternatesList: [],
    });
    expect(logLine(log(3, { uid: 'ana', prizeId: 'p1', detail: 'ganhador' }), names)).toBe(
      '#3 sorteado · Ana P. · 0427 · Raquete · ganhador',
    );
    expect(logLine(log(1, { kind: 'published' }), names)).toBe('#1 publicado');
    expect(logLine(log(4, { kind: 'skipped', uid: 'outro' }), names)).toBe('#4 pulado · atleta');
  });

  it('conta os pulados', () => {
    expect(skippedCount([log(1, { kind: 'skipped' }), log(2, { kind: 'drawn' }), log(3, { kind: 'skipped' })])).toBe(2);
  });

  it('diz por que não dá para sortear', () => {
    const base = { ...raffleFromDoc('x', {}), entrantCount: 10, closesAtMs: 1_000 };
    expect(drawBlockReason({ ...base, status: 'closed' }, 0)).toBeNull();
    expect(drawBlockReason({ ...base, status: 'open' }, 2_000)).toBeNull();
    expect(drawBlockReason({ ...base, status: 'open' }, 500)).toBe('As inscrições ainda estão abertas. Encerre antes de sortear.');
    expect(drawBlockReason({ ...base, status: 'closed', entrantCount: 0 }, 0)).toBe('Ninguém entrou neste sorteio.');
    expect(drawBlockReason({ ...base, status: 'drawn' }, 0)).toBe('Já sorteado.');
    expect(drawBlockReason({ ...base, status: 'draft' }, 0)).toBe('Publique o sorteio antes.');
  });
});

describe('raffle-console (todo mundo)', () => {
  const everyone = { ...raffleFromDoc('x', { entryMode: 'everyone' }), entrantCount: 0, closesAtMs: 1_000 };

  it('sem número da sorte: o registro mostra só o nome', () => {
    const names = logNames({
      prizes: PRIZES,
      winners: [winner(0, 'p1', { uid: 'ana', publicName: 'Ana P.', luckyNumber: null })],
      alternatesList: [{ uid: 'bia', publicName: 'Bia R.', photoUrl: null, luckyNumber: null, tickets: 1, promoted: false }],
    });
    expect(logLine(log(3, { uid: 'ana', prizeId: 'p1' }), names)).toBe('#3 sorteado · Ana P. · Raquete');
    expect(logLine(log(4, { uid: 'bia' }), names)).toBe('#4 sorteado · Bia R.');
  });

  it('sortear não depende de entradas; só do prazo', () => {
    expect(drawBlockReason({ ...everyone, status: 'closed' }, 0)).toBeNull();
    expect(drawBlockReason({ ...everyone, status: 'open' }, 2_000)).toBeNull();
    expect(drawBlockReason({ ...everyone, status: 'open' }, 500)).toBe('O sorteio ainda está aberto. Encerre antes de sortear.');
  });

  it('total de quem concorreu sai do comprovante', () => {
    expect(everyoneEntrantsLine({ drawProof: null })).toBeNull();
    expect(everyoneEntrantsLine({ drawProof: { entriesDigest: 'd', entrantCount: 1234, ticketCount: 1234 } })).toBe(
      'Concorreram 1.234 atletas.',
    );
    expect(everyoneEntrantsLine({ drawProof: { entriesDigest: 'd', entrantCount: 1, ticketCount: 1 } })).toBe('Concorreu 1 atleta.');
  });

  it('confirmação de sortear conforme a modalidade', () => {
    const base = { prizes: PRIZES, alternates: 2, entrantCount: 40 };
    expect(drawDescription({ ...base, status: 'closed', entryMode: 'everyone' })).toContain(
      'entre todos os atletas ativos com o app instalado que cumprem os requisitos (1 chance cada)',
    );
    expect(drawDescription({ ...base, status: 'open', entryMode: 'everyone' })).toMatch(/^O sorteio é encerrado e 3 ganhador/);
    expect(drawDescription({ ...base, status: 'closed', entryMode: 'signup' })).toContain('ponderados pelas chances, entre 40 participantes');
  });
});

describe('raffle-console (atletas escolhidos)', () => {
  const selected = { ...raffleFromDoc('x', { entryMode: 'selected' }), closesAtMs: 1_000 };

  it('sem escolhido não sorteia; aberto pede para encerrar', () => {
    expect(drawBlockReason({ ...selected, status: 'closed', entrantCount: 0 }, 2_000)).toBe('Nenhum atleta foi escolhido.');
    expect(drawBlockReason({ ...selected, status: 'closed', entrantCount: 3 }, 2_000)).toBeNull();
    expect(drawBlockReason({ ...selected, status: 'open', entrantCount: 3 }, 500)).toBe(
      'O sorteio ainda está aberto. Encerre antes de sortear.',
    );
  });

  it('confirmação fala dos escolhidos, 1 chance cada', () => {
    expect(drawDescription({ prizes: PRIZES, alternates: 1, entrantCount: 12, status: 'closed', entryMode: 'selected' })).toContain(
      'entre os 12 atletas escolhidos (1 chance cada)',
    );
  });
});

describe('raffle-error', () => {
  it('mensagem do servidor em not-found e failed-precondition', () => {
    expect(raffleErrorMessage({ code: 'functions/not-found', message: 'Sorteio não encontrado.' })).toBe('Sorteio não encontrado.');
    expect(raffleErrorMessage({ code: 'functions/failed-precondition', message: 'Encerre antes de sortear.' })).toBe(
      'Encerre antes de sortear.',
    );
  });

  it('demais códigos seguem o helper geral', () => {
    expect(raffleErrorMessage({ code: 'functions/unauthenticated', message: 'x' })).toBe(
      'Sua sessão expirou. Entre de novo para continuar.',
    );
    expect(raffleErrorMessage({})).toBe('Não foi possível concluir a operação.');
  });
});

describe('raffle-image', () => {
  it('aceita JPG/PNG/WebP abaixo de 5 MB', () => {
    expect(raffleImageError({ type: 'image/jpeg', size: 1024 })).toBeNull();
    expect(raffleImageError({ type: 'image/gif', size: 1024 })).toBe('Use JPG, PNG ou WebP.');
    expect(raffleImageError({ type: 'image/png', size: 5 * 1024 * 1024 })).toBe('A foto passa de 5 MB.');
    expect(raffleImageExtension('image/webp')).toBe('webp');
    expect(raffleImageExtension('image/jpeg')).toBe('jpg');
  });
});
