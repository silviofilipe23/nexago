import { tournamentNav } from './panel-nav.model';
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

describe('canUseVotingArea', () => {
  it('só dono e gestor', () => {
    expect(canUseVotingArea('owner')).toBeTrue();
    expect(canUseVotingArea('manager')).toBeTrue();
    expect(canUseVotingArea('eventAdmin')).toBeFalse();
    expect(canUseVotingArea('media')).toBeFalse();
    expect(canUseVotingArea(null)).toBeFalse();
  });
});
