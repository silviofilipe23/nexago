import { emptyCategoryDraft, suggestCategoryName, type TournamentCategoryDraft } from '../../data/tournament-create.model';
import {
  isBracketSwitchLocked,
  kobConfigErrorField,
  kobSpotsLabel,
  kobQualifierChoices,
  kobQualifierHint,
  selectBracketSystem,
  withCategoryGender,
  withKobConfig,
} from './kob-categoria';

const base = (patch: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft => ({ ...emptyCategoryDraft('c1'), ...patch });
const kob = (patch: Partial<TournamentCategoryDraft> = {}): TournamentCategoryDraft => ({
  ...selectBracketSystem(base(), 'kingOfBeach'),
  ...patch,
});

describe('selectBracketSystem', () => {
  it('entrar no Rei/Rainha fixa individual, calcula as vagas e tira o que não vale no formato', () => {
    const next = selectBracketSystem(
      base({ gender: 'mixed', dispute: 'trio', genderFree: true, spots: 16, knockoutBestOf3: true, finalBestOf5: true }),
      'kingOfBeach',
    );
    expect(next.dispute).toBe('individual');
    expect(next.gender).toBe('female');
    expect(next.spots).toBe(8);
    expect(next.qualify).toBeNull();
    expect(next.knockoutBestOf3).toBeFalse();
    expect(next.finalBestOf5).toBeFalse();
  });

  it('sair volta para dupla, com vagas pares e no teto do construtor', () => {
    const next = selectBracketSystem(kob({ spots: 15 }), 'singleElimination');
    expect(next.dispute).toBe('dupla');
    expect(next.spots).toBe(16);
    expect(selectBracketSystem(kob({ spots: 128 }), 'singleElimination').spots).toBe(64);
  });

  it('entre outros formatos não mexe na disputa e só zera o qualify quando ele não cabe', () => {
    const qualify = { categoryId: 'q', spots: 2, capacity: 8, priceCents: 0, startsAt: null, promotedCount: 0, locked: false };
    const trio = base({ dispute: 'trio', qualify });
    expect(selectBracketSystem(trio, 'singleElimination')).toEqual({ ...trio, bracketSystem: 'singleElimination' });
    expect(selectBracketSystem(trio, 'kingOfCourt').qualify).toBeNull();
  });

  it('marcar o formato já escolhido não muda nada', () => {
    const category = kob({ spots: 13 });
    expect(selectBracketSystem(category, 'kingOfBeach')).toBe(category);
  });
});

describe('nome sugerido', () => {
  it('segue formato e gênero enquanto o organizador não digita outro', () => {
    expect(suggestCategoryName(kob())).toBe('Rei da Praia');
    expect(suggestCategoryName(kob({ gender: 'female' }))).toBe('Rainha da Praia');
  });

  it('o sugerido que voltou do banco acompanha a troca de gênero e de formato; o digitado fica', () => {
    expect(withCategoryGender(kob({ name: 'Rei da Praia' }), 'female').name).toBe('');
    expect(withCategoryGender(kob({ name: 'Rei Open' }), 'female').name).toBe('Rei Open');
    expect(selectBracketSystem(kob({ name: 'Rei da Praia' }), 'singleElimination').name).toBe('');
  });
});

describe('withKobConfig', () => {
  it('recalcula as vagas quando muda grupo ou tamanho', () => {
    expect(withKobConfig(kob(), { groupCount: 3 }).spots).toBe(12);
    expect(withKobConfig(kob(), { groupSize: 5 }).spots).toBe(10);
  });

  it('pontos e classificados não mexem nas vagas gravadas', () => {
    const extra = kob({ spots: 9 });
    expect(withKobConfig(extra, { pointsPerWin: 2 }).spots).toBe(9);
    expect(withKobConfig(extra, { qualifiers: 5 }).spots).toBe(9);
  });

  it('respeita os limites dos seletores', () => {
    expect(withKobConfig(kob(), { groupCount: 17 }).kob.groupCount).toBe(16);
    expect(withKobConfig(kob(), { groupCount: 0 }).kob.groupCount).toBe(1);
    expect(withKobConfig(kob(), { groupSize: 9 }).kob.groupSize).toBe(8);
    expect(withKobConfig(kob(), { groupSize: 3 }).kob.groupSize).toBe(4);
    expect(withKobConfig(kob(), { pointsPerWin: 6 }).kob.pointsPerWin).toBe(5);
  });

  it('ajusta os classificados quando o total deixa de comportar a escolha', () => {
    const single = withKobConfig(kob(), { groupCount: 1 });
    expect(single.kob.qualifiers).toBe(0);
    expect(withKobConfig(single, { groupCount: 2 }).kob.qualifiers).toBe(4);
    const eight = kob({ kob: { groupCount: 2, groupSize: 5, qualifiers: 8, pointsPerWin: 3 } });
    expect(withKobConfig(eight, { groupSize: 4 }).kob.qualifiers).toBe(7);
  });
});

describe('kobSpotsLabel', () => {
  it('mostra a conta e a vaga extra', () => {
    expect(kobSpotsLabel(kob())).toBe('8 (2 × 4)');
    expect(kobSpotsLabel(kob({ spots: 9 }))).toBe('9 (2 × 4 + 1 extra)');
    expect(kobSpotsLabel(kob({ spots: 7 }))).toBe('7');
  });
});

describe('classificados e erros', () => {
  it('"Sem segunda fase" só com um grupo, e o total limita as opções', () => {
    const many = kobQualifierChoices({ groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 });
    expect(many.map((c) => c.value)).toEqual([4, 5, 6, 7, 8]);
    expect(many.filter((c) => c.disabled).map((c) => c.value)).toEqual([8]);
    const single = kobQualifierChoices({ groupCount: 1, groupSize: 5, qualifiers: 0, pointsPerWin: 3 });
    expect(single[0]).toEqual({ value: 0, label: 'Sem segunda fase', disabled: false });
    expect(single.filter((c) => !c.disabled).map((c) => c.value)).toEqual([0, 4]);
  });

  it('explica a escolha de classificados', () => {
    expect(kobQualifierHint({ groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 })).toContain('não tem segunda fase');
    expect(kobQualifierHint({ groupCount: 1, groupSize: 5, qualifiers: 4, pointsPerWin: 3 })).toContain('opcional');
    expect(kobQualifierHint({ groupCount: 2, groupSize: 5, qualifiers: 4, pointsPerWin: 3 })).toContain('grupo novo');
  });

  it('aponta o campo do erro', () => {
    const ok = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };
    expect(kobConfigErrorField(ok)).toBeNull();
    expect(kobConfigErrorField({ ...ok, groupCount: 0 })).toBe('groupCount');
    expect(kobConfigErrorField({ ...ok, groupSize: 9 })).toBe('groupSize');
    expect(kobConfigErrorField({ ...ok, pointsPerWin: 0 })).toBe('pointsPerWin');
    expect(kobConfigErrorField({ ...ok, qualifiers: 8 })).toBe('qualifiers');
  });
});

describe('isBracketSwitchLocked', () => {
  it('categoria nova troca à vontade', () => {
    expect(isBracketSwitchLocked(undefined, 'kingOfBeach')).toBeFalse();
    expect(isBracketSwitchLocked(undefined, 'singleElimination')).toBeFalse();
  });

  it('salva como Rei/Rainha não sai, salva em outro não entra', () => {
    expect(isBracketSwitchLocked('kingOfBeach', 'singleElimination')).toBeTrue();
    expect(isBracketSwitchLocked('kingOfBeach', 'kingOfBeach')).toBeFalse();
    expect(isBracketSwitchLocked('singleElimination', 'kingOfBeach')).toBeTrue();
    expect(isBracketSwitchLocked('singleElimination', 'doubleElimination')).toBeFalse();
  });
});
