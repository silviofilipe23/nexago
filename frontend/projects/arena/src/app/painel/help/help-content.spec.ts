import { searchHelp } from '@nexago/help-docs';
import { routes } from '../../app.routes';
import { HELP_ROUTE, NAV_ITEMS } from '../ui/panel-nav.model';
import { HELP_GROUPS, HELP_SECTIONS } from './help-content';

const routePaths = routes.map((r) => `/${r.path}`);

describe('help-content (arena)', () => {
  it('ids de seção únicos e ids de tópico únicos dentro da seção', () => {
    const ids = HELP_SECTIONS.map((s) => s.id);
    expect(new Set(ids).size).toBe(ids.length);
    for (const s of HELP_SECTIONS) {
      const topicIds = s.topics.map((t) => t.id);
      expect(new Set(topicIds).size).withContext(s.id).toBe(topicIds.length);
      expect(s.topics.length).withContext(s.id).toBeGreaterThan(0);
    }
  });

  it('toda tela do menu tem documentação', () => {
    const documented = new Set(HELP_SECTIONS.map((s) => s.path));
    const missing = NAV_ITEMS.filter((i) => !documented.has(i.route));
    expect(missing.map((i) => i.label)).toEqual([]);
  });

  it('seção de tela do menu usa a mesma área de acesso do item', () => {
    for (const item of NAV_ITEMS) {
      const section = HELP_SECTIONS.find((s) => s.path === item.route);
      expect(section?.area).withContext(item.id).toBe(item.area);
    }
  });

  it('botão "Abrir tela" aponta para rota que existe', () => {
    for (const s of HELP_SECTIONS.filter((x) => x.path)) {
      expect(routePaths).withContext(s.id).toContain(s.path!);
    }
  });

  it('a própria documentação tem rota', () => {
    expect(routePaths).toContain(HELP_ROUTE);
  });

  it('todo grupo tem seção', () => {
    for (const g of HELP_GROUPS) {
      expect(HELP_SECTIONS.some((s) => s.group === g.value)).withContext(g.value).toBeTrue();
    }
  });

  it('buscas comuns acham a tela certa', () => {
    const first = (q: string) => searchHelp(HELP_SECTIONS, q)[0]?.section.id;
    expect(first('comanda')).toBe('comandas');
    expect(first('cupom')).toBe('cupons');
    expect(first('chuva')).toBe('chuva');
    expect(first('saque')).toBe('financeiro');
    expect(first('convidar membro')).toBe('equipe');
    expect(first('convidar professor')).toBe('profissionais');
  });
});
