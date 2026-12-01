import {
  qualifyLinkOfMain,
  qualifyLinkOfQualifier,
  qualifyLinksFromRaw,
  QUALIFY_BRACKET_FORMAT,
} from './qualify-link';
import { tournamentFromDoc } from './tournaments-repository';

const IDS = ['q', 'm', 'x'];

describe('qualifyLinksFromRaw', () => {
  it('lê um vínculo válido com os defaults do servidor', () => {
    const links = qualifyLinksFromRaw({ q: { mainCategoryId: 'm', spots: 2, directSpots: 1, promotedCount: 3 } }, IDS);
    expect(links).toEqual([
      { qualifyCategoryId: 'q', mainCategoryId: 'm', spots: 2, directSpots: 1, promotedCount: 3 },
    ]);
  });

  it('directSpots e promotedCount ausentes viram 0', () => {
    const [link] = qualifyLinksFromRaw({ q: { mainCategoryId: 'm', spots: 2 } }, IDS);
    expect(link.directSpots).toBe(0);
    expect(link.promotedCount).toBe(0);
  });

  it('ignora vínculo órfão (categoria fora de categories[])', () => {
    expect(qualifyLinksFromRaw({ q: { mainCategoryId: 'ghost', spots: 2 } }, IDS)).toEqual([]);
    expect(qualifyLinksFromRaw({ ghost: { mainCategoryId: 'm', spots: 2 } }, IDS)).toEqual([]);
  });

  it('ignora spots < 1', () => {
    expect(qualifyLinksFromRaw({ q: { mainCategoryId: 'm', spots: 0 } }, IDS)).toEqual([]);
    expect(qualifyLinksFromRaw({ q: { mainCategoryId: 'm' } }, IDS)).toEqual([]);
  });

  it('ignora auto-referência', () => {
    expect(qualifyLinksFromRaw({ q: { mainCategoryId: 'q', spots: 2 } }, IDS)).toEqual([]);
  });

  it('ignora vínculo cuja principal é, ela mesma, um qualify', () => {
    const links = qualifyLinksFromRaw(
      { q: { mainCategoryId: 'm', spots: 2 }, m: { mainCategoryId: 'x', spots: 2 } },
      IDS,
    );
    expect(links.map((l) => l.qualifyCategoryId)).toEqual(['m']);
  });

  it('dois vínculos na mesma principal: fica o de menor chave (mesma regra do servidor)', () => {
    const ids = ['m', 'q_b', 'q_a'];
    const links = qualifyLinksFromRaw(
      { q_b: { mainCategoryId: 'm', spots: 2 }, q_a: { mainCategoryId: 'm', spots: 3 } },
      ids,
    );
    expect(links.map((l) => l.qualifyCategoryId)).toEqual(['q_a']);
  });

  it('raw que não é objeto devolve vazio', () => {
    expect(qualifyLinksFromRaw(undefined, IDS)).toEqual([]);
    expect(qualifyLinksFromRaw(['q'], IDS)).toEqual([]);
    expect(qualifyLinksFromRaw({ q: 'lixo' }, IDS)).toEqual([]);
  });
});

describe('qualifyLinkOfQualifier / qualifyLinkOfMain', () => {
  const qualifyLinks = qualifyLinksFromRaw({ q: { mainCategoryId: 'm', spots: 2, directSpots: 0 } }, IDS);

  it('acha pelo lado certo e devolve null no resto', () => {
    expect(qualifyLinkOfQualifier({ qualifyLinks }, 'q')?.mainCategoryId).toBe('m');
    expect(qualifyLinkOfQualifier({ qualifyLinks }, 'm')).toBeNull();
    expect(qualifyLinkOfMain({ qualifyLinks }, 'm')?.qualifyCategoryId).toBe('q');
    expect(qualifyLinkOfMain({ qualifyLinks }, 'q')).toBeNull();
  });

  it('expõe o formato do qualify', () => {
    expect(QUALIFY_BRACKET_FORMAT).toBe('qualify_knockout');
  });
});

describe('tournamentFromDoc · qualifyLinks', () => {
  const categories = [{ id: 'q', name: 'Qualify' }, { id: 'm', name: 'Principal' }];

  it('sem `qualify` no doc → []', () => {
    expect(tournamentFromDoc('t1', { categories }, null).qualifyLinks).toEqual([]);
  });

  it('lê o mapa `qualify` com as categorias já parseadas', () => {
    const t = tournamentFromDoc('t1', { categories, qualify: { q: { mainCategoryId: 'm', spots: 4, directSpots: 2 } } }, null);
    expect(t.qualifyLinks).toEqual([
      { qualifyCategoryId: 'q', mainCategoryId: 'm', spots: 4, directSpots: 2, promotedCount: 0 },
    ]);
  });

  it('lê `qualifyDrift` e os diretos da chave do qualify em `categoryOps`', () => {
    const t = tournamentFromDoc(
      't1',
      { categories, categoryOps: { q: { bracketStatus: 'published', qualifyDrift: true, bracketConfig: { directQualifiers: [' d1 ', ''] } } } },
      null,
    );
    const q = t.categories.find((c) => c.id === 'q')!;
    expect(q.qualifyDrift).toBeTrue();
    expect(q.qualifyDirectQualifiers).toEqual(['d1']);
    const m = t.categories.find((c) => c.id === 'm')!;
    expect(m.qualifyDrift).toBeUndefined();
    expect(m.qualifyDirectQualifiers).toBeUndefined();
  });
});
