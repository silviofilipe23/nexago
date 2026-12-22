import { legacyScoringProfile } from '@nexago/sports';
import { categoryFromRaw } from './tournaments-repository';

describe('categoryFromRaw · pontos do set', () => {
  it('lê o alvo do placar próprio da categoria', () => {
    const scoringProfile = { ...legacyScoringProfile(1), setTarget: 18 };
    expect(categoryFromRaw({ id: 'c1', name: 'A', scoringProfile })!.setTarget).toBe(18);
  });

  it('sem placar próprio fica vazio', () => {
    expect(categoryFromRaw({ id: 'c1', name: 'A' })!.setTarget).toBeNull();
  });
});
