import { loadStoryAssets, type StoryArtAssets } from '../inscricoes/inscricoes-story-card';
import {
  SORA_ASCENT,
  canvasToPng,
  drawCirclePhoto,
  drawTracked,
  loadPhotos,
  mono,
  monoBaseline,
  pill,
  roundRect,
  setLetterSpacing,
  sora,
  soraBaseline,
  trackedWidth,
  truncate,
  truncateTracked,
  type LoadedPhotos,
} from '../share/share-canvas';

/**
 * Card do destaque da categoria (R3 do canvas aprovado) em Stories (1080×1920) e Feed
 * (1080×1350): fundo escuro com moldura dourada, faixa laranja no topo, estrela (ou a foto do
 * vencedor com a estrela no canto), nome do prêmio, nome(s), categoria, selo e a marca.
 *
 * Todo texto que vem de dado passa por encolher E cortar: `fitFont` sozinho não garante encaixe
 * (ver `share-card-fitfont-nao-garante-encaixe`). Foto do Storage que falha (CORS, apagada,
 * lenta) cai na estrela, em silêncio.
 */

export type DestaqueCardFormat = 'stories' | 'feed';

export const DESTAQUE_CARD_WIDTH = 1080;

export const DESTAQUE_CARD_FORMATS: Readonly<Record<DestaqueCardFormat, { label: string; height: number }>> = {
  stories: { label: 'Stories', height: 1920 },
  feed: { label: 'Feed', height: 1350 },
};

export interface DestaqueCardWinner {
  name: string;
  photoUrl: string | null;
}

export interface DestaqueCardInput {
  /** "Copa Areia Dourada · 2027". */
  eventLabel: string;
  awardLabel: string;
  categoryName: string;
  winners: readonly DestaqueCardWinner[];
  sharedPrize: boolean;
}

const W = DESTAQUE_CARD_WIDTH;
const CONTENT_W = 860;
const BG = '#0B0B0C';
const ORANGE = '#FF6A1A';
const ORANGE_LIGHT = '#FF8A4A';
const GOLD = '#FFC94A';
const GOLD_FRAME = 'rgba(255, 201, 74, 0.5)';
const GOLD_TINT = 'rgba(255, 201, 74, 0.16)';
const TEXT = '#F4F4F5';
const MUTED = 'rgba(244, 244, 245, 0.62)';
const STAR_PATH = 'M12 3l2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8 6.6 19.7l1.1-6.1L3.2 9.4l6.1-.8z';

interface Geo {
  eventCenter: number;
  brandCenter: number;
  /** Escala do bloco central (o Feed é mais baixo). */
  scale: number;
}

const GEO: Record<DestaqueCardFormat, Geo> = {
  stories: { eventCenter: 190, brandCenter: 1730, scale: 1 },
  feed: { eventCenter: 140, brandCenter: 1220, scale: 0.8 },
};

// ── Texto ─────────────────────────────────────────────────────────────────────

/** Encolhe de `max` até `min` e corta o que ainda sobrar. Deixa `ctx.font` no tamanho final. */
function fit(ctx: CanvasRenderingContext2D, text: string, font: (size: number) => string, max: number, min: number, width: number): { text: string; size: number } {
  let size = max;
  ctx.font = font(size);
  while (size > min && ctx.measureText(text).width > width) {
    size -= 2;
    ctx.font = font(size);
  }
  return { text: truncate(ctx, text, width), size };
}

function centered(ctx: CanvasRenderingContext2D, text: string, baseline: number): void {
  ctx.textAlign = 'center';
  ctx.fillText(text, W / 2, baseline);
  ctx.textAlign = 'left';
}

function drawMonoCentered(ctx: CanvasRenderingContext2D, text: string, centerY: number, size: number, weight: number, color: string): void {
  ctx.font = mono(weight, size);
  const tracking = size * 0.16;
  const shown = truncateTracked(ctx, text.toLocaleUpperCase('pt-BR'), CONTENT_W, tracking);
  ctx.fillStyle = color;
  drawTracked(ctx, shown, W / 2 - trackedWidth(ctx, shown, tracking) / 2, monoBaseline(centerY, size), tracking);
}

/** Quebra em no máximo duas linhas equilibradas. */
function wrapTwoLines(ctx: CanvasRenderingContext2D, text: string, width: number): string[] {
  const words = text.trim().split(/\s+/);
  if (ctx.measureText(text).width <= width || words.length < 2) return [text.trim()];
  let best = [text.trim()];
  let bestWorst = Number.POSITIVE_INFINITY;
  for (let i = 1; i < words.length; i++) {
    const lines = [words.slice(0, i).join(' '), words.slice(i).join(' ')];
    const worst = Math.max(...lines.map((l) => ctx.measureText(l).width));
    if (worst < bestWorst) {
      bestWorst = worst;
      best = lines;
    }
  }
  return best;
}

/** Linhas de nome no MESMO tamanho: um vencedor quebra em até duas linhas; prêmio dividido
 *  empilha um nome por linha. */
function nameLayout(ctx: CanvasRenderingContext2D, winners: readonly DestaqueCardWinner[], scale: number): { lines: string[]; size: number } {
  const font = (s: number) => sora(800, s);
  const shared = winners.length > 1;
  const max = Math.round((shared ? 96 : 132) * scale);
  const min = Math.round((shared ? 56 : 84) * scale);
  const raw = shared ? winners.map((w) => w.name) : (() => {
    ctx.font = font(max);
    return wrapTwoLines(ctx, winners[0]?.name ?? '', CONTENT_W);
  })();
  const size = Math.min(...raw.map((l) => fit(ctx, l, font, max, min, CONTENT_W).size));
  ctx.font = font(size);
  return { lines: raw.map((l) => truncate(ctx, l, CONTENT_W)), size };
}

// ── Peças ─────────────────────────────────────────────────────────────────────

function drawBackground(ctx: CanvasRenderingContext2D, h: number): void {
  ctx.fillStyle = BG;
  ctx.fillRect(0, 0, W, h);
  ctx.strokeStyle = GOLD_FRAME;
  ctx.lineWidth = 4;
  roundRect(ctx, 30, 62, W - 60, h - 92, 56);
  ctx.stroke();
  ctx.fillStyle = ORANGE;
  ctx.fillRect(0, 0, W, 32);
}

function drawStar(ctx: CanvasRenderingContext2D, cx: number, cy: number, size: number, color: string): void {
  ctx.save();
  ctx.translate(cx - size / 2, cy - size / 2);
  ctx.scale(size / 24, size / 24);
  ctx.fillStyle = color;
  ctx.fill(new Path2D(STAR_PATH));
  ctx.restore();
}

/** Estrela num círculo dourado; com a foto do vencedor (só prêmio não dividido), a foto ocupa o
 *  círculo e a estrela vira um selo no canto. */
function drawBadge(ctx: CanvasRenderingContext2D, cy: number, r: number, photo: HTMLImageElement | null): void {
  const cx = W / 2;
  if (!photo) {
    ctx.fillStyle = GOLD_TINT;
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.fill();
    drawStar(ctx, cx, cy, r * 1.05, GOLD);
    return;
  }
  ctx.fillStyle = GOLD;
  ctx.beginPath();
  ctx.arc(cx, cy, r + 8, 0, Math.PI * 2);
  ctx.fill();
  drawCirclePhoto(ctx, photo, cx, cy, r);
  const br = r * 0.3;
  const bx = cx + r * 0.72;
  const by = cy + r * 0.72;
  ctx.fillStyle = BG;
  ctx.beginPath();
  ctx.arc(bx, by, br + 6, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = GOLD;
  ctx.beginPath();
  ctx.arc(bx, by, br, 0, Math.PI * 2);
  ctx.fill();
  drawStar(ctx, bx, by, br * 1.2, BG);
}

function drawSeal(ctx: CanvasRenderingContext2D, text: string, top: number, scale: number): void {
  const size = Math.round(32 * scale);
  const h = Math.round(76 * scale);
  ctx.font = mono(600, size);
  const tracking = size * 0.08;
  const label = text.toLocaleUpperCase('pt-BR');
  const tw = trackedWidth(ctx, label, tracking);
  const w = tw + 72 * scale;
  ctx.fillStyle = GOLD_TINT;
  pill(ctx, W / 2 - w / 2, top, w, h);
  ctx.fillStyle = GOLD;
  drawTracked(ctx, label, W / 2 - tw / 2, monoBaseline(top + h / 2, size), tracking);
}

function drawBrand(ctx: CanvasRenderingContext2D, assets: StoryArtAssets, centerY: number): void {
  const size = 40;
  const mark = 56;
  ctx.font = sora(800, size);
  setLetterSpacing(ctx, -0.8);
  const textW = ctx.measureText('nexaGO').width;
  const total = (assets.mark ? mark + 18 : 0) + textW;
  let x = W / 2 - total / 2;
  if (assets.mark) {
    ctx.drawImage(assets.mark, x, centerY - mark / 2, mark, mark);
    x += mark + 18;
  }
  const baseline = soraBaseline(centerY, size);
  ctx.textAlign = 'left';
  ctx.fillStyle = TEXT;
  ctx.fillText('nexa', x, baseline);
  ctx.fillStyle = ORANGE_LIGHT;
  ctx.fillText('GO', x + ctx.measureText('nexa').width, baseline);
  setLetterSpacing(ctx, 0);
}

// ── Entrada ───────────────────────────────────────────────────────────────────

/** Desenha o card num canvas de 1080 × `DESTAQUE_CARD_FORMATS[fmt].height`. Síncrono: quem chama
 *  já esperou as fontes/marca (`loadStoryAssets`) e as fotos. */
export function drawDestaqueCard(
  ctx: CanvasRenderingContext2D,
  input: DestaqueCardInput,
  fmt: DestaqueCardFormat,
  assets: StoryArtAssets,
  photos: LoadedPhotos,
): void {
  const h = DESTAQUE_CARD_FORMATS[fmt].height;
  const g = GEO[fmt];
  const s = g.scale;
  ctx.save();
  ctx.textBaseline = 'alphabetic';
  drawBackground(ctx, h);
  drawMonoCentered(ctx, input.eventLabel, g.eventCenter, 30, 500, MUTED);

  const single = input.winners.length === 1 ? input.winners[0] : undefined;
  const photo = single?.photoUrl ? (photos.get(single.photoUrl) ?? null) : null;
  const badgeR = Math.round(144 * s);
  const names = nameLayout(ctx, input.winners, s);
  const nameStep = names.size * 1.08;
  const awardSize = Math.round(38 * s);
  const categorySize = Math.round(46 * s);
  const sealH = Math.round(76 * s);
  const gap = (n: number) => Math.round(n * s);
  const blockH =
    badgeR * 2 + gap(64) + awardSize * 1.3 + gap(30) + nameStep * names.lines.length + gap(26) + categorySize * 1.3 + gap(44) + sealH;
  const areaTop = g.eventCenter + 60;
  const areaBottom = g.brandCenter - 70;
  let y = areaTop + Math.max(0, (areaBottom - areaTop - blockH) / 2);

  drawBadge(ctx, y + badgeR, badgeR, photo);
  y += badgeR * 2 + gap(64);
  drawMonoCentered(ctx, input.awardLabel, y + (awardSize * 1.3) / 2, awardSize, 600, GOLD);
  y += awardSize * 1.3 + gap(30);

  ctx.font = sora(800, names.size);
  ctx.fillStyle = TEXT;
  setLetterSpacing(ctx, -names.size * 0.02);
  names.lines.forEach((line, i) => centered(ctx, line, y + i * nameStep + SORA_ASCENT * names.size));
  setLetterSpacing(ctx, 0);
  y += nameStep * names.lines.length + gap(26);

  const category = fit(ctx, input.categoryName, (sz) => sora(500, sz), categorySize, Math.round(categorySize * 0.7), CONTENT_W);
  ctx.fillStyle = MUTED;
  centered(ctx, category.text, soraBaseline(y + (categorySize * 1.3) / 2, category.size));
  y += categorySize * 1.3 + gap(44);

  drawSeal(ctx, input.sharedPrize ? 'Prêmio dividido' : 'Eleito por votação', y, s);
  drawBrand(ctx, assets, g.brandCenter);
  ctx.restore();
}

/** O card em PNG, num canvas descartável. Nunca lança: qualquer falha (ou nenhum vencedor)
 *  vira `null`. */
export async function renderDestaqueCardPng(
  input: DestaqueCardInput,
  fmt: DestaqueCardFormat,
  deps: { assets?: StoryArtAssets; photos?: LoadedPhotos } = {},
): Promise<Blob | null> {
  if (input.winners.length === 0) return null;
  try {
    const [assets, photos] = await Promise.all([
      deps.assets ?? loadStoryAssets(),
      deps.photos ?? loadPhotos(input.winners.length === 1 ? [input.winners[0]!.photoUrl] : []),
    ]);
    const canvas = document.createElement('canvas');
    canvas.width = W;
    canvas.height = DESTAQUE_CARD_FORMATS[fmt].height;
    const ctx = canvas.getContext('2d');
    if (!ctx) return null;
    drawDestaqueCard(ctx, input, fmt, assets, photos);
    return await canvasToPng(canvas);
  } catch {
    return null;
  }
}
