import { kobStagesIssue } from '@nexago/king-of-beach';
import {
  addKobStage,
  canAddKobStage,
  canRemoveKobStage,
  fitKobStages,
  kobGroupCountLimits,
  kobStageDrafts,
  patchKobStage,
  removeKobStage,
  withKobStages,
  type KobStageChain,
} from './kob-stage-plan';

const FINAL = { bestOf: 1, setTarget: 21, decidingSetTarget: 21 };
/** 25 atletas em 5 grupos: 10 em 2 grupos, 4 num grupo, final. */
const LONG: KobStageChain = { qualifiers: 10, stages: [{ groupCount: 2, qualifiers: 4 }, { groupCount: 1, qualifiers: 2, scoring: FINAL }] };

describe('plano das fases', () => {
  it('lê quem entra em cada fase, inclusive no formato antigo sem `stages`', () => {
    expect(kobStageDrafts(LONG)).toEqual([{ entrants: 10, groupCount: 2 }, { entrants: 4, groupCount: 1, scoring: FINAL }]);
    expect(kobStageDrafts({ qualifiers: 4 })).toEqual([{ entrants: 4, groupCount: 1 }]);
    expect(kobStageDrafts({ qualifiers: 0 })).toEqual([]);
  });

  it('uma fase de grupo único continua gravada sem `stages`', () => {
    expect(fitKobStages({ qualifiers: 5 }, 12, 3)).toEqual({ qualifiers: 5 });
    expect('stages' in fitKobStages({ qualifiers: 5, stages: [] }, 12, 3)).toBeFalse();
  });

  it('adiciona a fase no fim, com metade de quem está na atual, e remove qualquer uma', () => {
    const two = addKobStage({ qualifiers: 10, stages: [{ groupCount: 2, qualifiers: 2 }] }, 25);
    expect(two).toEqual({ qualifiers: 10, stages: [{ groupCount: 2, qualifiers: 5 }, { groupCount: 1, qualifiers: 2 }] });
    expect(removeKobStage(LONG, 0, 25)).toEqual({ qualifiers: 4, stages: [{ groupCount: 1, qualifiers: 2, scoring: FINAL }] });
  });

  it('menos classificados refazem os grupos e as fases seguintes', () => {
    expect(patchKobStage(LONG, 0, { entrants: 6 }, 25)).toEqual({
      qualifiers: 6,
      stages: [{ groupCount: 1, qualifiers: 4 }, { groupCount: 1, qualifiers: 2, scoring: FINAL }],
    });
  });

  it('só um grupo vai direto à final, e há limite de fases', () => {
    expect(canRemoveKobStage({ qualifiers: 4 }, 2)).toBeFalse();
    expect(canRemoveKobStage({ qualifiers: 4 }, 1)).toBeTrue();
    expect(canRemoveKobStage(LONG, 5)).toBeTrue();
    const four = [1, 2, 3].reduce((chain) => addKobStage(chain, 60), { qualifiers: 40, stages: [{ groupCount: 5, qualifiers: 2 }] } as KobStageChain);
    expect(kobStageDrafts(four).length).toBe(4);
    expect(canAddKobStage(four, 60)).toBeFalse();
    expect(canAddKobStage({ qualifiers: 0 }, 4)).toBeFalse();
  });

  it('grupos possíveis são os que ficam de 4 a 8', () => {
    expect(kobGroupCountLimits(10)).toEqual({ min: 2, max: 2 });
    expect(kobGroupCountLimits(16)).toEqual({ min: 2, max: 4 });
    expect(kobGroupCountLimits(7)).toEqual({ min: 1, max: 1 });
  });

  it('o ajuste sempre dá um plano que o servidor aceita', () => {
    for (let athletes = 4; athletes <= 60; athletes++) {
      const groups = Math.max(1, Math.floor(athletes / 5));
      for (const chain of [LONG, { qualifiers: 0 }, { qualifiers: 40, stages: [{ groupCount: 9, qualifiers: 39 }, { groupCount: 1, qualifiers: 2 }] }]) {
        const fitted = fitKobStages(chain, athletes, groups);
        expect(kobStagesIssue(fitted)).withContext(`${athletes}`).toBeNull();
        expect(fitted.qualifiers).withContext(`${athletes}`).toBeLessThan(athletes);
      }
    }
  });

  it('trocar o plano tira o `stages` antigo da config', () => {
    const next = withKobStages({ groupCount: 5, groupSize: 5, pointsPerWin: 3, ...LONG }, { qualifiers: 4 });
    expect(next).toEqual({ groupCount: 5, groupSize: 5, pointsPerWin: 3, qualifiers: 4 });
  });
});
