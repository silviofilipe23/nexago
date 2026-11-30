/**
 * Primitivas das artes de compartilhar desenhadas em canvas (Stories das inscritas, pódio): fontes,
 * linhas de base, imagens e texto com encaixe garantido.
 *
 * As linhas de base saem das métricas das fontes (Sora: ascent .97 / descent .29; JetBrains Mono:
 * 1.02 / .30), reproduzindo onde o CSS dos protótipos põe cada texto.
 */

export const sora = (weight: number, size: number): string =>
  `${weight} ${size}px "Sora", system-ui, sans-serif`;
export const mono = (weight: number, size: number): string =>
  `${weight} ${size}px "JetBrains Mono", ui-monospace, monospace`;

export const SORA_ASCENT = 0.97;
export const SORA_LINE = 1.26;
export const MONO_ASCENT = 1.02;
export const MONO_LINE = 1.32;

/** Linha de base de um texto centrado verticalmente em `centerY` (como o `align-items: center`
 *  do protótipo faz com a caixa de linha). */
export function soraBaseline(centerY: number, size: number): number {
  return centerY - (SORA_LINE * size) / 2 + SORA_ASCENT * size;
}

export function monoBaseline(centerY: number, size: number): number {
  return centerY - (MONO_LINE * size) / 2 + MONO_ASCENT * size;
}

/** Imagens do mesmo domínio (não sujam o canvas). Falhar em carregar resolve `null`: a arte sai
 *  sem a textura ou sem a marca, mas sai. */
export function loadImage(src: string): Promise<HTMLImageElement | null> {
  return new Promise((resolve) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = src;
  });
}

/** Foto que demora mais que isso sai com as iniciais — a arte não fica presa esperando. */
const PHOTO_TIMEOUT_MS = 8000;

const photoCache = new Map<string, Promise<HTMLImageElement | null>>();

/** Foto do Storage: precisa de `crossOrigin` — sem ele o canvas fica "sujo" e o PNG não sai.
 *  Bucket sem CORS, foto apagada ou lenta resolve `null` e o avatar cai nas iniciais, em
 *  silêncio. A falha também fica no cache: redesenhar a cada ajuste não espera de novo. */
export function loadPhoto(url: string): Promise<HTMLImageElement | null> {
  let promise = photoCache.get(url);
  if (!promise) {
    promise = new Promise((resolve) => {
      const img = new Image();
      img.crossOrigin = 'anonymous';
      const timer = setTimeout(() => resolve(null), PHOTO_TIMEOUT_MS);
      img.onload = () => {
        clearTimeout(timer);
        resolve(img);
      };
      img.onerror = () => {
        clearTimeout(timer);
        resolve(null);
      };
      img.src = url;
    });
    photoCache.set(url, promise);
  }
  return promise;
}

/** Fotos já carregadas, por URL. */
export type LoadedPhotos = ReadonlyMap<string, HTMLImageElement>;

/** Várias fotos em paralelo; as que falham ficam fora do mapa. */
export async function loadPhotos(urls: readonly (string | null)[]): Promise<LoadedPhotos> {
  const unique = [...new Set(urls.filter((u): u is string => !!u))];
  const loaded = await Promise.all(unique.map(async (url) => [url, await loadPhoto(url)] as const));
  return new Map(loaded.filter((pair): pair is [string, HTMLImageElement] => pair[1] !== null));
}

/** Espaçamento entre letras desenhado letra a letra — só para a fonte mono, onde não existe
 *  kerning a perder. `letterSpacing` do canvas ainda não é universal. */
export function trackedWidth(ctx: CanvasRenderingContext2D, text: string, spacing: number): number {
  const chars = [...text];
  if (chars.length === 0) return 0;
  return chars.reduce((sum, c) => sum + ctx.measureText(c).width, 0) + spacing * (chars.length - 1);
}

export function drawTracked(
  ctx: CanvasRenderingContext2D,
  text: string,
  x: number,
  y: number,
  spacing: number,
): void {
  ctx.textAlign = 'left';
  let cur = x;
  for (const c of text) {
    ctx.fillText(c, cur, y);
    cur += ctx.measureText(c).width + spacing;
  }
}

/** Corta com reticências até caber — a garantia de encaixe que reduzir a fonte não dá. */
export function truncateTracked(
  ctx: CanvasRenderingContext2D,
  text: string,
  maxWidth: number,
  spacing: number,
): string {
  if (trackedWidth(ctx, text, spacing) <= maxWidth) return text;
  let chars = [...text];
  while (
    chars.length > 1 &&
    trackedWidth(ctx, `${chars.join('').trimEnd()}…`, spacing) > maxWidth
  ) {
    chars = chars.slice(0, -1);
  }
  return `${chars.join('').trimEnd()}…`;
}

export function truncate(ctx: CanvasRenderingContext2D, text: string, maxWidth: number): string {
  return truncateTracked(ctx, text, maxWidth, 0);
}

/** Tracking negativo das fontes de display (Sora) onde o navegador suporta — com kerning. */
export function setLetterSpacing(ctx: CanvasRenderingContext2D, px: number): void {
  if ('letterSpacing' in ctx)
    (ctx as CanvasRenderingContext2D & { letterSpacing: string }).letterSpacing = `${px}px`;
}

export function pill(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number): void {
  roundRect(ctx, x, y, w, h, h / 2);
  ctx.fill();
}

/** Caminho de um retângulo arredondado (sem preencher). */
export function roundRect(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  w: number,
  h: number,
  r: number,
): void {
  const radius = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + radius, y);
  ctx.arcTo(x + w, y, x + w, y + h, radius);
  ctx.arcTo(x + w, y + h, x, y + h, radius);
  ctx.arcTo(x, y + h, x, y, radius);
  ctx.arcTo(x, y, x + w, y, radius);
  ctx.closePath();
}

/** A marca pintada de uma cor chapada (`source-in`) — a laranja some em fundo laranja. */
export function tintedMark(img: HTMLImageElement, color: string): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = img.naturalWidth;
  canvas.height = img.naturalHeight;
  const c = canvas.getContext('2d');
  if (c) {
    c.drawImage(img, 0, 0);
    c.globalCompositeOperation = 'source-in';
    c.fillStyle = color;
    c.fillRect(0, 0, canvas.width, canvas.height);
  }
  return canvas;
}

/** Foto recortada no círculo, preenchendo-o (como `object-fit: cover`). */
export function drawCirclePhoto(
  ctx: CanvasRenderingContext2D,
  img: HTMLImageElement,
  cx: number,
  cy: number,
  r: number,
): void {
  const d = r * 2;
  const scale = Math.max(d / img.naturalWidth, d / img.naturalHeight);
  const w = img.naturalWidth * scale;
  const h = img.naturalHeight * scale;
  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.clip();
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(img, cx - w / 2, cy - h / 2, w, h);
  ctx.restore();
}

/** Canvas → PNG. `null` quando o navegador não gera (canvas sujo, memória). */
export function canvasToPng(canvas: HTMLCanvasElement): Promise<Blob | null> {
  return new Promise((resolve) => canvas.toBlob((blob) => resolve(blob), 'image/png'));
}
