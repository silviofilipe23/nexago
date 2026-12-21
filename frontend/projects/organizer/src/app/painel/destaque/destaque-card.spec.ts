import type { StoryArtAssets } from '../inscricoes/inscricoes-story-card';
import { DESTAQUE_CARD_FORMATS, drawDestaqueCard, renderDestaqueCardPng, type DestaqueCardInput } from './destaque-card';

const NO_ASSETS: StoryArtAssets = { background: null, mark: null };

function input(extra: Partial<DestaqueCardInput> = {}): DestaqueCardInput {
  return {
    eventLabel: 'Copa Areia Dourada · 2027',
    awardLabel: 'Melhor jogador da competição',
    categoryName: 'Iniciante Masculino',
    winners: [{ name: 'Rafael Moura', photoUrl: null }],
    sharedPrize: false,
    ...extra,
  };
}

async function size(blob: Blob | null): Promise<number[]> {
  const bitmap = await createImageBitmap(blob!);
  return [bitmap.width, bitmap.height];
}

function pixel(ctx: CanvasRenderingContext2D, x: number, y: number): number[] {
  return [...ctx.getImageData(x, y, 1, 1).data.slice(0, 4)];
}

describe('card do destaque (canvas)', () => {
  it('Stories sai em PNG 1080×1920', async () => {
    const blob = await renderDestaqueCardPng(input(), 'stories', { assets: NO_ASSETS });
    expect(blob?.type).toBe('image/png');
    expect(await size(blob)).toEqual([1080, 1920]);
  });

  it('Feed sai em PNG 1080×1350', async () => {
    const blob = await renderDestaqueCardPng(input(), 'feed', { assets: NO_ASSETS });
    expect(blob?.type).toBe('image/png');
    expect(await size(blob)).toEqual([1080, 1350]);
  });

  it('prêmio dividido com nomes longos e foto quebrada ainda gera o PNG', async () => {
    const blob = await renderDestaqueCardPng(
      input({
        sharedPrize: true,
        winners: [
          { name: 'Maria Eduarda Albuquerque de Souza Figueiredo', photoUrl: 'data:image/png;base64,naoeimagem' },
          { name: 'Ana Clara Bittencourt', photoUrl: null },
        ],
      }),
      'stories',
      { assets: NO_ASSETS },
    );
    expect(await size(blob)).toEqual([1080, 1920]);
  });

  it('fundo opaco nos cantos e a faixa laranja no topo', () => {
    const canvas = document.createElement('canvas');
    canvas.width = 1080;
    canvas.height = DESTAQUE_CARD_FORMATS.stories.height;
    const ctx = canvas.getContext('2d')!;
    drawDestaqueCard(ctx, input(), 'stories', NO_ASSETS, new Map());
    for (const [x, y] of [[2, 1917], [1077, 1917], [540, 1900]]) expect(pixel(ctx, x!, y!)[3]).toBe(255);
    expect(pixel(ctx, 540, 10)).toEqual([255, 106, 26, 255]);
  });

  it('sem vencedor não gera card (null)', async () => {
    expect(await renderDestaqueCardPng(input({ winners: [] }), 'stories', { assets: NO_ASSETS })).toBeNull();
  });

  it('nunca lança: devolve null quando o canvas falha', async () => {
    spyOn(HTMLCanvasElement.prototype, 'getContext').and.returnValue(null);
    expect(await renderDestaqueCardPng(input(), 'stories', { assets: NO_ASSETS })).toBeNull();
  });
});
