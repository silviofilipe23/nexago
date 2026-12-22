import type { Route } from '@angular/router';
import { routes } from './app.routes';

/** Acha uma rota descendo por `path` exatos, ex.: `['painel', 'eventos/:id', 'telao']`. */
function findRoute(list: readonly Route[], segments: readonly string[]): Route | null {
  let current: readonly Route[] = list;
  let found: Route | null = null;
  for (const segment of segments) {
    found = current.find((r) => r.path === segment) ?? null;
    if (!found) return null;
    current = found.children ?? [];
  }
  return found;
}

describe('app.routes', () => {
  it('rotas do torneio passam pelo guard da mídia', () => {
    const torneio = findRoute(routes, ['painel', 'eventos/:id']);
    expect(torneio?.canActivateChild?.length ?? 0).toBeGreaterThan(0);
  });

  it('serve a tela Transmissão como aba do torneio', () => {
    expect(findRoute(routes, ['painel', 'eventos/:id', 'transmissao'])).not.toBeNull();
  });

  it('serve a transmissão pública sem guard, no modo que segue o painel', () => {
    const rota = findRoute(routes, ['transmissao/:tournamentId']);
    expect(rota).not.toBeNull();
    expect(rota?.canActivate ?? []).toEqual([]);
    expect(rota?.data?.['transmissao']).toBeTrue();
  });

  it('serve o telão como aba do torneio', () => {
    expect(findRoute(routes, ['painel', 'eventos/:id', 'telao'])).not.toBeNull();
  });

  it('serve as três telas do Destaque, todas atrás da guarda da votação', () => {
    for (const path of ['destaque', 'destaque/configurar', 'destaque/:categoryId']) {
      const rota = findRoute(routes, ['painel', 'eventos/:id', path]);
      expect(rota).withContext(path).not.toBeNull();
      expect(rota?.canActivate?.length ?? 0).withContext(path).toBeGreaterThan(0);
    }
  });

  it('declara destaque/configurar antes de destaque/:categoryId', () => {
    const filhos = findRoute(routes, ['painel', 'eventos/:id'])?.children?.map((r) => r.path) ?? [];
    expect(filhos.indexOf('destaque/configurar')).toBeGreaterThan(-1);
    expect(filhos.indexOf('destaque/configurar')).toBeLessThan(filhos.indexOf('destaque/:categoryId'));
  });

  it('serve as avaliações como aba do torneio', () => {
    expect(findRoute(routes, ['painel', 'eventos/:id', 'avaliacoes'])).not.toBeNull();
  });

  it('serve o Ranking Escada no nível global do painel: criar, lista, ranking e grupo da rodada', () => {
    expect(findRoute(routes, ['painel', 'nova-escada'])).not.toBeNull();
    expect(findRoute(routes, ['painel', 'escadas'])).not.toBeNull();
    expect(findRoute(routes, ['painel', 'escadas/:ladderId'])).not.toBeNull();
    expect(findRoute(routes, ['painel', 'escadas/:ladderId/grupos/:groupId'])).not.toBeNull();
  });

  it('serve a reputação no nível global do painel', () => {
    expect(findRoute(routes, ['painel', 'reputacao'])).not.toBeNull();
  });

  it('manda o link antigo do telão global pra lista de eventos', () => {
    expect(findRoute(routes, ['painel', 'telao'])?.redirectTo).toBe('eventos');
  });

  it('expõe a página pública do torneio sem guard', () => {
    const publica = findRoute(routes, ['t/:tournamentId']);
    expect(publica).not.toBeNull();
    expect(publica?.canActivate ?? []).toEqual([]);
  });

  it('abre a TV do telão sem login — é o link que vai pra smart TV da arena', () => {
    const tv = findRoute(routes, ['telao/:tournamentId']);
    expect(tv).not.toBeNull();
    expect(tv?.canActivate ?? []).toEqual([]);
  });

  it('mantém a CONFIGURAÇÃO do telão dentro do painel, que é guardado', () => {
    // O que é público é a exibição. Escolher quadras, ligar "em chamas" e
    // publicar a chamada continua sendo do organizador.
    expect(findRoute(routes, ['painel', 'eventos/:id', 'telao'])).not.toBeNull();
    expect((findRoute(routes, ['painel'])?.canActivate ?? []).length).toBe(2);
  });

  it('serve o Sorteio de brindes e o console como abas do torneio', () => {
    expect(findRoute(routes, ['painel', 'eventos/:id', 'brindes', ''])).not.toBeNull();
    expect(findRoute(routes, ['painel', 'eventos/:id', 'brindes', 'console'])).not.toBeNull();
  });

  it('abre o telão e o comprovante dos brindes sem login', () => {
    for (const path of ['brindes/:tournamentId', 'brindes/:tournamentId/comprovante']) {
      const rota = findRoute(routes, [path]);
      expect(rota).not.toBeNull();
      expect(rota?.canActivate ?? []).toEqual([]);
    }
  });
});
