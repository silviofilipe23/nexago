import { raffleFromDoc, type Raffle } from './raffle';
import {
  emptyRaffleForm,
  endOfDayMs,
  formFromRaffle,
  formSnapshot,
  fromDateTimeInput,
  newPrize,
  newRequirement,
  normalizeHandle,
  prizeListLocked,
  raffleFormPayload,
  rulesLocked,
  toDateInput,
  toDateTimeInput,
  toggleAutoRequirement,
  validateRaffleForm,
  type RaffleForm,
  type RequirementForm,
} from './raffle-form';

let n = 0;
const key = (): string => `k${++n}`;
const NOW = new Date(2026, 11, 8, 10, 0).getTime();
const FUTURE = '2026-12-20T23:59';

function form(over: Partial<RaffleForm> = {}): RaffleForm {
  return {
    ...emptyRaffleForm(NOW, key),
    title: 'Kit verão',
    closesAt: FUTURE,
    prizes: [{ ...newPrize(key()), name: 'Raquete' }],
    requirements: [],
    ...over,
  };
}

function req(kind: RequirementForm['kind'], over: Partial<RequirementForm> = {}): RequirementForm {
  return { ...newRequirement(kind, key()), ...over };
}

function savedRaffle(over: Partial<Raffle> = {}): Raffle {
  return {
    ...raffleFromDoc('abcDEF1234', {}),
    status: 'open',
    closesAtMs: fromDateTimeInput(FUTURE),
    prizes: [{ id: 'p1', name: 'Raquete', quantity: 2, sponsorName: null, imageUrl: null }],
    requirements: [
      {
        id: 'r1',
        kind: 'follow',
        sports: null,
        state: null,
        city: null,
        min: null,
        beforeMs: null,
        handle: '@nexago.app',
        url: null,
        text: null,
      },
    ],
    referral: { enabled: true, ticketsPerReferral: 2, maxBonusTickets: 10 },
    alternates: 3,
    entrantCount: 5,
    ...over,
  };
}

describe('raffle-form', () => {
  describe('datas', () => {
    it('datetime-local vai e volta sem perder o minuto', () => {
      const ms = fromDateTimeInput('2026-12-20T23:59');
      expect(ms).toBe(new Date(2026, 11, 20, 23, 59).getTime());
      expect(toDateTimeInput(ms)).toBe('2026-12-20T23:59');
      expect(fromDateTimeInput('')).toBeNull();
      expect(toDateTimeInput(null)).toBe('');
    });

    it('"conta criada até" vale até o fim do dia', () => {
      const ms = endOfDayMs('2026-12-01')!;
      expect(ms).toBe(new Date(2026, 11, 1, 23, 59, 59, 999).getTime());
      expect(toDateInput(ms)).toBe('2026-12-01');
      expect(endOfDayMs('01/12/2026')).toBeNull();
    });
  });

  it('normaliza o @ como o servidor grava', () => {
    expect(normalizeHandle(' @DropShot ')).toBe('@dropshot');
    expect(normalizeHandle('nexago.app')).toBe('@nexago.app');
    expect(normalizeHandle('  ')).toBe('');
  });

  it('sorteio novo: um prêmio, cadastro completo e inscrições até 23:59 daqui a 14 dias', () => {
    const f = emptyRaffleForm(NOW, key);
    expect(f.prizes.length).toBe(1);
    expect(f.requirements.map((r) => r.kind)).toEqual(['profile_complete']);
    expect(f.closesAt).toBe('2026-12-22T23:59');
    expect(f.referral.enabled).toBeFalse();
  });

  it('liga e desliga automáticos mantendo a ordem do contrato, declarados no fim', () => {
    let list: RequirementForm[] = [req('follow'), req('profile_complete')];
    list = toggleAutoRequirement(list, 'sport', true, key());
    expect(list.map((r) => r.kind)).toEqual(['profile_complete', 'sport', 'follow']);
    list = toggleAutoRequirement(list, 'profile_complete', false, key());
    expect(list.map((r) => r.kind)).toEqual(['sport', 'follow']);
  });

  describe('payload do upsertRaffle', () => {
    it('manda só os campos de cada tipo, sem id no que ainda não foi salvo', () => {
      const payload = raffleFormPayload(
        form({
          title: '  Kit verão  ',
          drawAt: '2026-12-21T20:00',
          prizes: [
            { ...newPrize(key()), id: 'p1', name: ' Raquete ', quantity: 2, sponsorName: ' Drop Shot ', imageUrl: 'https://a/1.jpg' },
            { ...newPrize(key()), name: 'Bola', sponsorName: '  ' },
          ],
          requirements: [
            req('follow', { handle: 'DropShotBrasil', text: ' nos stories ' }),
            req('sport', { id: 'r1', sports: ['beachTennis'] }),
            req('location', { state: 'go', city: '' }),
            req('min_tournaments', { min: 2 }),
            req('account_before', { before: '2026-12-01' }),
            req('comment', { url: ' https://instagram.com/p/1 ' }),
            req('custom', { text: ' Usar #nexago ' }),
          ],
          referral: { enabled: true, ticketsPerReferral: 2, maxBonusTickets: 8 },
          alternates: 3,
        }),
        null,
        null,
      );
      expect(payload.raffleId).toBeUndefined();
      expect(payload.title).toBe('Kit verão');
      expect(payload.closesAt).toBe(new Date(2026, 11, 20, 23, 59).getTime());
      expect(payload.drawAt).toBe(new Date(2026, 11, 21, 20, 0).getTime());
      expect(payload.prizes).toEqual([
        { id: 'p1', name: 'Raquete', quantity: 2, sponsorName: 'Drop Shot', imageUrl: 'https://a/1.jpg' },
        { name: 'Bola', quantity: 1, sponsorName: null, imageUrl: null },
      ]);
      expect(payload.requirements).toEqual([
        { id: 'r1', kind: 'sport', sports: ['beachTennis'] },
        { kind: 'location', state: 'GO', city: null },
        { kind: 'min_tournaments', min: 2 },
        { kind: 'account_before', beforeMs: new Date(2026, 11, 1, 23, 59, 59, 999).getTime() },
        { kind: 'follow', handle: '@dropshotbrasil', text: 'nos stories' },
        { kind: 'comment', url: 'https://instagram.com/p/1' },
        { kind: 'custom', text: 'Usar #nexago' },
      ]);
      expect(payload.referral).toEqual({ enabled: true, ticketsPerReferral: 2, maxBonusTickets: 8 });
      expect(payload.alternates).toBe(3);
    });

    it('indicação desligada vai com os valores padrão do servidor', () => {
      const payload = raffleFormPayload(
        form({ referral: { enabled: false, ticketsPerReferral: 4, maxBonusTickets: 30 } }),
        'abcDEF1234',
        null,
      );
      expect(payload.raffleId).toBe('abcDEF1234');
      expect(payload.referral).toEqual({ enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10 });
    });

    it('regras travadas: requisitos, indicação e suplentes vão como estão gravados', () => {
      const saved = savedRaffle();
      const edited = {
        ...formFromRaffle(saved, key),
        requirements: [req('custom', { text: 'mudou' })],
        referral: { enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10 },
        alternates: 0,
        title: 'Título novo',
      };
      const payload = raffleFormPayload(edited, saved.id, saved);
      expect(payload.title).toBe('Título novo');
      expect(payload.requirements).toEqual([{ id: 'r1', kind: 'follow', handle: '@nexago.app' }]);
      expect(payload.referral).toEqual(saved.referral);
      expect(payload.alternates).toBe(3);
    });

    it('o form lido do doc reenviado sem mudança devolve os mesmos prêmios e requisitos', () => {
      const saved = savedRaffle({ status: 'draft', entrantCount: 0 });
      const payload = raffleFormPayload(formFromRaffle(saved, key), saved.id, saved);
      expect(payload.prizes).toEqual([{ id: 'p1', name: 'Raquete', quantity: 2, sponsorName: null, imageUrl: null }]);
      expect(payload.requirements).toEqual([{ id: 'r1', kind: 'follow', handle: '@nexago.app' }]);
    });
  });

  it('alteração não salva ignora as chaves locais', () => {
    const saved = savedRaffle();
    expect(formSnapshot(formFromRaffle(saved, key))).toBe(formSnapshot(formFromRaffle(saved, key)));
  });

  it('travas: regras com participante; lista de prêmios fora do rascunho', () => {
    expect(rulesLocked(null)).toBeFalse();
    expect(rulesLocked({ status: 'open', entrantCount: 0 })).toBeFalse();
    expect(rulesLocked({ status: 'open', entrantCount: 1 })).toBeTrue();
    expect(prizeListLocked({ status: 'draft' })).toBeFalse();
    expect(prizeListLocked({ status: 'open' })).toBeTrue();
  });

  describe('validação', () => {
    it('form completo passa', () => {
      expect(validateRaffleForm(form(), NOW, null)).toEqual([]);
    });

    it('título curto, prazo no passado e sorteio antes do fim', () => {
      const errors = validateRaffleForm(form({ title: 'ab', closesAt: '2026-12-01T10:00', drawAt: '2026-11-30T10:00' }), NOW, null);
      expect(errors).toContain('O título precisa ter pelo menos 3 caracteres.');
      expect(errors).toContain('O fim das inscrições precisa ser no futuro.');
      expect(errors).toContain('O sorteio precisa ser depois do fim das inscrições.');
    });

    it('prêmio sem nome e quantidade fora da faixa', () => {
      const errors = validateRaffleForm(form({ prizes: [{ ...newPrize(key()), quantity: 21 }] }), NOW, null);
      expect(errors).toContain('Prêmio 1: informe o nome.');
      expect(errors).toContain('Prêmio 1: quantidade de 1 a 20.');
    });

    it('requisitos incompletos', () => {
      const errors = validateRaffleForm(
        form({
          requirements: [
            req('sport'),
            req('location'),
            req('account_before'),
            req('follow', { handle: 'https://instagram.com/x' }),
            req('comment', { url: 'http://x' }),
            req('custom'),
          ],
        }),
        NOW,
        null,
      );
      expect(errors).toEqual([
        'Escolha ao menos um esporte no requisito de esporte.',
        'Escolha a UF no requisito de cidade.',
        'Informe a data limite de criação da conta.',
        'Informe o @ do perfil do Instagram (sem link).',
        'O link do post para comentar precisa começar com https://.',
        'O requisito de texto livre precisa de texto.',
      ]);
    });

    it('aberto: prazo só estende e quantidade só aumenta; regras travadas não são checadas', () => {
      const saved = savedRaffle();
      const f = {
        ...formFromRaffle(saved, key),
        closesAt: '2026-12-19T10:00',
        alternates: 99,
      };
      f.prizes = [{ ...f.prizes[0]!, quantity: 1 }];
      const errors = validateRaffleForm(f, NOW, saved);
      expect(errors).toContain('Com o sorteio aberto o prazo de inscrição só pode ser estendido.');
      expect(errors).toContain('Prêmio 1: com o sorteio aberto a quantidade só pode aumentar (era 2).');
      expect(errors.some((e) => e.startsWith('Suplentes'))).toBeFalse();
    });

    it('indicação ligada confere as faixas', () => {
      const errors = validateRaffleForm(
        form({ referral: { enabled: true, ticketsPerReferral: 6, maxBonusTickets: 0 } }),
        NOW,
        null,
      );
      expect(errors).toContain('Chances por amigo: de 1 a 5.');
      expect(errors).toContain('Teto de chances extras: de 1 a 50.');
    });
  });
});
