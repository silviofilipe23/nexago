import {
  birthdayErrorMessage,
  budgetBar,
  centsFromReais,
  configProblems,
  dayLabel,
  daysFromText,
  expiresLabel,
  previewText,
  rate,
  sameConfig,
  type BirthdayGiftConfig,
} from './birthday-gifts';

const CONFIG: BirthdayGiftConfig = {
  enabled: true,
  audience: { activeWithinDays: 90, minAccountAgeDays: 30, requireApp: false },
  gift: { type: 'store_coupon', percent: 15, minOrderCents: 8000, validityDays: 30 },
  message: {
    title: 'Parabéns, [primeiro nome]!',
    body: 'Seu presente de aniversário chegou: [brinde]. Vale até [validade].',
    greetingBody: 'Feliz aniversário!',
  },
  reminder: true,
  budget: { monthlyCapCents: 120000, onCap: 'greeting' },
};

describe('brindes de aniversário (dados)', () => {
  it('reais digitados viram centavos; vazio = sem valor; lixo = inválido', () => {
    expect(centsFromReais('1.200')).toBe(120000);
    expect(centsFromReais('80,50')).toBe(8050);
    expect(centsFromReais('')).toBeNull();
    expect(centsFromReais('abc')).toBeNaN();
  });

  it('dias: vazio desliga o filtro', () => {
    expect(daysFromText('')).toBeNull();
    expect(daysFromText('90')).toBe(90);
    expect(daysFromText('-3')).toBeNaN();
  });

  it('aponta os campos inválidos como o servidor', () => {
    expect(configProblems(CONFIG)).toEqual([]);
    const bad = {
      ...CONFIG,
      gift: { ...CONFIG.gift, percent: 70 },
      message: { ...CONFIG.message, title: '  ' },
      budget: { ...CONFIG.budget, monthlyCapCents: Number.NaN },
    };
    expect(configProblems(bad)).toEqual(['gift.percent', 'message.title', 'budget.monthlyCapCents']);
  });

  it('prévia com o brinde e a validade do dia; sem brinde usa o texto de parabéns', () => {
    expect(previewText(CONFIG, 'Marina', '2026-12-10')).toEqual({
      title: 'Parabéns, Marina!',
      body: 'Seu presente de aniversário chegou: 15% na Loja nexaGO. Vale até 08/01.',
    });
    const none = { ...CONFIG, gift: { ...CONFIG.gift, type: 'none' as const } };
    expect(previewText(none, 'Marina', '2026-12-10').body).toBe('Feliz aniversário!');
    expect(expiresLabel('2026-12-10', 7)).toBe('16/12');
  });

  it('rótulo do dia: hoje, amanhã, depois o dia da semana', () => {
    expect(dayLabel('2026-12-10', '2026-12-10')).toBe('Hoje');
    expect(dayLabel('2026-12-11', '2026-12-10')).toBe('Amanhã');
    expect(dayLabel('2026-12-12', '2026-12-10')).toBe('sáb 12/12');
  });

  it('barra do custo: gasto e previsão em % do teto, presa em 100', () => {
    expect(budgetBar({ spentCents: 30000, capCents: 120000, forecastCents: 240000 })).toEqual({
      spentPct: 25,
      forecastPct: 100,
    });
    expect(budgetBar({ spentCents: 30000, capCents: null, forecastCents: null })).toEqual({
      spentPct: 0,
      forecastPct: 0,
    });
  });

  it('taxa com base zero vira traço', () => {
    expect(rate(1, 4)).toBe('25%');
    expect(rate(0, 0)).toBe('—');
  });

  it('detecta edição não salva', () => {
    expect(sameConfig(CONFIG, { ...CONFIG })).toBeTrue();
    expect(sameConfig(CONFIG, { ...CONFIG, reminder: false })).toBeFalse();
  });

  it('erro: mensagem do servidor quando ela orienta; NOT FOUND cru = função não publicada', () => {
    expect(birthdayErrorMessage({ code: 'functions/aborted', message: 'Recarregue a página.' })).toBe(
      'Recarregue a página.',
    );
    expect(birthdayErrorMessage({ code: 'functions/not-found', message: 'NOT FOUND' })).toBe(
      'Função não publicada neste ambiente.',
    );
  });
});
