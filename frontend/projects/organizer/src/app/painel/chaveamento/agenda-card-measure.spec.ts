import { AGENDA_CARD_KEY_ATTR, measureCardHeights, sameHeights } from './agenda-card-measure';

describe('agenda-card-measure', () => {
  let root: HTMLElement;

  beforeEach(() => {
    root = document.createElement('div');
    root.style.cssText = 'position:relative;width:200px';
    document.body.appendChild(root);
  });

  afterEach(() => root.remove());

  function card(key: string | null, heightPx: number, contentPx: number[]): void {
    const el = document.createElement('div');
    if (key) el.setAttribute(AGENDA_CARD_KEY_ATTR, key);
    el.style.cssText = `display:flex;flex-direction:column;gap:3px;padding:5px 9px 7px;overflow:hidden;height:${heightPx}px;box-sizing:border-box`;
    for (const px of contentPx) {
      const child = document.createElement('div');
      child.style.cssText = `flex:none;height:${px}px`;
      el.appendChild(child);
    }
    root.appendChild(el);
  }

  it('mede o conteúdo, não a altura que o card tem agora', () => {
    card('m:curto', 20, [13, 44, 12]); // card espremido: o conteúdo pede 5+13+3+44+3+12+7
    card('m:folgado', 300, [13, 44, 12]);
    const heights = measureCardHeights(root);
    expect(heights.get('m:curto')).toBe(87);
    expect(heights.get('m:folgado')).toBe(87);
  });

  it('nome em mais linhas pede mais altura; card sem chave ou vazio fica de fora', () => {
    card('m:alto', 50, [13, 74, 12]);
    card(null, 50, [13, 44, 12]);
    card('m:vazio', 50, []);
    expect([...measureCardHeights(root)]).toEqual([['m:alto', 117]]);
  });

  it('sameHeights compara chave e valor', () => {
    const a = new Map([['x', 1], ['y', 2]]);
    expect(sameHeights(a, new Map([['y', 2], ['x', 1]]))).toBeTrue();
    expect(sameHeights(a, new Map([['x', 1]]))).toBeFalse();
    expect(sameHeights(a, new Map([['x', 1], ['y', 3]]))).toBeFalse();
  });
});
