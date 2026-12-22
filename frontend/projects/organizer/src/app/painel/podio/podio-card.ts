import { loadStoryAssets, type StoryArtAssets } from '../inscricoes/inscricoes-story-card';
import {
  MONO_ASCENT,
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
  tintedMark,
  trackedWidth,
  truncate,
  truncateTracked,
  type LoadedPhotos,
} from '../share/share-canvas';
import type { PodioCard, PodioPlace, PodioPlaceNumber, PodioPlayer, PodioTeam } from './podio';

/**
 * Artes do pódio de uma categoria em três layouts, cada um em dois formatos — Stories
 * (1080×1920) e Feed (1080×1350, o 4:5 do Instagram):
 *
 * - **Pódio**: os três degraus, com o campeão no alto do meio — fundo escuro com a textura.
 * - **Campeões**: o campeão ocupa a arte (fotos grandes, nomes e placar da final); 2º e 3º num
 *   painel no rodapé — fundo laranja.
 * - **Classificação**: lista editorial com os números gigantes 1-2-3 — fundo claro.
 *
 * A largura é a mesma nos dois formatos; o que muda é a altura. Cada layout lê as posições
 * verticais de uma tabela por formato (`*_GEO`) — o Feed não é o Stories encolhido: o título
 * perde altura e o pódio sobe, mas nome e rosto continuam do tamanho de leitura no celular.
 *
 * Todo texto que depende de dado (nome de torneio, categoria, atletas) passa por encolher E
 * cortar: `fitFont` sozinho não garante encaixe (ver `share-card-fitfont-nao-garante-encaixe`).
 */

export const PODIO_WIDTH = 1080;

export type PodioFormat = 'stories' | 'feed';

export const PODIO_FORMATS: Readonly<Record<PodioFormat, { label: string; height: number; caption: string }>> = {
  stories: { label: 'Stories', height: 1920, caption: '1080 × 1920 · Stories' },
  feed: { label: 'Feed', height: 1350, caption: '1080 × 1350 · Feed 4:5' },
};

export type PodioLayout = 'podio' | 'campeoes' | 'classificacao';

export const PODIO_LAYOUTS: readonly { id: PodioLayout; label: string; hint: string }[] = [
  { id: 'podio', label: 'Pódio', hint: 'Os três degraus, campeão no alto' },
  { id: 'campeoes', label: 'Campeões', hint: 'Campeão em destaque, pódio no rodapé' },
  { id: 'classificacao', label: 'Classificação', hint: 'Lista com os números 1-2-3' },
];

const W = PODIO_WIDTH;
const LEFT = 80;
const RIGHT = W - 80;
const CONTENT_W = RIGHT - LEFT;

interface Medal {
  main: string;
  light: string;
}

/** Ouro, prata e bronze sobre fundo escuro (os mesmos do telão de campeões). */
const MEDALS_DARK: Record<PodioPlaceNumber, Medal> = {
  1: { main: '#F4C543', light: '#FFE89A' },
  2: { main: '#C9CCD3', light: '#EEF0F3' },
  3: { main: '#C8804A', light: '#E9B98D' },
};

/** No fundo claro, o ouro e a prata do escuro somem — tons mais densos. */
const MEDALS_LIGHT: Record<PodioPlaceNumber, Medal> = {
  1: { main: '#C9921A', light: '#E8B53A' },
  2: { main: '#8B9099', light: '#A9AEB6' },
  3: { main: '#A9632F', light: '#C8804A' },
};

const ORANGE = '#FF6A1A';
const INK = '#0A0A0A';
const DARK_BG = '#050505';
const CREAM = '#F3EEE6';

// ── Texto ─────────────────────────────────────────────────────────────────────

/** Encolhe de `max` até `min` e corta o que ainda sobrar. Deixa `ctx.font` no tamanho final. */
function fit(
  ctx: CanvasRenderingContext2D,
  text: string,
  font: (size: number) => string,
  max: number,
  min: number,
  width: number,
): { text: string; size: number } {
  let size = max;
  ctx.font = font(size);
  while (size > min && ctx.measureText(text).width > width) {
    size -= 2;
    ctx.font = font(size);
  }
  return { text: truncate(ctx, text, width), size };
}

function centeredText(ctx: CanvasRenderingContext2D, text: string, cx: number, baseline: number): void {
  ctx.textAlign = 'center';
  ctx.fillText(text, cx, baseline);
  ctx.textAlign = 'left';
}

/** Linhas de nome de uma equipe: um atleta por linha na dupla; o nome da equipe (ou todos
 *  juntos) do trio em diante. */
function nameLines(team: PodioTeam): string[] {
  if (team.players.length >= 1 && team.players.length <= 2) return team.players.map((p) => p.name);
  return [team.label];
}

/** Nomes centrados, um por linha, todos no MESMO tamanho (o menor que couber). */
function drawCenteredNames(
  ctx: CanvasRenderingContext2D,
  lines: readonly string[],
  cx: number,
  top: number,
  opts: { max: number; min: number; width: number; weight: number; color: string; lineH: number },
): number {
  let size = opts.max;
  for (const line of lines) size = Math.min(size, fit(ctx, line, (s) => sora(opts.weight, s), opts.max, opts.min, opts.width).size);
  ctx.font = sora(opts.weight, size);
  ctx.fillStyle = opts.color;
  setLetterSpacing(ctx, -size * 0.01);
  const step = size * opts.lineH;
  lines.forEach((line, i) => centeredText(ctx, truncate(ctx, line, opts.width), cx, top + i * step + SORA_ASCENT * size));
  setLetterSpacing(ctx, 0);
  return lines.length * step;
}

function drawMonoLine(
  ctx: CanvasRenderingContext2D,
  text: string,
  x: number,
  baseline: number,
  opts: { size: number; weight?: number; color: string; width: number; align?: 'left' | 'right' | 'center' },
): void {
  ctx.font = mono(opts.weight ?? 500, opts.size);
  const tracking = opts.size * 0.2;
  const shown = truncateTracked(ctx, text, opts.width, tracking);
  const w = trackedWidth(ctx, shown, tracking);
  const startX = opts.align === 'right' ? x - w : opts.align === 'center' ? x - w / 2 : x;
  ctx.fillStyle = opts.color;
  drawTracked(ctx, shown, startX, baseline, tracking);
}

// ── Avatares ──────────────────────────────────────────────────────────────────

interface FaceStyle {
  ring: string;
  ringW: number;
  fill: string;
  fg: string;
}

function drawFace(
  ctx: CanvasRenderingContext2D,
  player: PodioPlayer,
  cx: number,
  cy: number,
  r: number,
  style: FaceStyle,
  photos: LoadedPhotos,
): void {
  ctx.fillStyle = style.ring;
  ctx.beginPath();
  ctx.arc(cx, cy, r + style.ringW, 0, Math.PI * 2);
  ctx.fill();
  const photo = player.photoUrl ? photos.get(player.photoUrl) : undefined;
  if (photo) {
    drawCirclePhoto(ctx, photo, cx, cy, r);
    return;
  }
  ctx.fillStyle = style.fill;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  const size = Math.round(r * 0.62);
  ctx.font = sora(700, size);
  ctx.fillStyle = style.fg;
  centeredText(ctx, player.initials, cx, soraBaseline(cy, size));
}

const MAX_FACES = 4;
/** Distância entre centros, em raios: 1.62 deixa ~0.38r de sobreposição — o rosto não some. */
const FACE_STEP = 1.62;

function facesOf(team: PodioTeam): PodioPlayer[] {
  if (team.players.length > 0) return team.players.slice(0, MAX_FACES);
  const initials = team.label.trim().charAt(0).toLocaleUpperCase('pt-BR');
  return [{ name: team.label, initials, photoUrl: null }];
}

/** Raio que cabe `n` rostos sobrepostos em `maxWidth`, sem passar de `maxR`. */
function faceRadius(n: number, maxR: number, maxWidth: number): number {
  return Math.min(maxR, maxWidth / (2 + (n - 1) * FACE_STEP));
}

/** Rostos sobrepostos centrados em `cx`; o da esquerda fica por cima. Devolve o raio usado. */
function drawFaceRow(
  ctx: CanvasRenderingContext2D,
  team: PodioTeam,
  cx: number,
  cy: number,
  maxR: number,
  maxWidth: number,
  style: FaceStyle,
  photos: LoadedPhotos,
): number {
  const faces = facesOf(team);
  const r = faceRadius(faces.length, maxR, maxWidth);
  const step = r * FACE_STEP;
  const first = cx - ((faces.length - 1) * step) / 2;
  for (let i = faces.length - 1; i >= 0; i--) drawFace(ctx, faces[i]!, first + i * step, cy, r, style, photos);
  return r;
}

/** Rostos alinhados à esquerda (linhas das listas). Devolve a largura ocupada. */
function drawFaceRowLeft(
  ctx: CanvasRenderingContext2D,
  team: PodioTeam,
  x: number,
  cy: number,
  r: number,
  style: FaceStyle,
  photos: LoadedPhotos,
): number {
  const faces = facesOf(team);
  const step = r * FACE_STEP;
  for (let i = faces.length - 1; i >= 0; i--) drawFace(ctx, faces[i]!, x + r + i * step, cy, r, style, photos);
  return r * 2 + (faces.length - 1) * step;
}

// ── Peças comuns ──────────────────────────────────────────────────────────────

function drawBrand(
  ctx: CanvasRenderingContext2D,
  assets: StoryArtAssets,
  colors: { nexa: string; go: string; markTint: string | null },
  top: number,
): void {
  const size = 52;
  let x = LEFT;
  if (assets.mark) {
    ctx.drawImage(colors.markTint ? tintedMark(assets.mark, colors.markTint) : assets.mark, x, top, size, size);
    x += size + 16;
  }
  ctx.font = sora(700, 38);
  ctx.textAlign = 'left';
  setLetterSpacing(ctx, -0.76);
  const baseline = soraBaseline(top + size / 2, 38);
  ctx.fillStyle = colors.nexa;
  ctx.fillText('nexa', x, baseline);
  ctx.fillStyle = colors.go;
  ctx.fillText('GO', x + ctx.measureText('nexa').width, baseline);
  setLetterSpacing(ctx, 0);
}

function placeOf(card: PodioCard, place: PodioPlaceNumber): PodioPlace | null {
  return card.places.find((p) => p.place === place && p.teams.length > 0) ?? null;
}

function detailsOf(card: PodioCard): string {
  return [card.dateLabel, card.location].filter((v): v is string => !!v?.trim()).join(' · ');
}

/** Placar da final numa linha: "FINAL" em destaque + "2 × 1 · 21-18  19-21  15-12". */
function drawFinalLine(
  ctx: CanvasRenderingContext2D,
  card: PodioCard,
  x: number,
  baseline: number,
  colors: { label: string; text: string },
): void {
  ctx.font = mono(700, 26);
  const label = 'FINAL';
  const labelW = trackedWidth(ctx, label, 5.2);
  drawMonoLine(ctx, label, x, baseline, { size: 26, weight: 700, color: colors.label, width: labelW + 1 });
  drawMonoLine(ctx, card.finalLabel, x + labelW + 24, baseline, {
    size: 26,
    weight: 500,
    color: colors.text,
    width: RIGHT - x - labelW - 24,
  });
}

/** Rodapé com data e local. */
function drawDetailsFooter(ctx: CanvasRenderingContext2D, card: PodioCard, baseline: number, color: string): void {
  const details = detailsOf(card).toLocaleUpperCase('pt-BR');
  if (!details) return;
  drawMonoLine(ctx, details, W / 2, baseline, { size: 24, color, width: CONTENT_W, align: 'center' });
}

// ── Cabeçalho comum ───────────────────────────────────────────────────────────

/** Topo da marca e linha de base do nome do torneio — o que todo layout tem no alto. */
interface HeaderGeo {
  brandTop: number;
  eventTop: number;
}

const HEADER_GEO: Record<PodioFormat, HeaderGeo> = {
  stories: { brandTop: 150, eventTop: 300 },
  feed: { brandTop: 72, eventTop: 172 },
};

function drawSportLabel(ctx: CanvasRenderingContext2D, card: PodioCard, brandTop: number, color: string): void {
  drawMonoLine(ctx, card.sportLabel.toLocaleUpperCase('pt-BR'), RIGHT, monoBaseline(brandTop + 26, 24), {
    size: 24,
    color,
    width: 380,
    align: 'right',
  });
}

// ── Layout 1 · Pódio ──────────────────────────────────────────────────────────

function drawDarkBackground(ctx: CanvasRenderingContext2D, assets: StoryArtAssets, h: number): void {
  ctx.fillStyle = DARK_BG;
  ctx.fillRect(0, 0, W, h);
  const img = assets.background;
  let opaqueAt = 0.4;
  if (img) {
    const imgH = (W * img.naturalHeight) / img.naturalWidth;
    ctx.globalAlpha = 0.9;
    ctx.drawImage(img, 0, 0, W, imgH);
    ctx.globalAlpha = 1;
    opaqueAt = Math.min(0.55, imgH / h);
  }
  const fade = ctx.createLinearGradient(0, 0, 0, h);
  fade.addColorStop(0, 'rgba(5, 5, 5, 0.5)');
  fade.addColorStop(Math.min(0.26, opaqueAt * 0.8), 'rgba(5, 5, 5, 0.85)');
  fade.addColorStop(opaqueAt, DARK_BG);
  fade.addColorStop(1, DARK_BG);
  ctx.fillStyle = fade;
  ctx.fillRect(0, 0, W, h);
}

interface Step {
  place: PodioPlaceNumber;
  x: number;
  top: number;
}

/** Medidas de uma equipe acima do degrau. */
interface AboveStepOpts {
  maxR: number;
  faceWidth: number;
  nameMax: number;
  nameMin: number;
  nameWidth: number;
}

interface PodioGeo {
  titleSize: number;
  titleTop: number;
  catTop: number;
  catMax: number;
  glowY: number;
  glowR: number;
  stepBottom: number;
  /** Topo de cada degrau (o x é o mesmo nos dois formatos). */
  stepTops: Record<PodioPlaceNumber, number>;
  /** Tamanho do número no degrau: 1º e os outros. */
  numFirst: number;
  numOther: number;
  first: AboveStepOpts;
  second: AboveStepOpts;
  third: AboveStepOpts;
  thirdPair: AboveStepOpts;
  footer: number;
}

const PODIO_GEO: Record<PodioFormat, PodioGeo> = {
  stories: {
    titleSize: 200,
    titleTop: 370,
    catTop: 600,
    catMax: 64,
    glowY: 1060,
    glowR: 520,
    stepBottom: 1700,
    stepTops: { 1: 1270, 2: 1400, 3: 1480 },
    numFirst: 168,
    numOther: 132,
    first: { maxR: 132, faceWidth: 470, nameMax: 44, nameMin: 30, nameWidth: 380 },
    second: { maxR: 76, faceWidth: 280, nameMax: 32, nameMin: 24, nameWidth: 290 },
    third: { maxR: 68, faceWidth: 280, nameMax: 30, nameMin: 22, nameWidth: 290 },
    thirdPair: { maxR: 46, faceWidth: 240, nameMax: 24, nameMin: 20, nameWidth: 290 },
    footer: 1800,
  },
  feed: {
    titleSize: 140,
    titleTop: 240,
    catTop: 388,
    catMax: 50,
    glowY: 760,
    glowR: 420,
    stepBottom: 1232,
    stepTops: { 1: 1000, 2: 1090, 3: 1140 },
    numFirst: 128,
    numOther: 100,
    first: { maxR: 104, faceWidth: 420, nameMax: 40, nameMin: 28, nameWidth: 380 },
    second: { maxR: 62, faceWidth: 260, nameMax: 28, nameMin: 22, nameWidth: 290 },
    third: { maxR: 56, faceWidth: 260, nameMax: 26, nameMin: 20, nameWidth: 290 },
    thirdPair: { maxR: 38, faceWidth: 220, nameMax: 22, nameMin: 18, nameWidth: 290 },
    footer: 1300,
  },
};

const STEP_W = 300;
const STEP_X: Record<PodioPlaceNumber, number> = { 1: 390, 2: 70, 3: 710 };

function drawStep(ctx: CanvasRenderingContext2D, step: Step, bottom: number, numSize: number, filled: boolean): void {
  const medal = MEDALS_DARK[step.place];
  const h = bottom - step.top;
  const body = ctx.createLinearGradient(0, step.top, 0, bottom);
  body.addColorStop(0, filled ? '#1C1C22' : '#121215');
  body.addColorStop(1, '#0B0B0D');
  ctx.fillStyle = body;
  roundRect(ctx, step.x, step.top, STEP_W, h + 24, 22);
  ctx.fill();
  ctx.fillStyle = filled ? medal.main : 'rgba(255, 255, 255, 0.12)';
  roundRect(ctx, step.x, step.top, STEP_W, 10, 5);
  ctx.fill();

  ctx.font = sora(800, numSize);
  setLetterSpacing(ctx, -numSize * 0.03);
  if (filled) {
    const grad = ctx.createLinearGradient(0, step.top + 30, 0, step.top + 30 + numSize);
    grad.addColorStop(0, medal.light);
    grad.addColorStop(1, medal.main);
    ctx.fillStyle = grad;
  } else {
    ctx.fillStyle = 'rgba(255, 255, 255, 0.10)';
  }
  const pad = numSize > 120 ? 40 : 28;
  centeredText(ctx, `${step.place}º`, step.x + STEP_W / 2, step.top + pad + SORA_ASCENT * numSize * 0.82);
  setLetterSpacing(ctx, 0);
}

/** Uma equipe acima do degrau: rostos + nomes, com o pé dos nomes em `bottom`. Devolve o topo. */
function drawTeamAboveStep(
  ctx: CanvasRenderingContext2D,
  team: PodioTeam,
  cx: number,
  bottom: number,
  opts: AboveStepOpts & { ring: string },
  photos: LoadedPhotos,
): number {
  const lines = nameLines(team);
  const lineH = 1.16;
  // Mede antes de desenhar: o bloco de nomes cresce para cima a partir do degrau.
  let size = opts.nameMax;
  for (const line of lines) size = Math.min(size, fit(ctx, line, (s) => sora(700, s), opts.nameMax, opts.nameMin, opts.nameWidth).size);
  const namesH = lines.length * size * lineH;
  const namesTop = bottom - namesH;
  drawCenteredNames(ctx, lines, cx, namesTop, {
    max: size,
    min: size,
    width: opts.nameWidth,
    weight: 700,
    color: '#F4F4F5',
    lineH,
  });
  const faces = facesOf(team);
  const r = faceRadius(faces.length, opts.maxR, opts.faceWidth);
  const cy = namesTop - 22 - r;
  drawFaceRow(ctx, team, cx, cy, opts.maxR, opts.faceWidth, { ring: opts.ring, ringW: 6, fill: '#22222A', fg: '#F4F4F5' }, photos);
  return cy - r;
}

function drawPodioLayout(ctx: CanvasRenderingContext2D, card: PodioCard, fmt: PodioFormat, assets: StoryArtAssets, photos: LoadedPhotos): void {
  const g = PODIO_GEO[fmt];
  const head = HEADER_GEO[fmt];
  drawDarkBackground(ctx, assets, PODIO_FORMATS[fmt].height);

  // Brilho dourado atrás do campeão.
  const glow = ctx.createRadialGradient(540, g.glowY, 40, 540, g.glowY, g.glowR);
  glow.addColorStop(0, 'rgba(244, 197, 67, 0.22)');
  glow.addColorStop(1, 'rgba(244, 197, 67, 0)');
  ctx.fillStyle = glow;
  ctx.fillRect(0, g.glowY - g.glowR, W, g.glowR * 2);

  drawBrand(ctx, assets, { nexa: '#F4F4F5', go: ORANGE, markTint: null }, head.brandTop);
  drawSportLabel(ctx, card, head.brandTop, 'rgba(244, 244, 245, 0.62)');

  drawMonoLine(ctx, card.eventName.toLocaleUpperCase('pt-BR'), LEFT, head.eventTop + MONO_ASCENT * 28, {
    size: 28,
    color: 'rgba(244, 244, 245, 0.62)',
    width: CONTENT_W,
  });
  ctx.font = sora(800, g.titleSize);
  setLetterSpacing(ctx, -g.titleSize * 0.04);
  ctx.fillStyle = '#F4F4F5';
  ctx.fillText('PÓDIO', LEFT - 6, g.titleTop + 0.82 * g.titleSize);
  setLetterSpacing(ctx, 0);
  const cat = fit(ctx, card.categoryName, (s) => sora(700, s), g.catMax, 34, CONTENT_W);
  ctx.fillStyle = ORANGE;
  ctx.fillText(cat.text, LEFT, g.catTop + SORA_ASCENT * cat.size);
  drawFinalLine(ctx, card, LEFT, g.catTop + cat.size * 1.26 + 32 + MONO_ASCENT * 26, { label: ORANGE, text: 'rgba(244, 244, 245, 0.78)' });

  const third = placeOf(card, 3);
  for (const place of [2, 1, 3] as const) {
    const step = { place, x: STEP_X[place], top: g.stepTops[place] };
    drawStep(ctx, step, g.stepBottom, place === 1 ? g.numFirst : g.numOther, place !== 3 || third != null);
  }

  const first = placeOf(card, 1);
  const second = placeOf(card, 2);
  if (first) {
    drawTeamAboveStep(ctx, first.teams[0]!, 540, g.stepTops[1] - 28, { ...g.first, ring: MEDALS_DARK[1].main }, photos);
  }
  if (second) {
    drawTeamAboveStep(ctx, second.teams[0]!, 220, g.stepTops[2] - 24, { ...g.second, ring: MEDALS_DARK[2].main }, photos);
  }
  if (third) {
    const teams = third.teams.slice(0, 2);
    if (teams.length === 1) {
      drawTeamAboveStep(ctx, teams[0]!, 860, g.stepTops[3] - 24, { ...g.third, ring: MEDALS_DARK[3].main }, photos);
    } else {
      // Dois 3º (sem disputa de 3º lugar): empilhados, menores.
      const opts = { ...g.thirdPair, ring: MEDALS_DARK[3].main };
      const topOfLower = drawTeamAboveStep(ctx, teams[1]!, 860, g.stepTops[3] - 20, opts, photos);
      drawTeamAboveStep(ctx, teams[0]!, 860, topOfLower - 22, opts, photos);
    }
  }

  drawDetailsFooter(ctx, card, g.footer, 'rgba(244, 244, 245, 0.62)');
}

// ── Layout 2 · Campeões ───────────────────────────────────────────────────────

function drawOrangeBackground(ctx: CanvasRenderingContext2D, h: number): void {
  ctx.fillStyle = ORANGE;
  ctx.fillRect(0, 0, W, h);
  // Faixas finas a -52° (as mesmas do tema laranja do Stories).
  ctx.save();
  ctx.translate(W / 2, h / 2);
  ctx.rotate((-52 * Math.PI) / 180);
  ctx.fillStyle = 'rgba(10, 10, 10, 0.05)';
  const reach = Math.hypot(W, h);
  for (let y = -reach; y < reach; y += 110) ctx.fillRect(-reach, y, reach * 2, 3);
  ctx.restore();
}

interface CampeoesGeo {
  titleMax: number;
  titleTop: number;
  catTop: number;
  catMax: number;
  areaTop: number;
  maxR: number;
  namesSize: number;
  rowH: number;
  rowFaceR: number;
  panelPad: number;
  footer: number;
}

const CAMPEOES_GEO: Record<PodioFormat, CampeoesGeo> = {
  stories: {
    titleMax: 176,
    titleTop: 372,
    catTop: 560,
    catMax: 52,
    areaTop: 700,
    maxR: 196,
    namesSize: 60,
    rowH: 92,
    rowFaceR: 30,
    panelPad: 30,
    footer: 1830,
  },
  feed: {
    titleMax: 140,
    titleTop: 238,
    catTop: 386,
    catMax: 44,
    areaTop: 466,
    maxR: 132,
    namesSize: 50,
    rowH: 76,
    rowFaceR: 26,
    panelPad: 20,
    footer: 1306,
  },
};

function drawPanelRow(
  ctx: CanvasRenderingContext2D,
  place: PodioPlaceNumber,
  team: PodioTeam,
  top: number,
  g: CampeoesGeo,
  photos: LoadedPhotos,
): void {
  const x = 104;
  const right = W - 104;
  const cy = top + g.rowH / 2;
  const medal = MEDALS_DARK[place];
  const numSize = g.rowH > 80 ? 44 : 38;
  ctx.font = sora(800, numSize);
  ctx.fillStyle = medal.main;
  ctx.textAlign = 'left';
  ctx.fillText(`${place}º`, x, soraBaseline(cy, numSize));
  const facesX = x + 92;
  const facesW = drawFaceRowLeft(ctx, team, facesX, cy, g.rowFaceR, { ring: INK, ringW: 4, fill: '#2B2B34', fg: '#F4F4F5' }, photos);
  const nameX = facesX + facesW + 22;
  const name = fit(ctx, team.label, (s) => sora(700, s), g.rowH > 80 ? 34 : 30, 22, right - nameX);
  ctx.fillStyle = '#F4F4F5';
  ctx.fillText(name.text, nameX, soraBaseline(cy, name.size));
}

/** "CAMPEÕES", ou o título do formato em que o campeão é um atleta ("RAINHA DA PRAIA"). */
function championHeading(card: PodioCard): string {
  return card.championTitle?.toLocaleUpperCase('pt-BR') ?? 'CAMPEÕES';
}

function drawCampeoesLayout(ctx: CanvasRenderingContext2D, card: PodioCard, fmt: PodioFormat, assets: StoryArtAssets, photos: LoadedPhotos): void {
  const g = CAMPEOES_GEO[fmt];
  const head = HEADER_GEO[fmt];
  drawOrangeBackground(ctx, PODIO_FORMATS[fmt].height);
  drawBrand(ctx, assets, { nexa: INK, go: INK, markTint: INK }, head.brandTop);
  drawSportLabel(ctx, card, head.brandTop, 'rgba(10, 10, 10, 0.66)');

  drawMonoLine(ctx, card.eventName.toLocaleUpperCase('pt-BR'), W / 2, head.eventTop + MONO_ASCENT * 28, {
    size: 28,
    color: 'rgba(10, 10, 10, 0.66)',
    width: CONTENT_W,
    align: 'center',
  });
  const title = fit(ctx, championHeading(card), (s) => sora(800, s), g.titleMax, 64, CONTENT_W + 20);
  ctx.font = sora(800, title.size);
  setLetterSpacing(ctx, -title.size * 0.035);
  ctx.fillStyle = INK;
  centeredText(ctx, title.text, W / 2, g.titleTop + 0.8 * title.size);
  setLetterSpacing(ctx, 0);
  const cat = fit(ctx, card.categoryName, (s) => sora(700, s), g.catMax, 30, CONTENT_W);
  ctx.fillStyle = 'rgba(10, 10, 10, 0.72)';
  centeredText(ctx, cat.text, W / 2, g.catTop + SORA_ASCENT * cat.size);

  // Painel do 2º e 3º no rodapé — medido primeiro: o campeão usa o que sobra acima dele.
  const rows: { place: PodioPlaceNumber; team: PodioTeam }[] = [];
  for (const place of [2, 3] as const) for (const team of placeOf(card, place)?.teams.slice(0, 2) ?? []) rows.push({ place, team });
  const panelH = rows.length > 0 ? rows.length * g.rowH + g.panelPad * 2 : 0;
  const panelTop = g.footer - 52 - panelH;
  if (rows.length > 0) {
    ctx.fillStyle = INK;
    roundRect(ctx, 60, panelTop, W - 120, panelH, 32);
    ctx.fill();
    rows.forEach((row, i) => {
      if (i > 0) {
        ctx.fillStyle = 'rgba(255, 255, 255, 0.08)';
        ctx.fillRect(100, panelTop + g.panelPad + i * g.rowH, W - 200, 1);
      }
      drawPanelRow(ctx, row.place, row.team, panelTop + g.panelPad + i * g.rowH, g, photos);
    });
  }

  const champion = placeOf(card, 1)?.teams[0];
  if (champion) {
    const lines = nameLines(champion);
    // Bloco do campeão: rostos, selo, nomes e placar, centrado entre a categoria e o painel. O
    // raio sai do espaço que sobra depois do texto — no Feed é ele que encolhe, não o nome.
    const areaBottom = (rows.length > 0 ? panelTop : g.footer - 40) - 32;
    const textH = 70 + lines.length * g.namesSize * 1.12 + 24 + 60;
    const faces = facesOf(champion);
    const maxR = Math.max(56, Math.min(g.maxR, (areaBottom - g.areaTop - textH) / 2));
    const r = faceRadius(faces.length, maxR, 900);
    const blockH = r * 2 + textH;
    const top = g.areaTop + Math.max(0, (areaBottom - g.areaTop - blockH) / 2);
    const cy = top + r;
    drawFaceRow(ctx, champion, W / 2, cy, r, 900, { ring: INK, ringW: fmt === 'feed' ? 8 : 10, fill: '#1D1D22', fg: '#F4F4F5' }, photos);

    // Selo "1º LUGAR" sobre a borda de baixo das fotos.
    ctx.font = mono(700, 26);
    const seal = '1º LUGAR';
    const sealW = trackedWidth(ctx, seal, 5.2) + 56;
    ctx.fillStyle = INK;
    pill(ctx, W / 2 - sealW / 2, cy + r - 6, sealW, 56);
    drawMonoLine(ctx, seal, W / 2, monoBaseline(cy + r + 22, 26), { size: 26, weight: 700, color: MEDALS_DARK[1].main, width: sealW, align: 'center' });

    const namesTop = cy + r + 70;
    const namesH = drawCenteredNames(ctx, lines, W / 2, namesTop, { max: g.namesSize, min: 34, width: CONTENT_W, weight: 800, color: INK, lineH: 1.12 });

    ctx.font = mono(700, 26);
    const scoreText = `FINAL · ${card.finalLabel}`;
    const scoreW = Math.min(trackedWidth(ctx, scoreText, 5.2) + 64, CONTENT_W);
    const scoreTop = namesTop + namesH + 20;
    ctx.fillStyle = 'rgba(10, 10, 10, 0.12)';
    pill(ctx, W / 2 - scoreW / 2, scoreTop, scoreW, 58);
    drawMonoLine(ctx, scoreText, W / 2, monoBaseline(scoreTop + 29, 26), { size: 26, weight: 700, color: INK, width: scoreW - 48, align: 'center' });
  }

  drawDetailsFooter(ctx, card, g.footer, 'rgba(10, 10, 10, 0.66)');
}

// ── Layout 3 · Classificação ──────────────────────────────────────────────────

function drawCreamBackground(ctx: CanvasRenderingContext2D, h: number): void {
  ctx.fillStyle = CREAM;
  ctx.fillRect(0, 0, W, h);
  // Faixa laranja na lateral esquerda: assinatura sem competir com os números.
  ctx.fillStyle = ORANGE;
  ctx.fillRect(0, 0, 18, h);
}

interface ClassificacaoGeo {
  titleTop: number;
  titleMax: number;
  titleMin: number;
  /** Altura base das linhas: 1º, 2º, 3º único e 3º dividido. */
  rowFirst: number;
  rowSecond: number;
  rowThird: number;
  rowThirdPair: number;
  /** Escala de número, rosto e nome — o Feed lê do mesmo jeito com tudo um pouco menor. */
  scale: number;
  listGap: number;
  listBottom: number;
  footer: number;
}

const CLASSIFICACAO_GEO: Record<PodioFormat, ClassificacaoGeo> = {
  stories: {
    titleTop: 360,
    titleMax: 112,
    titleMin: 72,
    rowFirst: 340,
    rowSecond: 260,
    rowThird: 260,
    rowThirdPair: 220,
    scale: 1,
    listGap: 110,
    listBottom: 1730,
    footer: 1820,
  },
  feed: {
    titleTop: 224,
    titleMax: 96,
    titleMin: 64,
    rowFirst: 250,
    rowSecond: 192,
    rowThird: 192,
    rowThirdPair: 158,
    scale: 0.8,
    listGap: 74,
    listBottom: 1240,
    footer: 1302,
  },
};

interface ListRow {
  place: PodioPlaceNumber;
  team: PodioTeam;
  height: number;
}

const LIST_FACES_X = LEFT + 190;

function listFaceRadius(place: PodioPlaceNumber, scale: number): number {
  return (place === 1 ? 80 : 58) * scale;
}

/** Coluna dos nomes: logo depois da fileira de rostos mais larga — as linhas alinham entre si. */
function listTextX(rows: readonly ListRow[], scale: number): number {
  const widest = Math.max(
    0,
    ...rows.map((row) => {
      const r = listFaceRadius(row.place, scale);
      return r * 2 + (facesOf(row.team).length - 1) * r * FACE_STEP;
    }),
  );
  return LIST_FACES_X + widest + 30;
}

function drawListRow(ctx: CanvasRenderingContext2D, row: ListRow, championTitle: string, top: number, textX: number, scale: number, photos: LoadedPhotos): void {
  const medal = MEDALS_LIGHT[row.place];
  const big = row.place === 1;
  const cy = top + row.height / 2;

  const numSize = (big ? 250 : 190) * scale;
  ctx.font = sora(800, numSize);
  setLetterSpacing(ctx, -numSize * 0.05);
  ctx.fillStyle = medal.main;
  ctx.textAlign = 'left';
  // Número óptico: a caixa do "1" é estreita, então alinha pelo centro de uma coluna fixa.
  centeredText(ctx, String(row.place), LEFT + 80, cy + numSize * 0.36);
  setLetterSpacing(ctx, 0);

  drawFaceRowLeft(ctx, row.team, LIST_FACES_X, cy, listFaceRadius(row.place, scale), { ring: CREAM, ringW: 6, fill: '#E2DACD', fg: INK }, photos);
  const width = RIGHT - textX;

  const lines = nameLines(row.team);
  const max = Math.round((big ? 52 : 40) * Math.max(scale, 0.85));
  let size = max;
  for (const line of lines) size = Math.min(size, fit(ctx, line, (s) => sora(800, s), max, big ? 28 : 22, width).size);
  const lineH = size * 1.14;
  const kicker = big ? championTitle : row.place === 2 ? 'VICE' : '3º LUGAR';
  const kickerH = 26 * 1.32 + 10;
  const blockH = kickerH + lines.length * lineH;
  const blockTop = cy - blockH / 2;
  drawMonoLine(ctx, kicker, textX, blockTop + MONO_ASCENT * 22, { size: 22, weight: 700, color: big ? ORANGE : 'rgba(10, 10, 10, 0.55)', width });
  ctx.font = sora(800, size);
  setLetterSpacing(ctx, -size * 0.015);
  ctx.fillStyle = INK;
  lines.forEach((line, i) => ctx.fillText(truncate(ctx, line, width), textX, blockTop + kickerH + i * lineH + SORA_ASCENT * size));
  setLetterSpacing(ctx, 0);
}

function drawClassificacaoLayout(ctx: CanvasRenderingContext2D, card: PodioCard, fmt: PodioFormat, assets: StoryArtAssets, photos: LoadedPhotos): void {
  const g = CLASSIFICACAO_GEO[fmt];
  const head = HEADER_GEO[fmt];
  drawCreamBackground(ctx, PODIO_FORMATS[fmt].height);
  drawBrand(ctx, assets, { nexa: INK, go: ORANGE, markTint: null }, head.brandTop);
  drawSportLabel(ctx, card, head.brandTop, 'rgba(10, 10, 10, 0.55)');

  drawMonoLine(ctx, 'PÓDIO', LEFT, head.eventTop + MONO_ASCENT * 28, { size: 28, weight: 700, color: ORANGE, width: 200 });
  drawMonoLine(ctx, card.eventName.toLocaleUpperCase('pt-BR'), LEFT + 150, head.eventTop + MONO_ASCENT * 28, {
    size: 28,
    color: 'rgba(10, 10, 10, 0.55)',
    width: CONTENT_W - 150,
  });

  // Categoria em destaque: até duas linhas, quebrando por palavra.
  const words = card.categoryName.trim().split(/\s+/);
  let size = g.titleMax;
  let lines: string[] = [card.categoryName];
  for (; size >= g.titleMin; size -= 8) {
    ctx.font = sora(800, size);
    setLetterSpacing(ctx, -size * 0.035);
    lines = wrapTwoLines(ctx, words, CONTENT_W);
    if (lines.every((l) => ctx.measureText(l).width <= CONTENT_W)) break;
  }
  size = Math.max(size, g.titleMin);
  ctx.font = sora(800, size);
  setLetterSpacing(ctx, -size * 0.035);
  ctx.fillStyle = INK;
  const lineH = size * 0.98;
  lines.forEach((l, i) => ctx.fillText(truncate(ctx, l, CONTENT_W), LEFT - 4, g.titleTop + i * lineH + 0.8 * size));
  setLetterSpacing(ctx, 0);
  const titleBottom = g.titleTop + lines.length * lineH + 20;
  drawFinalLine(ctx, card, LEFT, titleBottom + 20 + MONO_ASCENT * 26, { label: ORANGE, text: 'rgba(10, 10, 10, 0.7)' });

  const rows: ListRow[] = [];
  const first = placeOf(card, 1)?.teams[0];
  if (first) rows.push({ place: 1, team: first, height: g.rowFirst });
  const second = placeOf(card, 2)?.teams[0];
  if (second) rows.push({ place: 2, team: second, height: g.rowSecond });
  const thirds = placeOf(card, 3)?.teams.slice(0, 2) ?? [];
  for (const team of thirds) rows.push({ place: 3, team, height: thirds.length > 1 ? g.rowThirdPair : g.rowThird });

  // A lista ocupa o espaço entre o placar e o rodapé: as linhas crescem até 25% para não sobrar
  // vão, e encolhem (com número e rosto) quando categoria de duas linhas + 3º dividido não cabem.
  const listTop = titleBottom + g.listGap;
  const total = rows.reduce((sum, r) => sum + r.height, 0);
  const fitScale = Math.min(1.25, Math.max(0.8, (g.listBottom - listTop) / Math.max(total, 1)));
  const scale = g.scale * Math.min(1, fitScale);
  const textX = listTextX(rows, scale);
  let top = listTop + Math.max(0, (g.listBottom - listTop - total * fitScale) / 2);
  rows.forEach((row, i) => {
    const height = row.height * fitScale;
    if (i > 0) {
      ctx.fillStyle = 'rgba(10, 10, 10, 0.12)';
      ctx.fillRect(LEFT, top, CONTENT_W, 2);
    }
    drawListRow(ctx, { ...row, height }, championHeading(card), top, textX, scale, photos);
    top += height;
  });

  drawDetailsFooter(ctx, card, g.footer, 'rgba(10, 10, 10, 0.6)');
}

/** Quebra em no máximo duas linhas equilibradas; a segunda leva o resto. */
function wrapTwoLines(ctx: CanvasRenderingContext2D, words: readonly string[], width: number): string[] {
  const all = words.join(' ');
  if (ctx.measureText(all).width <= width || words.length < 2) return [all];
  let best: string[] = [all];
  let bestWorst = Number.POSITIVE_INFINITY;
  for (let i = 1; i < words.length; i++) {
    const a = words.slice(0, i).join(' ');
    const b = words.slice(i).join(' ');
    const worst = Math.max(ctx.measureText(a).width, ctx.measureText(b).width);
    if (worst < bestWorst) {
      bestWorst = worst;
      best = [a, b];
    }
  }
  return best;
}

// ── Entrada ───────────────────────────────────────────────────────────────────

type LayoutDraw = (ctx: CanvasRenderingContext2D, card: PodioCard, fmt: PodioFormat, assets: StoryArtAssets, photos: LoadedPhotos) => void;

const DRAW: Record<PodioLayout, LayoutDraw> = {
  podio: drawPodioLayout,
  campeoes: drawCampeoesLayout,
  classificacao: drawClassificacaoLayout,
};

/** Desenha a arte num canvas de 1080 × `PODIO_FORMATS[fmt].height`. Síncrono: quem chama já
 *  esperou `loadStoryAssets()` e as fotos. */
export function drawPodioCard(
  ctx: CanvasRenderingContext2D,
  card: PodioCard,
  layout: PodioLayout,
  fmt: PodioFormat,
  assets: StoryArtAssets,
  photos: LoadedPhotos = new Map(),
): void {
  ctx.save();
  ctx.textBaseline = 'alphabetic';
  DRAW[layout](ctx, card, fmt, assets, photos);
  ctx.restore();
}

export function loadPodioPhotos(card: PodioCard): Promise<LoadedPhotos> {
  return loadPhotos(card.places.flatMap((p) => p.teams.flatMap((t) => t.players.map((pl) => pl.photoUrl))));
}

/** A arte em PNG, num canvas descartável. */
export async function renderPodioPng(card: PodioCard, layout: PodioLayout, fmt: PodioFormat, photos: LoadedPhotos): Promise<Blob | null> {
  const assets = await loadStoryAssets();
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = PODIO_FORMATS[fmt].height;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  drawPodioCard(ctx, card, layout, fmt, assets, photos);
  return canvasToPng(canvas);
}
