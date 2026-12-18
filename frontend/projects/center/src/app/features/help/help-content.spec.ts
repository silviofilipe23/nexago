import { routes } from '../../app.routes';
import { NAV_GROUPS } from '../../shell/nav';
import { HELP_GROUPS, HELP_SECTIONS } from './help-content';
import { searchHelp } from '@nexago/help-docs';

const centerChildPaths = (routes.find((r) => r.path === 'centro/:centerId')?.children ?? []).map((r) => r.path);

describe('help-content', () => {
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
    const documented = new Set(HELP_SECTIONS.map((s) => s.area));
    const missing = NAV_GROUPS.flatMap((g) => g.items).filter((i) => !documented.has(i.area));
    expect(missing.map((i) => i.label)).toEqual([]);
  });

  it('botão "Abrir tela" aponta para rota que existe', () => {
    for (const s of HELP_SECTIONS.filter((x) => x.path)) {
      expect(centerChildPaths).withContext(s.id).toContain(s.path);
    }
  });

  it('todo grupo tem seção', () => {
    for (const g of HELP_GROUPS) {
      expect(HELP_SECTIONS.some((s) => s.group === g.value)).withContext(g.value).toBeTrue();
    }
  });

  it('buscas comuns acham a tela certa', () => {
    const first = (q: string) => searchHelp(HELP_SECTIONS, q)[0]?.section.id;
    expect(first('lista de espera')).toBe('matriculas');
    expect(first('chamada')).toBe('agenda');
    expect(first('pix')).toBe('financeiro');
    expect(first('atestado')).toBe('pedidos');
    expect(first('convidar professor')).toBe('equipe');
  });
});
