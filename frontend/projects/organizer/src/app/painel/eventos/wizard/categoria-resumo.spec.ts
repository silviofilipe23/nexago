import { legacyScoringProfile, type ScoringProfile } from '@nexago/sports';
import { emptyCategoryDraft, type TournamentCategoryDraft } from '../../data/tournament-create.model';
import { categoryMaxRevenueCents, categorySetRulesLabel, categoryStructureSummary } from './categoria-resumo';

function category(patch: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft {
  return { ...emptyCategoryDraft('c1'), ...patch };
}

const POINTS_21: ScoringProfile = { ...legacyScoringProfile(1), setTarget: 21, decidingSetTarget: 15 };

describe('categoryStructureSummary', () => {
  it('descreve grupos e fases do mata-mata pelas vagas da categoria', () => {
    const summary = categoryStructureSummary(category({ spots: 24, teamsPerGroup: 6, qualifiersPerGroup: 2 }));

    expect(summary).toEqual({
      title: '4 grupos de 6 duplas',
      detail: '8 classificam (2 por grupo) · Quartas → Semifinais → Final',
    });
  });

  it('usa o modo melhores campanhas quando há classificados no total', () => {
    const summary = categoryStructureSummary(category({ spots: 16, teamsPerGroup: 4, overallQualifiers: 8 }));

    expect(summary?.detail).toBe('8 classificam (melhores campanhas) · Quartas → Semifinais → Final');
  });

  it('avisa quando a conta dos grupos não fecha o mata-mata', () => {
    const summary = categoryStructureSummary(category({ spots: 8, teamsPerGroup: 8, qualifiersPerGroup: 1 }));

    expect(summary?.detail).toContain('não fecha o mata-mata');
  });

  it('mostra as fases da chave simples a partir da potência de 2 das vagas', () => {
    const summary = categoryStructureSummary(category({ bracketSystem: 'singleElimination', spots: 12 }));

    expect(summary).toEqual({
      title: '12 duplas na chave',
      detail: 'Eliminação direta · Oitavas → Quartas → Semifinais → Final',
    });
  });

  it('descreve a dupla eliminatória na unidade da categoria', () => {
    const summary = categoryStructureSummary(category({ bracketSystem: 'doubleElimination', dispute: 'trio', spots: 8 }));

    expect(summary).toEqual({ title: '8 equipes na chave', detail: 'Quem perde duas vezes está fora.' });
  });

  it('devolve null no King of the Court, que depende do plano de baterias', () => {
    expect(categoryStructureSummary(category({ bracketSystem: 'kingOfCourt' }))).toBeNull();
  });

  it('Rei/Rainha da Praia mostra o título e o plano em uma linha', () => {
    const summary = categoryStructureSummary(category({ bracketSystem: 'kingOfBeach', dispute: 'individual', gender: 'female' }))!;
    expect(summary.title).toBe('Rainha da Praia');
    expect(summary.detail).toContain('passam a 1ª e a 2ª de cada grupo');
  });
});

describe('categorySetRulesLabel', () => {
  it('set único com o alvo de pontos', () => {
    expect(categorySetRulesLabel(category(), POINTS_21)).toBe('Set único até 21 pts');
  });

  it('MD3 mostra o set decisivo e os extras do mata-mata', () => {
    const label = categorySetRulesLabel(category({ bestOf: 'bestOf3', finalBestOf5: true }), POINTS_21);

    expect(label).toBe('MD3 · sets até 21, decisivo até 15 · final MD5');
  });

  it('mata-mata em MD3 só conta quando a categoria joga em set único', () => {
    expect(categorySetRulesLabel(category({ knockoutBestOf3: true }), POINTS_21)).toBe('Set único até 21 pts · mata-mata MD3');
    expect(categorySetRulesLabel(category({ bestOf: 'bestOf3', knockoutBestOf3: true }), POINTS_21)).not.toContain('mata-mata');
  });

  it('placar por games descreve vantagem e set decisivo', () => {
    const games: ScoringProfile = {
      kind: 'sets_games',
      bestOf: 3,
      gamesPerSet: 6,
      winByGames: 2,
      tiebreakAtGames: 6,
      tiebreakTo: 7,
      noAd: true,
      decidingSet: 'super_tiebreak',
      superTiebreakTo: 10,
    };

    expect(categorySetRulesLabel(category({ bestOf: 'bestOf3' }), games)).toBe('MD3 · sem vantagem · decisivo em super tie-break');
  });

  it('sem perfil de placar (esporte desconhecido) mostra só o melhor de', () => {
    expect(categorySetRulesLabel(category({ bestOf: 'bestOf5' }), null)).toBe('MD5');
  });
});

describe('categoryMaxRevenueCents', () => {
  it('multiplica o preço efetivo pelas vagas diretas', () => {
    expect(categoryMaxRevenueCents(category({ spots: 24 }), 17000)).toBe(408000);
  });
});
