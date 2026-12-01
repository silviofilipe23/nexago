import type { QualifyLink } from '../data/qualify-link';
import { mainDrawGate, nestQualifyCategories, promoteOutcomeMessage } from './qualify-category-view';

const link = (over: Partial<QualifyLink> = {}): QualifyLink => ({
  qualifyCategoryId: 'q',
  mainCategoryId: 'main',
  spots: 4,
  directSpots: 12,
  promotedCount: 0,
  ...over,
});

describe('nestQualifyCategories', () => {
  it('aninha o qualify na principal e nunca o emite solto', () => {
    const rows = nestQualifyCategories([{ id: 'main' }, { id: 'q' }, { id: 'outra' }], [link()]);
    expect(rows.length).toBe(2);
    expect(rows[0].category.id).toBe('main');
    expect(rows[0].qualify?.id).toBe('q');
    expect(rows[0].qualifySpots).toBe(4);
    expect(rows[1].category.id).toBe('outra');
    expect(rows[1].qualify).toBeNull();
    expect(rows[1].qualifySpots).toBeNull();
  });

  it('mantém a ordem das principais mesmo com o qualify antes dela', () => {
    const rows = nestQualifyCategories([{ id: 'q' }, { id: 'a' }, { id: 'main' }], [link()]);
    expect(rows.map((r) => r.category.id)).toEqual(['a', 'main']);
  });

  it('vínculo inválido (fora dos links) segue como linha normal', () => {
    const rows = nestQualifyCategories([{ id: 'main' }, { id: 'q' }], []);
    expect(rows.map((r) => r.category.id)).toEqual(['main', 'q']);
    expect(rows.every((r) => r.qualify === null)).toBe(true);
  });

  it('principal ausente da lista: o qualify continua visível', () => {
    const rows = nestQualifyCategories([{ id: 'q' }], [link()]);
    expect(rows.map((r) => r.category.id)).toEqual(['q']);
  });
});

describe('mainDrawGate', () => {
  it('none sem vínculo', () => {
    expect(mainDrawGate(null, 'completed')).toEqual({ state: 'none' });
  });
  it('waiting enquanto o qualify não terminou', () => {
    expect(mainDrawGate(link(), 'published')).toEqual({ state: 'waiting', spots: 4 });
    expect(mainDrawGate(link(), null)).toEqual({ state: 'waiting', spots: 4 });
  });
  it('ready com o qualify encerrado', () => {
    expect(mainDrawGate(link({ promotedCount: 3 }), 'completed')).toEqual({ state: 'ready', promoted: 3 });
  });
});

describe('promoteOutcomeMessage', () => {
  it('qualify sem resultado final: avisa que ainda não terminou', () => {
    expect(promoteOutcomeMessage({ decided: false, drift: false })).toBe('O qualify ainda não terminou.');
  });

  it('principal já publicada: manda conferir os classificados', () => {
    expect(promoteOutcomeMessage({ decided: true, drift: true })).toBe(
      'A chave principal já foi publicada. Confira os classificados.',
    );
  });

  it('classificou normalmente: sem mensagem', () => {
    expect(promoteOutcomeMessage({ decided: true, drift: false })).toBeNull();
  });
});
