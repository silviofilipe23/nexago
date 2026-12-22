import { categoryNav, tournamentNav } from './panel-nav.model';
import { canUseVotingArea } from '../data/media-access';

const BASE = '/painel/eventos/t1';
const labels = (opts: Parameters<typeof tournamentNav>[1]) => tournamentNav(BASE, opts).map((e) => e.label);

describe('tournamentNav · Destaque', () => {
  it('sem `voting` o menu não tem Destaque', () => {
    expect(labels({ onlyBroadcast: false, uniform: false })).not.toContain('Destaque');
  });

  it('com `voting` o Destaque vem logo depois do Telão', () => {
    const list = labels({ onlyBroadcast: false, uniform: false, voting: true });
    expect(list[list.indexOf('Telão') + 1]).toBe('Destaque');
    const item = tournamentNav(BASE, { onlyBroadcast: false, uniform: false, voting: true }).find((e) => e.label === 'Destaque')!;
    expect(item.link).toBe(`${BASE}/destaque`);
    expect(item.icon).toBe('star');
    expect(item.area).toBe('evento');
  });

  it('Mídia continua só com Transmissão, mesmo com `voting`', () => {
    expect(labels({ onlyBroadcast: true, uniform: false, voting: true })).toEqual(['Transmissão']);
  });
});

describe('categoryNav · Rei/Rainha da Praia', () => {
  const CATEGORY = `${BASE}/categorias/c1`;
  const items = (opts: Parameters<typeof categoryNav>[1]) => categoryNav(CATEGORY, opts).map((e) => e.label);

  it('antes de gerar: Atletas e Gerar grupos, sem Grupos nem Sorteio ao vivo', () => {
    expect(items({ preBracket: true, hasGroups: true, kingOfBeach: true })).toEqual([
      'Atletas',
      'Gerar grupos',
      'Chaveamento',
      'Jogos & placares',
      'Agendamento',
      'Comunicação',
    ]);
    expect(categoryNav(CATEGORY, { preBracket: true, hasGroups: false, kingOfBeach: true })[1]!.link).toBe(`${CATEGORY}/seeds`);
  });

  it('depois de gerar: Gerar grupos sai do menu, como as cabeças de chave', () => {
    expect(items({ preBracket: false, hasGroups: true, kingOfBeach: true })).toEqual([
      'Atletas',
      'Chaveamento',
      'Jogos & placares',
      'Agendamento',
      'Comunicação',
    ]);
  });

  it('os outros formatos seguem com o menu de sempre', () => {
    expect(items({ preBracket: true, hasGroups: true })).toEqual([
      'Equipes',
      'Cabeças de chave',
      'Sorteio ao vivo',
      'Grupos',
      'Chaveamento',
      'Jogos & placares',
      'Agendamento',
      'Comunicação',
    ]);
  });
});

describe('canUseVotingArea', () => {
  it('só dono e gestor', () => {
    expect(canUseVotingArea('owner')).toBeTrue();
    expect(canUseVotingArea('manager')).toBeTrue();
    expect(canUseVotingArea('eventAdmin')).toBeFalse();
    expect(canUseVotingArea('media')).toBeFalse();
    expect(canUseVotingArea(null)).toBeFalse();
  });
});
