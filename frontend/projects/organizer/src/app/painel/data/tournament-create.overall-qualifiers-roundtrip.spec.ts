import { applyOrganizerCategoryDefaults, DEFAULT_ORGANIZER_EVENT_DEFAULTS, parseOrganizerSettings } from './organizer-settings.model';
import { categoryFromRaw } from './tournaments-repository';
import { emptyCategoryDraft, emptyTournamentDraft } from './tournament-create.model';
import { categoryFromMap, categoryToMap } from './tournament-create-mapper';

/**
 * Ida e volta do modo "melhores campanhas" (`overallQualifiers`) pelo wizard.
 *
 * O wizard reescreve o array `categories` INTEIRO: um campo que o
 * `categoryFromMap` não lê some do draft e volta a 0 (por grupo) na primeira
 * edição de qualquer outra coisa — sem erro em lugar nenhum.
 */
const MAP = { id: 'cat-1', categoryName: 'Open Masculino', bracketFormat: 'groups_knockout', maxTeams: 36, teamsPerGroup: 6, qualifiersPerGroup: 2 };

describe('melhores campanhas · ida e volta pelo wizard', () => {
  it('categoria nova nasce por grupo', () => {
    expect(emptyCategoryDraft('x').overallQualifiers).toBe(0);
    expect(DEFAULT_ORGANIZER_EVENT_DEFAULTS.overallQualifiers).toBe(0);
  });

  it('doc antigo, sem o campo, é lido como por grupo', () => {
    expect(categoryFromMap(MAP)!.overallQualifiers).toBe(0);
    expect(categoryFromRaw(MAP)!.overallQualifiers).toBe(0);
  });

  it('lê do doc e grava de volta com o MESMO nome que o servidor lê', () => {
    const draft = categoryFromMap({ ...MAP, overallQualifiers: 16 })!;
    expect(draft.overallQualifiers).toBe(16);
    const map = categoryToMap(draft, emptyTournamentDraft());
    expect(map['overallQualifiers']).toBe(16);
    // O por grupo segue gravado: é o que o servidor usa de compatibilidade.
    expect(map['qualifiersPerGroup']).toBe(2);
  });

  it('o que o wizard grava é o que a tela de Gerar chave lê', () => {
    const map = categoryToMap({ ...emptyCategoryDraft('cat-1'), name: 'Open', overallQualifiers: 8 }, emptyTournamentDraft());
    expect(categoryFromRaw(map)!.overallQualifiers).toBe(8);
  });

  it('voltar para "por grupo" grava 0', () => {
    const map = categoryToMap({ ...emptyCategoryDraft('cat-1'), name: 'Open', overallQualifiers: 0 }, emptyTournamentDraft());
    expect(map['overallQualifiers']).toBe(0);
  });

  it('valor inválido no doc vira por grupo', () => {
    expect(categoryFromMap({ ...MAP, overallQualifiers: -8 })!.overallQualifiers).toBe(0);
    expect(categoryFromMap({ ...MAP, overallQualifiers: 'x' })!.overallQualifiers).toBe(0);
  });

  it('regras padrão do organizador: lê, sanea e aplica na categoria nova', () => {
    expect(parseOrganizerSettings({ organizerDefaults: { overallQualifiers: 16 } }).defaults.overallQualifiers).toBe(16);
    expect(parseOrganizerSettings({ organizerDefaults: { overallQualifiers: -1 } }).defaults.overallQualifiers).toBe(0);
    expect(parseOrganizerSettings({ organizerDefaults: {} }).defaults.overallQualifiers).toBe(0);
    const cat = applyOrganizerCategoryDefaults(emptyCategoryDraft('x'), { ...DEFAULT_ORGANIZER_EVENT_DEFAULTS, overallQualifiers: 8 });
    expect(cat.overallQualifiers).toBe(8);
  });
});

/** Ida e volta do modo "N por grupo + os melhores X-ésimos" (`extraQualifiers`): é da
 *  categoria que o Sorteio ao Vivo lê. Q (`qualifiersPerGroup`) é a colocação das vagas extras. */
describe('vagas extras · ida e volta pelo wizard', () => {
  it('categoria nova e doc antigo nascem sem vagas extras', () => {
    expect(emptyCategoryDraft('x').extraQualifiers).toBe(0);
    expect(categoryFromMap(MAP)!.extraQualifiers).toBe(0);
    expect(categoryFromRaw(MAP)!.extraQualifiers).toBe(0);
  });

  it('lê do doc e grava de volta com os MESMOS nomes que o servidor lê', () => {
    const draft = categoryFromMap({ ...MAP, qualifiersPerGroup: 3, extraQualifiers: 4 })!;
    expect(draft.extraQualifiers).toBe(4);
    const map = categoryToMap(draft, emptyTournamentDraft());
    expect(map['qualifiersPerGroup']).toBe(3);
    expect(map['extraQualifiers']).toBe(4);
    expect(categoryFromRaw(map)!.extraQualifiers).toBe(4);
  });

  it('desligado grava 0; com "melhores campanhas" também', () => {
    const base = { ...emptyCategoryDraft('cat-1'), name: 'Open' };
    expect(categoryToMap({ ...base, extraQualifiers: 0 }, emptyTournamentDraft())['extraQualifiers']).toBe(0);
    expect(categoryToMap({ ...base, overallQualifiers: 16, extraQualifiers: 4 }, emptyTournamentDraft())['extraQualifiers']).toBe(0);
  });

  it('valor inválido no doc fica desligado', () => {
    for (const raw of [-4, 1.5, '4', null]) {
      expect(categoryFromMap({ ...MAP, extraQualifiers: raw })!.extraQualifiers).toBe(0);
    }
  });
});
