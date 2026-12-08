import {
  chancesCell,
  contactFromEntry,
  contactFromUser,
  coverOf,
  entryFromDoc,
  filterRaffles,
  formatDate,
  formatDateTime,
  initialsOf,
  millisOf,
  padLucky,
  participantsCell,
  prizeSummary,
  publicLink,
  raffleFromDoc,
  shortHash,
  statusCounts,
  type Raffle,
  type RafflePrize,
} from './raffle';

const ts = (ms: number) => ({ toMillis: () => ms });

function prize(over: Partial<RafflePrize> = {}): RafflePrize {
  return { id: 'p1', name: 'Raquete', quantity: 1, sponsorName: null, imageUrl: null, ...over };
}

function raffle(id: string, status: Raffle['status']): Raffle {
  return { ...raffleFromDoc(id, { title: id }), status };
}

describe('raffle (leitura e apresentação)', () => {
  it('converte o doc do Firestore: Timestamps viram ms e listas ganham padrão', () => {
    const r = raffleFromDoc('abcDEF1234', {
      title: 'Kit verão',
      status: 'open',
      closesAt: ts(1_000),
      drawAt: null,
      prizes: [{ id: 'p1', name: 'Bola', quantity: 2, sponsorName: 'Mikasa', imageUrl: 'https://x/y.jpg' }],
      requirements: [{ id: 'r1', kind: 'account_before', before: ts(5_000) }],
      referral: { enabled: true, ticketsPerReferral: 2, maxBonusTickets: 8 },
      winners: [{ slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Mariana S.', status: 'delivered', resolvedAt: ts(9) }],
      log: [{ index: 1, at: ts(7), kind: 'published', hash: 'h' }],
      entrantCount: 3,
    });
    expect(r.closesAtMs).toBe(1_000);
    expect(r.drawAtMs).toBeNull();
    expect(r.prizes[0]).toEqual({ id: 'p1', name: 'Bola', quantity: 2, sponsorName: 'Mikasa', imageUrl: 'https://x/y.jpg' });
    expect(r.requirements[0]!.beforeMs).toBe(5_000);
    expect(r.referral).toEqual({ enabled: true, ticketsPerReferral: 2, maxBonusTickets: 8 });
    expect(r.winners[0]!.status).toBe('delivered');
    expect(r.winners[0]!.resolvedAtMs).toBe(9);
    expect(r.log[0]!.atMs).toBe(7);
    expect(r.alternatesList).toEqual([]);
    expect(r.drawProof).toBeNull();
    expect(r.entrantCount).toBe(3);
  });

  it('status desconhecido vira rascunho e indicação ausente vem desligada', () => {
    const r = raffleFromDoc('x', { status: 'weird' });
    expect(r.status).toBe('draft');
    expect(r.referral.enabled).toBeFalse();
  });

  it('entrada sem nome completo usa o nome público', () => {
    const e = entryFromDoc('u1', { publicName: 'Ana P.', luckyNumber: 12, tickets: 3, instagramHandle: '@ana' });
    expect(e.uid).toBe('u1');
    expect(e.displayName).toBe('Ana P.');
    expect(e.tickets).toBe(3);
    expect(e.instagramHandle).toBe('@ana');
  });

  it('millisOf aceita Timestamp, número e Date', () => {
    expect(millisOf(ts(42))).toBe(42);
    expect(millisOf(42)).toBe(42);
    expect(millisOf(new Date(42))).toBe(42);
    expect(millisOf('42')).toBeNull();
  });

  it('número da sorte tem 4 dígitos', () => {
    expect(padLucky(7)).toBe('0007');
    expect(padLucky(427)).toBe('0427');
    expect(padLucky(12345)).toBe('12345');
  });

  it('resumo dos prêmios: um item mostra a quantidade; vários, itens e ganhadores', () => {
    expect(prizeSummary([])).toBe('Sem prêmio');
    expect(prizeSummary([prize({ quantity: 2, name: 'Bola' })])).toBe('2 × Bola');
    expect(prizeSummary([prize(), prize({ id: 'p2', quantity: 3 })])).toBe('2 itens · 4 ganhadores');
  });

  it('sem capa usa a foto do primeiro prêmio que tiver uma', () => {
    const prizes = [prize(), prize({ id: 'p2', imageUrl: 'https://a/2.jpg' }), prize({ id: 'p3', imageUrl: 'https://a/3.jpg' })];
    expect(coverOf({ coverUrl: null, prizes })).toBe('https://a/2.jpg');
    expect(coverOf({ coverUrl: 'https://a/capa.jpg', prizes })).toBe('https://a/capa.jpg');
    expect(coverOf({ coverUrl: null, prizes: [prize()] })).toBeNull();
  });

  it('conta e filtra por situação', () => {
    const list = [raffle('a', 'draft'), raffle('b', 'open'), raffle('c', 'open'), raffle('d', 'drawn')];
    const counts = statusCounts(list);
    expect(counts.all).toBe(4);
    expect(counts.open).toBe(2);
    expect(counts.cancelled).toBe(0);
    expect(filterRaffles(list, 'open').map((r) => r.id)).toEqual(['b', 'c']);
    expect(filterRaffles(list, 'all').length).toBe(4);
  });

  it('datas no horário de Brasília', () => {
    const ms = Date.UTC(2026, 11, 21, 2, 59); // 20/12 23:59 em Brasília (UTC−3)
    expect(formatDateTime(ms)).toBe('20/12/2026 · 23:59');
    expect(formatDate(ms)).toBe('20/12/2026');
    expect(formatDateTime(null)).toBe('—');
  });

  it('link público, iniciais e hash curto', () => {
    expect(publicLink('r7Kq2AbCdE')).toBe('https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE');
    expect(initialsOf('Mariana S.')).toBe('MS');
    expect(initialsOf('Pedro')).toBe('P');
    expect(shortHash('8f3a1234567890c21e')).toBe('8f3a…c21e');
  });
});

describe('raffle (modalidade todo mundo)', () => {
  it('lê a modalidade; ausente ou desconhecida = inscrição', () => {
    expect(raffleFromDoc('x', {}).entryMode).toBe('signup');
    expect(raffleFromDoc('x', { entryMode: 'weird' }).entryMode).toBe('signup');
    expect(raffleFromDoc('x', { entryMode: 'everyone' }).entryMode).toBe('everyone');
  });

  it('ganhador e suplente sem número da sorte ficam com null (não 0)', () => {
    const r = raffleFromDoc('x', {
      winners: [{ slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Ana P.', luckyNumber: null }],
      alternatesList: [{ uid: 'u2', publicName: 'Bia R.' }],
    });
    expect(r.winners[0]!.luckyNumber).toBeNull();
    expect(r.alternatesList[0]!.luckyNumber).toBeNull();
    expect(raffleFromDoc('x', { winners: [{ luckyNumber: 7 }] }).winners[0]!.luckyNumber).toBe(7);
  });

  it('número da sorte nulo não vira "0000"', () => {
    expect(padLucky(null)).toBe('');
    expect(padLucky(42)).toBe('0042');
  });

  it('colunas de participantes e chances na lista', () => {
    const signup = { ...raffleFromDoc('a', {}), status: 'open' as const, entrantCount: 1200, ticketCount: 1500 };
    expect(participantsCell(signup)).toBe('1.200');
    expect(chancesCell(signup)).toBe('1.500');
    expect(participantsCell({ ...signup, status: 'draft' })).toBe('—');

    const everyone = { ...signup, entryMode: 'everyone' as const, entrantCount: 0, ticketCount: 0 };
    expect(participantsCell(everyone)).toBe('Todos');
    expect(chancesCell(everyone)).toBe('Todos');
    expect(participantsCell({ ...everyone, status: 'draft' })).toBe('—');
    const drawn = { ...everyone, status: 'drawn' as const, drawProof: { entriesDigest: 'd', entrantCount: 812, ticketCount: 812 } };
    expect(participantsCell(drawn)).toBe('812');
    expect(chancesCell(drawn)).toBe('812');
  });

  it('contato: da entrada (sem telefone) ou de users/{uid}', () => {
    const entry = entryFromDoc('u1', { displayName: 'Ana Paula', publicName: 'Ana P.', instagramHandle: '@ana' });
    expect(contactFromEntry(entry)).toEqual({ displayName: 'Ana Paula', instagramHandle: '@ana', phone: null });
    expect(contactFromUser({ fullName: ' Bia Rocha ', phone: '62999990000', instagramHandle: '@bia' })).toEqual({
      displayName: 'Bia Rocha',
      instagramHandle: '@bia',
      phone: '62999990000',
    });
    expect(contactFromUser({ displayName: 'Caio', whatsapp: '62988887777', phone: 'x' }).phone).toBe('62988887777');
    expect(contactFromUser({})).toEqual({ displayName: 'Atleta', instagramHandle: null, phone: null });
  });
});
