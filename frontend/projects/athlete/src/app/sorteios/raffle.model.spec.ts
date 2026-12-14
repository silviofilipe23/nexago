import { eligibilityFrom, joinResultFrom, millisOf, raffleFromDoc } from './raffle.model';

const ts = (ms: number) => ({ toMillis: () => ms });

describe('raffle.model', () => {
  it('millisOf lê Timestamp, {seconds} e ms', () => {
    expect(millisOf(ts(1_000))).toBe(1_000);
    expect(millisOf({ seconds: 2 })).toBe(2_000);
    expect(millisOf(3_000)).toBe(3_000);
    expect(millisOf('ontem')).toBeNull();
  });

  it('raffleFromDoc lê o doc público e descarta o que não confere', () => {
    const raffle = raffleFromDoc('r7Kq2AbCdE', {
      title: ' Kit Drop Shot ',
      status: 'drawn',
      closesAt: ts(10),
      drawnAt: ts(20),
      coverUrl: '',
      prizes: [
        { id: 'p1', name: 'Raquete', quantity: 2, imageUrl: 'https://x/r.jpg' },
        { id: '', name: 'sem id' },
      ],
      requirements: [
        { id: 'r1', kind: 'sport', sports: ['beachTennis'] },
        { id: 'r2', kind: 'account_before', before: ts(5) },
        { id: 'r3', kind: 'desconhecido' },
        { id: 'r4', kind: 'gender', gender: 'F' },
      ],
      referral: { enabled: true, ticketsPerReferral: 2, maxBonusTickets: 10 },
      winners: [
        { slot: 1, prizeId: 'p1', uid: 'u2', publicName: 'Pedro A.', luckyNumber: 9, status: 'delivered' },
        { slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Mariana S.', luckyNumber: 427, status: 'pending' },
      ],
      log: [
        { index: 2, kind: 'drawn', hash: 'b', at: ts(20) },
        { index: 1, kind: 'published', hash: 'a', at: ts(1) },
        { index: 3, kind: 'estranho', hash: 'c' },
      ],
      drawProof: { entriesDigest: 'abc', entrantCount: 2, ticketCount: 3 },
    });

    expect(raffle).not.toBeNull();
    expect(raffle!.title).toBe('Kit Drop Shot');
    expect(raffle!.coverUrl).toBeNull();
    expect(raffle!.closesAtMs).toBe(10);
    expect(raffle!.prizes.map((p) => p.id)).toEqual(['p1']);
    expect(raffle!.requirements.map((r) => r.id)).toEqual(['r1', 'r2', 'r4']);
    expect(raffle!.requirements[1]!.beforeMs).toBe(5);
    expect(raffle!.requirements[2]!.gender).toBe('F');
    expect(raffle!.winners.map((w) => w.uid)).toEqual(['u1', 'u2']);
    expect(raffle!.log.map((l) => l.index)).toEqual([1, 2]);
    expect(raffle!.drawProof?.ticketCount).toBe(3);
    expect(raffle!.referral).toEqual({ enabled: true, ticketsPerReferral: 2, maxBonusTickets: 10 });
  });

  it('raffleFromDoc devolve null sem título, status ou prazo', () => {
    expect(raffleFromDoc('x', { status: 'open', closesAt: ts(1) })).toBeNull();
    expect(raffleFromDoc('x', { title: 'Oi', status: 'aberto', closesAt: ts(1) })).toBeNull();
    expect(raffleFromDoc('x', { title: 'Oi', status: 'open' })).toBeNull();
    expect(raffleFromDoc('x', null)).toBeNull();
  });

  it('eligibilityFrom e joinResultFrom leem a resposta das callables', () => {
    const entry = { uid: 'u1', refCode: 'MARI77', luckyNumber: 427, tickets: 3, referralCount: 2, createdAt: 1 };
    const eligibility = eligibilityFrom({
      checks: [
        { requirementId: 'r1', met: true, progress: '2 de 2 torneios' },
        { requirementId: 'r2', met: null, progress: null },
      ],
      eligible: true,
      entry,
    });
    expect(eligibility.checks[1]!.met).toBeNull();
    expect(eligibility.entry?.refCode).toBe('MARI77');
    expect(eligibilityFrom({ checks: [], eligible: false, entry: null }).entry).toBeNull();

    expect(joinResultFrom({ entry, alreadyJoined: true })).toEqual({
      entry: jasmine.objectContaining({ luckyNumber: 427, tickets: 3 }),
      alreadyJoined: true,
    });
    expect(() => joinResultFrom({ entry: null })).toThrow();
  });

  it('sem entryMode o sorteio é de inscrição (signup)', () => {
    const base = { title: 'Oi', status: 'open', closesAt: ts(1) };
    expect(raffleFromDoc('x', base)!.entryMode).toBe('signup');
    expect(raffleFromDoc('x', { ...base, entryMode: 'qualquer' })!.entryMode).toBe('signup');
    expect(raffleFromDoc('x', { ...base, entryMode: 'everyone' })!.entryMode).toBe('everyone');
  });

  it('reconhece a modalidade "atletas escolhidos" (selected)', () => {
    const base = { title: 'Oi', status: 'open', closesAt: ts(1) };
    expect(raffleFromDoc('x', { ...base, entryMode: 'selected' })!.entryMode).toBe('selected');
  });

  it('eligibilityFrom em selected: o escolhido traz a entrada (com número da sorte)', () => {
    const entry = { uid: 'u1', refCode: 'ESC123', luckyNumber: 12, tickets: 1 };
    const chosen = eligibilityFrom({ entryMode: 'selected', checks: [], eligible: true, participating: true, entry });
    expect(chosen.entryMode).toBe('selected');
    expect(chosen.participating).toBeTrue();
    expect(chosen.entry?.luckyNumber).toBe(12);

    const outside = eligibilityFrom({ entryMode: 'selected', checks: [], eligible: true, participating: false, entry: null });
    expect(outside.participating).toBeFalse();
    expect(outside.entry).toBeNull();

    // Sem `participating` (servidor antigo): participa quem tem entrada, como no signup.
    expect(eligibilityFrom({ entryMode: 'selected', checks: [], eligible: true, entry }).participating).toBeTrue();
  });

  it('everyone: ganhador e suplente sem número da sorte ficam com luckyNumber null', () => {
    const raffle = raffleFromDoc('x', {
      title: 'Oi',
      status: 'drawn',
      entryMode: 'everyone',
      closesAt: ts(1),
      winners: [{ slot: 0, prizeId: 'p1', uid: 'u1', publicName: 'Ana B.', luckyNumber: null }],
      alternatesList: [{ uid: 'u2', publicName: 'Bia C.', luckyNumber: null }],
      drawProof: { entriesDigest: 'abc', entrantCount: 812, ticketCount: 812 },
    })!;
    expect(raffle.winners[0]!.luckyNumber).toBeNull();
    expect(raffle.alternatesList[0]!.luckyNumber).toBeNull();
    expect(raffle.entrantCount).toBe(0);
    expect(raffle.drawProof?.entrantCount).toBe(812);
  });

  it('eligibilityFrom lê entryMode e participating (e cai no padrão do servidor antigo)', () => {
    const everyone = eligibilityFrom({
      entryMode: 'everyone',
      checks: [{ requirementId: 'app_installed', met: false, progress: null }],
      eligible: false,
      participating: false,
      entry: null,
    });
    expect(everyone.entryMode).toBe('everyone');
    expect(everyone.participating).toBeFalse();
    expect(everyone.checks[0]!.requirementId).toBe('app_installed');

    const entry = { uid: 'u1', refCode: 'MARI77', luckyNumber: 427, tickets: 1 };
    const legacy = eligibilityFrom({ checks: [], eligible: true, entry });
    expect(legacy.entryMode).toBe('signup');
    expect(legacy.participating).toBeTrue();
    expect(eligibilityFrom({ checks: [], eligible: true, entry: null }).participating).toBeFalse();
  });
});
