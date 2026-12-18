import type { Route } from '@angular/router';
import { searchHelp } from '@nexago/help-docs';
import { routes } from '../../app.routes';
import type { OrganizerTournament, TournamentRole } from '../data/tournament.model';
import {
  HELP_ROUTE,
  canAccessOrganizerArea,
  categoryNav,
  globalNav,
  leagueNav,
  tournamentNav,
  type OgNavEntry,
} from '../shell/panel-nav.model';
import { CATEGORY_BASE, HELP_GROUPS, HELP_SECTIONS, LEAGUE_BASE, TOURNAMENT_BASE } from './help-content';

/** Todas as rotas da árvore, com os parâmetros (`/painel/eventos/:id/inscricoes`). */
function flatten(list: readonly Route[], prefix = ''): string[] {
  return list.flatMap((r) => {
    if (r.path === undefined || r.path === '**') return [];
    const path = [prefix, r.path].filter(Boolean).join('/');
    return [`/${path}`, ...flatten(r.children ?? [], path)];
  });
}

/** Todo item que o menu pode mostrar, em cada nível, com todas as opções ligadas. */
const ALL_MENU_ITEMS: OgNavEntry[] = [
  ...globalNav({ plans: true, financeiro: true }),
  ...leagueNav(LEAGUE_BASE),
  ...tournamentNav(TOURNAMENT_BASE, { onlyBroadcast: false, uniform: true }),
  ...categoryNav(CATEGORY_BASE, { preBracket: true, hasGroups: true }),
];

const ROUTE_PATHS = new Set(flatten(routes));

function documenting(link: string) {
  return HELP_SECTIONS.find((s) => (s.menuRoutes ?? (s.path ? [s.path] : [])).includes(link));
}

function tournament(role: TournamentRole | null): OrganizerTournament {
  return { id: 't', myRole: role } as OrganizerTournament;
}

describe('help-content (organizador)', () => {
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
    const missing = ALL_MENU_ITEMS.filter((i) => !documenting(i.link));
    expect(missing.map((i) => `${i.label} (${i.link})`)).toEqual([]);
  });

  it('seção de tela do menu usa a mesma área de acesso do item', () => {
    for (const item of ALL_MENU_ITEMS) {
      expect(documenting(item.link)?.area).withContext(item.link).toBe(item.area);
    }
  });

  it('botão "Abrir tela" e telas documentadas apontam para rotas que existem', () => {
    for (const s of HELP_SECTIONS) {
      if (s.path) expect(ROUTE_PATHS.has(s.path)).withContext(`${s.id}: ${s.path}`).toBeTrue();
      for (const r of s.menuRoutes ?? []) expect(ROUTE_PATHS.has(r)).withContext(`${s.id}: ${r}`).toBeTrue();
    }
  });

  it('tela de dentro de um evento diz onde fica', () => {
    for (const s of HELP_SECTIONS.filter((x) => x.group === 'liga' || x.group === 'torneio' || x.group === 'categoria')) {
      expect(s.where).withContext(s.id).toBeTruthy();
    }
  });

  it('a própria documentação tem rota', () => {
    expect(ROUTE_PATHS.has(HELP_ROUTE)).toBeTrue();
  });

  it('todo grupo tem seção', () => {
    for (const g of HELP_GROUPS) {
      expect(HELP_SECTIONS.some((s) => s.group === g.value)).withContext(g.value).toBeTrue();
    }
  });

  it('buscas comuns acham a tela certa', () => {
    const first = (q: string) => searchHelp(HELP_SECTIONS, q)[0]?.section.id;
    expect(first('inscrição')).toBe('inscricoes');
    expect(first('chaveamento')).toBe('chaveamento');
    expect(first('placar')).toBe('jogos');
    expect(first('saque')).toBe('financeiro');
    expect(first('telão')).toBe('telao');
    expect(first('convidar equipe')).toBe('equipe');
    expect(first('cabeça de chave')).toBe('cabecas');
  });
});

describe('canAccessOrganizerArea', () => {
  it('lista ainda desconhecida libera tudo (o menu também falha aberto)', () => {
    expect(canAccessOrganizerArea('dinheiro', 'desconhecido', [])).toBeTrue();
    expect(canAccessOrganizerArea('evento', 'desconhecido', [tournament('media')])).toBeTrue();
  });

  it('dinheiro só para dono ou gestor de algum evento', () => {
    expect(canAccessOrganizerArea('dinheiro', 'carregado', [tournament('owner')])).toBeTrue();
    expect(canAccessOrganizerArea('dinheiro', 'carregado', [tournament('manager')])).toBeTrue();
    expect(canAccessOrganizerArea('dinheiro', 'carregado', [tournament('eventAdmin')])).toBeFalse();
  });

  it('quem é só mídia não opera o evento, mas vê a transmissão', () => {
    expect(canAccessOrganizerArea('evento', 'carregado', [tournament('media')])).toBeFalse();
    expect(canAccessOrganizerArea('transmissao', 'carregado', [tournament('media')])).toBeTrue();
    expect(canAccessOrganizerArea(null, 'carregado', [tournament('media')])).toBeTrue();
  });

  it('organizador sem evento nenhum pode operar (vai criar o primeiro)', () => {
    expect(canAccessOrganizerArea('evento', 'carregado', [])).toBeTrue();
  });
});
