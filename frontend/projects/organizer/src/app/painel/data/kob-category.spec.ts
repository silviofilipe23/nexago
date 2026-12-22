import { tournamentFromDoc } from './tournaments-repository';
import { kobCategoryOpsFrom, kobConfigFromRaw } from './kob-category';

const CONFIG = { groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3 };

describe('Rei/Rainha da Praia na categoria do torneio', () => {
  it('lê config efetiva, grupos, classificados e final de categoryOps', () => {
    const ops = kobCategoryOpsFrom(
      {
        cat: {
          bracketConfig: CONFIG,
          groupsPreview: [{ id: 'A', teamIds: ['a', 'b', 'c', 'd'] }],
          kobStage2: { qualified: ['a', 'b', 'c', 'd'] },
          kobFinal: { finalists: ['a', 'b'], partners: ['c', 'd'], third: 'c' },
        },
      },
      'cat',
    );
    expect(ops).toEqual({
      config: CONFIG,
      groups: [{ id: 'A', teamIds: ['a', 'b', 'c', 'd'] }],
      builtStages: [{ stage: 2, qualified: ['a', 'b', 'c', 'd'], groups: [{ id: '2', teamIds: ['a', 'b', 'c', 'd'] }] }],
      final: { finalists: ['a', 'b'], partners: ['c', 'd'], third: 'c' },
    });
  });

  it('fase não montada e dado torto viram null', () => {
    expect(kobCategoryOpsFrom(undefined, 'cat')).toBeNull();
    const ops = kobCategoryOpsFrom({ cat: { kobFinal: { finalists: ['a'], partners: ['c', 'd'] } } }, 'cat');
    expect(ops).toEqual({ config: null, groups: [], builtStages: [], final: null });
    expect(kobConfigFromRaw(null)).toBeNull();
  });

  it('o torneio carrega o plano e as fases só na categoria do formato', () => {
    const tournament = tournamentFromDoc(
      't1',
      {
        categories: [
          { id: 'rainha', categoryName: 'Rainha', genderType: 'female', teamSize: 1, bracketFormat: 'king_of_beach', kobConfig: CONFIG },
          { id: 'open', categoryName: 'Open', bracketFormat: 'groups_knockout' },
        ],
        categoryOps: {
          rainha: { bracketStatus: 'published', bracketConfig: CONFIG, kobFinal: { finalists: ['a', 'b'], partners: ['c', 'd'], third: null } },
          open: { bracketStatus: 'published' },
        },
      },
      null,
    );
    const [rainha, open] = tournament.categories;
    expect(rainha!.kobConfig).toEqual(CONFIG);
    expect(rainha!.kobOps?.final?.finalists).toEqual(['a', 'b']);
    expect('kobConfig' in open!).toBeFalse();
    expect('kobOps' in open!).toBeFalse();
  });
});
