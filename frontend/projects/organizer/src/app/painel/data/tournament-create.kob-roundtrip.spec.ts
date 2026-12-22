import { categoryFromMap, categoryToMap, tournamentDraftFromFirestore, tournamentDraftToFirestore } from './tournament-create-mapper';
import {
  BRACKET_SYSTEM_DESCRIPTION,
  BRACKET_SYSTEM_LABEL,
  DEFAULT_KOB_CONFIG,
  QUALIFY_ELIGIBLE_SYSTEMS,
  SUPPORTED_BRACKET_SYSTEMS,
  bracketSystemFromRaw,
  bracketSystemsForSport,
  emptyCategoryDraft,
  emptyTournamentDraft,
  kobConfigError,
  kobTitle,
  publishBlockReasonForUnsupportedBrackets,
  withBracketSystem,
  withSportDisputes,
  type KobDraftConfig,
  type TournamentCategoryDraft,
} from './tournament-create.model';

const CONFIG: KobDraftConfig = { groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3 };
const START_AT = { toDate: () => new Date('2026-10-24T12:00:00Z') };

function kobCategory(overrides: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft {
  return { ...withBracketSystem({ ...emptyCategoryDraft('kob-1'), name: 'Rei Open' }, 'kingOfBeach'), kob: CONFIG, ...overrides };
}

function blockReason(category: TournamentCategoryDraft, sport: 'beachVolleyball' | 'beachTennis' = 'beachVolleyball'): string {
  return publishBlockReasonForUnsupportedBrackets({ ...emptyTournamentDraft(), sport, categories: [category] });
}

describe('Rei/Rainha da Praia · formato no modelo', () => {
  it('só é oferecido em vôlei de praia', () => {
    expect(bracketSystemsForSport('beachVolleyball')).toContain('kingOfBeach');
    expect(bracketSystemsForSport('beachTennis')).not.toContain('kingOfBeach');
  });

  it('é suportado, sem qualify, com rótulo e descrição próprios', () => {
    expect(SUPPORTED_BRACKET_SYSTEMS).toContain('kingOfBeach');
    expect(QUALIFY_ELIGIBLE_SYSTEMS).not.toContain('kingOfBeach');
    expect(BRACKET_SYSTEM_LABEL.kingOfBeach).toBe('Rei/Rainha da Praia');
    expect(BRACKET_SYSTEM_DESCRIPTION.kingOfBeach).toBe(
      'Inscrição individual. As duplas mudam a cada rodada e a classificação é por atleta.',
    );
  });

  it('lê o valor do Firestore e o nome do enum', () => {
    expect(bracketSystemFromRaw('king_of_beach')).toBe('kingOfBeach');
    expect(bracketSystemFromRaw('kingOfBeach')).toBe('kingOfBeach');
  });

  it('título segue o gênero da categoria', () => {
    expect(kobTitle('male')).toBe('Rei da Praia');
    expect(kobTitle('female')).toBe('Rainha da Praia');
  });

  it('categoria nova nasce com a config padrão', () => {
    expect(emptyCategoryDraft('c1').kob).toEqual({ groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 });
  });
});

describe('Rei/Rainha da Praia · withBracketSystem', () => {
  it('fixa a inscrição individual sem mutar a categoria', () => {
    const category = emptyCategoryDraft('c1');
    const result = withBracketSystem(category, 'kingOfBeach');
    expect(result.bracketSystem).toBe('kingOfBeach');
    expect(result.dispute).toBe('individual');
    expect(category.bracketSystem).toBe('groupsThenKnockout');
    expect(category.dispute).toBe('dupla');
  });

  it('outro formato não mexe na disputa', () => {
    const trio = { ...emptyCategoryDraft('c1'), dispute: 'trio' as const };
    expect(withBracketSystem(trio, 'singleElimination')).toEqual({ ...trio, bracketSystem: 'singleElimination' });
  });

  it('trocar o esporte não transforma a categoria de Rei em dupla', () => {
    expect(withSportDisputes([kobCategory()], 'beachVolleyball')[0]!.dispute).toBe('individual');
  });
});

describe('Rei/Rainha da Praia · kobConfigError', () => {
  const error = (patch: Partial<KobDraftConfig>) => kobConfigError({ ...DEFAULT_KOB_CONFIG, ...patch });

  it('aceita configurações válidas', () => {
    expect(error({})).toBeNull();
    expect(error({ groupCount: 1, groupSize: 8, qualifiers: 0 })).toBeNull();
    expect(error({ groupCount: 1, groupSize: 5, qualifiers: 4 })).toBeNull();
    expect(error({ groupCount: 3, groupSize: 8, qualifiers: 8 })).toBeNull();
  });

  it('recusa grupo fora de 4 a 8', () => {
    expect(error({ groupSize: 3 })).toContain('4 a 8');
    expect(error({ groupSize: 9 })).toContain('4 a 8');
  });

  it('sem segunda fase só com um grupo', () => {
    expect(error({ groupCount: 2, qualifiers: 0 })).toContain('um grupo');
  });

  it('classificados de 4 a 8 e menos que o total de vagas', () => {
    expect(error({ qualifiers: 3 })).toContain('4 a 8');
    expect(error({ groupCount: 3, qualifiers: 9 })).toContain('4 a 8');
    expect(error({ groupCount: 1, groupSize: 8, qualifiers: 8 })).toContain('menor que o total');
  });

  it('recusa número de grupos e pontos por vitória abaixo de 1 ou quebrados', () => {
    expect(error({ groupCount: 0 })).not.toBeNull();
    expect(error({ groupCount: 1.5 })).not.toBeNull();
    expect(error({ pointsPerWin: 0 })).not.toBeNull();
  });
});

describe('Rei/Rainha da Praia · ida e volta pelo Firestore', () => {
  it('grava os campos do contrato e lê a mesma config', () => {
    const map = categoryToMap(kobCategory(), emptyTournamentDraft());
    expect(map['bracketFormat']).toBe('king_of_beach');
    expect(map['teamSize']).toBe(1);
    expect(map['disputeType']).toBe('individual');
    expect(map['kobConfig']).toEqual(CONFIG);

    const back = categoryFromMap(map)!;
    expect(back.bracketSystem).toBe('kingOfBeach');
    expect(back.dispute).toBe('individual');
    expect(back.kob).toEqual(CONFIG);
  });

  it('categoria de outro formato não grava kobConfig', () => {
    expect('kobConfig' in categoryToMap(emptyCategoryDraft('c1'), emptyTournamentDraft())).toBeFalse();
  });

  it('grupo único sem segunda fase (qualifiers 0) não vira o padrão na leitura', () => {
    const kob = { groupCount: 1, groupSize: 6, qualifiers: 0, pointsPerWin: 2 };
    expect(categoryFromMap(categoryToMap(kobCategory({ kob }), emptyTournamentDraft()))!.kob).toEqual(kob);
  });

  it('doc sem kobConfig, ou com campo inválido, cai no padrão só no que falta', () => {
    const base = { id: 'c1', bracketFormat: 'king_of_beach', teamSize: 1 };
    expect(categoryFromMap(base)!.kob).toEqual(DEFAULT_KOB_CONFIG);
    expect(categoryFromMap({ ...base, kobConfig: 'x' })!.kob).toEqual(DEFAULT_KOB_CONFIG);
    expect(categoryFromMap({ ...base, kobConfig: { groupCount: 3, groupSize: 'x' } })!.kob).toEqual({ ...DEFAULT_KOB_CONFIG, groupCount: 3 });
  });

  it('abrir o torneio e salvar sem tocar na categoria devolve os mesmos campos', () => {
    const category = {
      id: 'kob-1',
      categoryName: 'Rainha Open',
      bracketFormat: 'king_of_beach',
      disputeType: 'individual',
      teamSize: 1,
      genderType: 'female',
      maxTeams: 15,
      kobConfig: CONFIG,
    };
    const { draft } = tournamentDraftFromFirestore(
      { name: 'Seed test', startAt: START_AT, endAt: START_AT, categories: [category] },
      'torneio-1',
    );
    const data = tournamentDraftToFirestore({ draft, managerId: 'mgr-1', publish: true, isUpdate: true, existingListingStatus: 'open' });
    const saved = (data['categories'] as Array<Record<string, unknown>>)[0]!;
    for (const field of ['bracketFormat', 'disputeType', 'teamSize', 'genderType', 'maxTeams', 'kobConfig'] as const) {
      expect(saved[field]).withContext(field).toEqual(category[field]);
    }
  });

  it('a leitura diz quais categorias já têm chave publicada ou encerrada', () => {
    const category = (id: string) => ({ id, categoryName: id, bracketFormat: 'king_of_beach', disputeType: 'individual', teamSize: 1, genderType: 'female', maxTeams: 15, kobConfig: CONFIG });
    const load = tournamentDraftFromFirestore(
      {
        name: 'Seed test', startAt: START_AT, endAt: START_AT,
        categories: [category('c1'), category('c2'), category('c3'), category('c4')],
        categoryOps: { c1: { bracketStatus: 'published' }, c2: { bracketStatus: 'completed' }, c3: { bracketStatus: 'draft' } },
      },
      'torneio-1',
    );
    expect(load.draft.categories.map((c) => c.id)).toEqual(['c1', 'c2', 'c3', 'c4']);
    expect(load.bracketCategoryIds).toEqual(['c1', 'c2']);
  });
});

describe('Rei/Rainha da Praia · bloqueio de publicação', () => {
  it('categoria válida publica', () => {
    expect(blockReason(kobCategory())).toBe('');
    expect(blockReason(kobCategory({ gender: 'female' }))).toBe('');
  });

  it('categoria mista não', () => {
    expect(blockReason(kobCategory({ gender: 'mixed' }))).toContain(
      'Rei/Rainha da Praia precisa ser uma categoria masculina ou feminina',
    );
  });

  it('fora do vôlei de praia não', () => {
    expect(blockReason(kobCategory(), 'beachTennis')).toBe(
      'A categoria "Rei Open" usa Rei/Rainha da Praia, que por enquanto é só para vôlei de praia.',
    );
  });

  it('disputa que não é individual não', () => {
    expect(blockReason(kobCategory({ dispute: 'dupla' }))).toContain('individual');
  });

  it('config inválida não', () => {
    expect(blockReason(kobCategory({ kob: { ...CONFIG, groupSize: 9 } }))).toContain('4 a 8');
  });
});
