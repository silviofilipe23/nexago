import { friendlyPrizeDrawError } from './prize-draw-errors';

describe('friendlyPrizeDrawError', () => {
  it('callable não deployada ("NOT FOUND") vira mensagem genérica', () => {
    const msg = friendlyPrizeDrawError({ code: 'functions/not-found', message: 'NOT FOUND' });
    expect(msg).not.toContain('NOT FOUND');
    expect(msg).toContain('Não foi possível');
  });

  it('erro interno nunca aparece cru', () => {
    expect(friendlyPrizeDrawError({ code: 'functions/internal', message: 'INTERNAL' }, 'X')).toBe('X');
  });

  it('mensagem do servidor em precondição passa adiante', () => {
    expect(
      friendlyPrizeDrawError({ code: 'functions/failed-precondition', message: 'O sorteio já começou.' }),
    ).toBe('O sorteio já começou.');
  });

  it('precondição com código cru não passa', () => {
    expect(friendlyPrizeDrawError({ code: 'functions/failed-precondition', message: 'FAILED_PRECONDITION' }, 'X')).toBe('X');
  });

  it('permissão e rede têm texto próprio', () => {
    expect(friendlyPrizeDrawError({ code: 'functions/permission-denied' })).toContain('permissão');
    expect(friendlyPrizeDrawError(new Error('Failed to fetch'))).toContain('conexão');
    expect(friendlyPrizeDrawError(null, 'X')).toBe('X');
  });
});
