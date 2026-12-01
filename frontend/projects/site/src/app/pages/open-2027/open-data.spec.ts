import {
  ATTRACTIONS,
  CATEGORIES,
  JERSEY_NAME_MAX,
  SCHEDULE,
  SECOND_BATCH_STARTS_AT,
  SIGNUP_CLOSES_AT,
  SIGNUP_OPENS_AT,
  countdownTarget,
  countdownTo,
  jerseyName,
  jerseyNumber,
  signupPhase,
} from './open-data';

describe('countdownTo', () => {
  it('quebra o tempo que falta em dias, horas, minutos e segundos', () => {
    const now = new Date('2027-01-08T20:58:57-03:00');

    expect(countdownTo(SIGNUP_OPENS_AT, now)).toEqual({ days: 2, hours: 3, minutes: 1, seconds: 3 });
  });

  it('zera depois que a data passa, sem ficar negativo', () => {
    const now = new Date('2027-01-12T00:00:00-03:00');

    expect(countdownTo(SIGNUP_OPENS_AT, now)).toEqual({ days: 0, hours: 0, minutes: 0, seconds: 0 });
  });
});

describe('signupPhase', () => {
  it('fica em pré-lançamento até a abertura', () => {
    expect(signupPhase(new Date('2026-12-01T12:00:00-03:00'))).toBe('before');
    expect(signupPhase(new Date('2027-01-10T23:59:59-03:00'))).toBe('before');
  });

  it('troca de lote na virada de cada data', () => {
    expect(signupPhase(SIGNUP_OPENS_AT)).toBe('first-batch');
    expect(signupPhase(new Date('2027-02-07T23:59:59-03:00'))).toBe('first-batch');
    expect(signupPhase(SECOND_BATCH_STARTS_AT)).toBe('second-batch');
    expect(signupPhase(new Date('2027-02-28T23:59:59-03:00'))).toBe('second-batch');
  });

  it('fecha no fim do dia 28/02', () => {
    expect(signupPhase(SIGNUP_CLOSES_AT)).toBe('closed');
  });
});

describe('countdownTarget', () => {
  it('conta para o próximo marco de cada fase', () => {
    expect(countdownTarget('before').target).toBe(SIGNUP_OPENS_AT);
    expect(countdownTarget('first-batch').target).toBe(SECOND_BATCH_STARTS_AT);
    expect(countdownTarget('second-batch').target).toBe(SIGNUP_CLOSES_AT);
    expect(countdownTarget('closed').label).toContain('saque');
  });
});

describe('jerseyName', () => {
  it('sobe para caixa alta e mantém acentos', () => {
    expect(jerseyName('joão')).toBe('JOÃO');
  });

  it('tira números e símbolos e corta no tamanho da regata', () => {
    expect(jerseyName('ana_2!')).toBe('ANA');
    expect(jerseyName('maria fernanda souza').length).toBe(JERSEY_NAME_MAX);
  });

  it('junta espaços repetidos e não começa com espaço', () => {
    expect(jerseyName('  ju   lima')).toBe('JU LIMA');
  });
});

describe('jerseyNumber', () => {
  it('aceita só dois dígitos', () => {
    expect(jerseyNumber('a1b23')).toBe('12');
    expect(jerseyNumber('')).toBe('');
  });
});

describe('conteúdo do torneio', () => {
  it('tem as quatro categorias, com prêmio em dinheiro só nos Open', () => {
    expect(CATEGORIES.length).toBe(4);
    for (const category of CATEGORIES) {
      expect(category.prize.includes('R$')).toBe(category.open);
    }
  });

  it('tem uma final por categoria na grade', () => {
    expect(SCHEDULE.filter((moment) => moment.final).length).toBe(CATEGORIES.length);
  });

  it('não repete arte entre as atrações', () => {
    expect(new Set(ATTRACTIONS.map((attraction) => attraction.art)).size).toBe(ATTRACTIONS.length);
  });
});
