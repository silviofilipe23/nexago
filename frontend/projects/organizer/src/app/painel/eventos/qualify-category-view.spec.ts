import type { QualifyLink } from '../data/qualify-link';
import { mainDrawGate, nestQualifyCategories, promoteOutcomeNotice } from './qualify-category-view';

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

describe('promoteOutcomeNotice', () => {
  const outcome = (o: Partial<{ created: number; removed: number; decided: boolean; drift: boolean }>) => ({
    created: 0,
    removed: 0,
    decided: true,
    drift: false,
    ...o,
  });

  it('qualify sem resultado final: informativo, não erro', () => {
    expect(promoteOutcomeNotice(outcome({ decided: false }))).toEqual({
      kind: 'info',
      message: 'O qualify ainda não terminou.',
    });
  });

  it('principal já publicada: aviso para conferir os classificados', () => {
    expect(promoteOutcomeNotice(outcome({ drift: true }))).toEqual({
      kind: 'warning',
      message: 'A chave principal já foi publicada. Confira os classificados.',
    });
  });

  it('levou duplas para a principal: sucesso, no singular e no plural', () => {
    expect(promoteOutcomeNotice(outcome({ created: 4 }))).toEqual({
      kind: 'success',
      message: '4 duplas levadas à chave principal.',
    });
    expect(promoteOutcomeNotice(outcome({ created: 1 }))).toEqual({
      kind: 'success',
      message: '1 dupla levada à chave principal.',
    });
  });

  it('nada a mudar: informativo de que já estão na principal', () => {
    expect(promoteOutcomeNotice(outcome({}))).toEqual({
      kind: 'info',
      message: 'Os classificados já estão na chave principal.',
    });
  });
});
