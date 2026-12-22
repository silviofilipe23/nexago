import { kobPlanLine, kobPlanSummary, kobQualifierText } from './kob-plan-summary';
import type { KobDraftConfig } from './tournament-create.model';

function config(groupCount: number, groupSize: number, qualifiers: number, pointsPerWin = 3): KobDraftConfig {
  return { groupCount, groupSize, qualifiers, pointsPerWin };
}

describe('kobPlanSummary', () => {
  it('3 grupos de 5 com 4 classificados', () => {
    expect(kobPlanSummary(config(3, 5, 4), 'male')).toEqual({
      spots: 15,
      stage1Games: 15,
      gamesPerAthlete: 4,
      laterStages: [
        { stage: 2, title: 'Segunda fase', entrants: 4, groupCount: 1, games: 3, gamesPerAthlete: '3', qualifierText: 'Passam o 1º e o 2º', scoringText: '' },
      ],
      totalGames: 19,
      qualifierText: 'Passam os três 1ºs e o melhor 2º',
      partialRotation: false,
    });
  });

  it('corte que fecha por grupo', () => {
    expect(kobPlanSummary(config(2, 4, 4), 'male').qualifierText).toBe('Passam o 1º e o 2º de cada grupo');
    expect(kobPlanSummary(config(4, 4, 4), 'male').qualifierText).toBe('Passa o 1º de cada grupo');
    expect(kobPlanSummary(config(2, 5, 6), 'male').qualifierText).toBe('Passam do 1º ao 3º de cada grupo');
  });

  it('grupo único', () => {
    const plan = kobPlanSummary(config(1, 8, 4), 'male');
    expect(plan.stage1Games).toBe(14);
    expect(plan.qualifierText).toBe('Passam os 4 primeiros do grupo');
  });

  it('grupo de 6 avisa que o rodízio é parcial', () => {
    const plan = kobPlanSummary(config(4, 6, 6), 'male');
    expect(plan.qualifierText).toBe('Passam os quatro 1ºs e os dois melhores 2ºs');
    expect(plan.partialRotation).toBeTrue();
    expect(kobPlanSummary(config(4, 7, 6), 'male').partialRotation).toBeTrue();
    expect(kobPlanSummary(config(4, 8, 6), 'male').partialRotation).toBeFalse();
  });

  it('sem segunda fase', () => {
    const plan = kobPlanSummary(config(1, 5, 0), 'male');
    expect(plan.laterStages).toEqual([]);
    expect(plan.totalGames).toBe(6);
    expect(plan.qualifierText).toBe('Sem segunda fase: os dois primeiros vão direto à final');
  });

  it('mais grupos que classificados: só parte dos primeiros passa', () => {
    expect(kobQualifierText(config(6, 4, 4), 'male')).toBe('Passam os quatro melhores 1ºs');
  });

  it('concorda com a categoria feminina', () => {
    expect(kobQualifierText(config(3, 5, 4), 'female')).toBe('Passam as três 1ªs e a melhor 2ª');
    expect(kobQualifierText(config(4, 6, 6), 'female')).toBe('Passam as quatro 1ªs e as duas melhores 2ªs');
    expect(kobQualifierText(config(2, 4, 4), 'female')).toBe('Passam a 1ª e a 2ª de cada grupo');
    expect(kobQualifierText(config(2, 5, 6), 'female')).toBe('Passam da 1ª à 3ª de cada grupo');
    expect(kobQualifierText(config(1, 8, 4), 'female')).toBe('Passam as 4 primeiras do grupo');
    expect(kobQualifierText(config(1, 5, 0), 'female')).toBe('Sem segunda fase: as duas primeiras vão direto à final');
  });

  it('config inválida lida do banco não derruba a tela', () => {
    expect(kobPlanSummary(config(2, 3, 9), 'male').stage1Games).toBe(0);
  });
});

describe('kobPlanLine', () => {
  it('resume o plano em uma linha', () => {
    expect(kobPlanLine(config(3, 5, 4), 'male')).toBe(
      '15 vagas · 15 jogos na classificatória, 4 por atleta · passam os três 1ºs e o melhor 2º · segunda fase com 4, mais 3 jogos · final',
    );
  });

  it('sem segunda fase, a linha pula a etapa', () => {
    expect(kobPlanLine(config(1, 5, 0), 'female')).toBe(
      '5 vagas · 5 jogos na classificatória, 4 por atleta · sem segunda fase: as duas primeiras vão direto à final · final',
    );
  });
});
