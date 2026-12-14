import { PANEL_HOME, postLoginTarget } from './post-login-target';

describe('destino pós-login do organizador', () => {
  it('vai pro painel quando não há redirect', () => {
    expect(postLoginTarget(null)).toBe(PANEL_HOME);
    expect(postLoginTarget(undefined)).toBe(PANEL_HOME);
    expect(postLoginTarget('')).toBe(PANEL_HOME);
  });

  it('respeita um caminho interno, com query string', () => {
    expect(postLoginTarget('/painel/eventos')).toBe('/painel/eventos');
    expect(postLoginTarget('/painel/financeiro?aba=saques')).toBe('/painel/financeiro?aba=saques');
  });

  it('recusa destinos externos (open redirect)', () => {
    expect(postLoginTarget('//evil.com/painel')).toBe(PANEL_HOME);
    expect(postLoginTarget('https://evil.com')).toBe(PANEL_HOME);
    expect(postLoginTarget('painel')).toBe(PANEL_HOME);
  });
});
