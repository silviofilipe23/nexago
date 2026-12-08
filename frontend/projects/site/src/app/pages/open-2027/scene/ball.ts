import * as THREE from 'three';

/**
 * A bola oficial do torneio, a Mikasa Beach Pro, desenhada em código: a textura (faixas azul,
 * amarela e laranja, costuras e letreiro) e o relevo de couro sintético saem de dois canvas, e os
 * grãos de areia grudados são instâncias de um poliedro pequeno. Não há arquivo de imagem.
 */

export const BALL_RADIUS = 0.105;

const BLUE = '#2a2fa6';
const BLUE_DEEP = '#1c1f7a';
const YELLOW = '#f3b21b';
const WHITE = '#f6f4ee';
const ORANGE = '#f2552c';
const SEAM = 'rgba(18, 20, 46, 0.42)';
const INK = '#17181c';

type Curve = (u: number) => number;

/** Borda ondulada entre dois gomos: `v` (0 no polo de cima, 1 no de baixo) em função de `u`. */
function wave(base: number, amp: number, phase: number): Curve {
  return (u) => base + amp * Math.sin(u * Math.PI * 4 + phase);
}

const TOP_EDGE = wave(0.2, 0.075, 0.4);
const BAND_TOP = wave(0.4, 0.045, 1.3);
const BAND_BOTTOM = wave(0.585, 0.045, 1.3);
const LOW_EDGE = wave(0.78, 0.07, 2.6);
const ORANGE_EDGE = wave(0.9, 0.035, 0.2);
const EDGES: readonly Curve[] = [TOP_EDGE, BAND_TOP, BAND_BOTTOM, LOW_EDGE];

const STEPS = 96;

function traceCurve(ctx: CanvasRenderingContext2D, curve: Curve, w: number, h: number, reverse = false): void {
  for (let i = 0; i <= STEPS; i++) {
    const u = (reverse ? STEPS - i : i) / STEPS;
    ctx.lineTo(u * w, curve(u) * h);
  }
}

function fillBetween(ctx: CanvasRenderingContext2D, top: Curve, bottom: Curve, w: number, h: number, fill: string | CanvasGradient): void {
  ctx.beginPath();
  traceCurve(ctx, top, w, h);
  traceCurve(ctx, bottom, w, h, true);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();
}

function strokeSeams(ctx: CanvasRenderingContext2D, w: number, h: number, style: string, width: number): void {
  ctx.strokeStyle = style;
  ctx.lineWidth = width;
  for (const edge of EDGES) {
    ctx.beginPath();
    traceCurve(ctx, edge, w, h);
    ctx.stroke();
  }
  // Costuras entre gomos vizinhos: riscos inclinados nas faixas brancas.
  for (let i = 0; i < 4; i++) {
    const u = (i + 0.5) / 4;
    ctx.beginPath();
    ctx.moveTo(u * w, TOP_EDGE(u) * h);
    ctx.quadraticCurveTo((u + 0.03) * w, 0.31 * h, (u + 0.045) * w, BAND_TOP(u + 0.045) * h);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo((u + 0.12) * w, BAND_BOTTOM(u + 0.12) * h);
    ctx.quadraticCurveTo((u + 0.15) * w, 0.69 * h, (u + 0.165) * w, LOW_EDGE(u + 0.165) * h);
    ctx.stroke();
  }
}

function label(ctx: CanvasRenderingContext2D, text: string, x: number, y: number, size: number, color: string, weight = 900): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.transform(1, 0, -0.2, 1, 0, 0);
  ctx.font = `${weight} ${size}px "Arial Black", "Helvetica Neue", Arial, sans-serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = color;
  ctx.fillText(text, 0, 0);
  ctx.restore();
}

function paintColor(w: number, h: number): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  if (!ctx) return canvas;

  ctx.fillStyle = WHITE;
  ctx.fillRect(0, 0, w, h);

  const topBlue = ctx.createLinearGradient(0, 0, 0, 0.28 * h);
  topBlue.addColorStop(0, BLUE_DEEP);
  topBlue.addColorStop(1, BLUE);
  fillBetween(ctx, () => 0, TOP_EDGE, w, h, topBlue);
  fillBetween(ctx, BAND_TOP, BAND_BOTTOM, w, h, YELLOW);
  fillBetween(ctx, LOW_EDGE, () => 1, w, h, BLUE);

  const warm = ctx.createLinearGradient(0, 0.86 * h, 0, h);
  warm.addColorStop(0, '#f58a2a');
  warm.addColorStop(1, ORANGE);
  fillBetween(ctx, ORANGE_EDGE, () => 1, w, h, warm);

  // Retícula de pontos na passagem do azul para o laranja, como na bola de verdade.
  ctx.fillStyle = '#f58a2a';
  for (let row = 0; row < 9; row++) {
    const radius = (row + 1) * 0.0011 * h;
    for (let col = 0; col < 150; col++) {
      const u = (col + (row % 2) * 0.5) / 150;
      const v = ORANGE_EDGE(u) - 0.012 - (8 - row) * 0.011;
      if (v < LOW_EDGE(u) + 0.01) continue;
      ctx.beginPath();
      ctx.arc(u * w, v * h, radius, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  strokeSeams(ctx, w, h, SEAM, h * 0.004);

  // O letreiro aparece duas vezes, em lados opostos da bola.
  for (const u of [0.25, 0.75]) {
    const x = u * w;
    const bandMiddle = ((BAND_TOP(u) + BAND_BOTTOM(u)) / 2) * h;
    label(ctx, 'MIKASA', x, bandMiddle + h * 0.004, h * 0.092, BLUE);
    label(ctx, 'BEACH PRO', x, bandMiddle - h * 0.158, h * 0.044, INK);
    label(ctx, 'OFFICIAL GAME BALL', x, bandMiddle + h * 0.136, h * 0.018, INK, 700);
  }

  return canvas;
}

function paintRelief(w: number, h: number): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  if (!ctx) return canvas;

  ctx.fillStyle = '#8a8a8a';
  ctx.fillRect(0, 0, w, h);
  // Granulado do couro sintético: milhares de covinhas claras e escuras.
  for (let i = 0; i < 26000; i++) {
    const shade = Math.random() < 0.5 ? 255 : 0;
    ctx.fillStyle = `rgba(${shade}, ${shade}, ${shade}, ${0.05 + Math.random() * 0.09})`;
    ctx.beginPath();
    ctx.arc(Math.random() * w, Math.random() * h, 0.6 + Math.random() * 1.5, 0, Math.PI * 2);
    ctx.fill();
  }
  strokeSeams(ctx, w, h, 'rgba(0, 0, 0, 0.85)', h * 0.007);
  return canvas;
}

function sandGrains(count: number): THREE.InstancedMesh {
  const geometry = new THREE.IcosahedronGeometry(1, 0);
  const material = new THREE.MeshStandardMaterial({ color: 0xd8c39a, roughness: 1 });
  const grains = new THREE.InstancedMesh(geometry, material, count);
  const matrix = new THREE.Matrix4();
  const position = new THREE.Vector3();
  const rotation = new THREE.Quaternion();
  const scale = new THREE.Vector3();
  const tint = new THREE.Color();
  // Manchas de areia: os grãos se juntam em volta de alguns pontos, mais embaixo do que em cima.
  const patches = Array.from({ length: 7 }, () => new THREE.Vector3().randomDirection().setY(-Math.abs(Math.random()) * 0.9 + 0.15).normalize());

  for (let i = 0; i < count; i++) {
    const patch = patches[i % patches.length];
    position
      .copy(patch)
      .add(new THREE.Vector3().randomDirection().multiplyScalar(Math.pow(Math.random(), 1.6) * 0.75))
      .normalize()
      .multiplyScalar(BALL_RADIUS * 1.002);
    const size = 0.00022 + Math.pow(Math.random(), 2) * 0.00055;
    scale.set(size, size * (0.5 + Math.random() * 0.5), size);
    rotation.setFromEuler(new THREE.Euler(Math.random() * 3, Math.random() * 3, Math.random() * 3));
    grains.setMatrixAt(i, matrix.compose(position, rotation, scale));
    grains.setColorAt(i, tint.setHSL(0.1, 0.32, 0.62 + Math.random() * 0.2));
  }
  grains.instanceMatrix.needsUpdate = true;
  if (grains.instanceColor) grains.instanceColor.needsUpdate = true;
  return grains;
}

export interface BallOptions {
  /** Versão leve (celular): textura menor e menos grãos. */
  readonly lite: boolean;
  readonly anisotropy: number;
}

export function createBall(options: BallOptions): THREE.Group {
  const width = options.lite ? 1024 : 2048;
  const map = new THREE.CanvasTexture(paintColor(width, width / 2));
  map.colorSpace = THREE.SRGBColorSpace;
  map.anisotropy = options.anisotropy;
  map.wrapS = THREE.RepeatWrapping;
  const bumpMap = new THREE.CanvasTexture(paintRelief(1024, 512));
  bumpMap.wrapS = THREE.RepeatWrapping;

  const material = new THREE.MeshPhysicalMaterial({
    map,
    bumpMap,
    bumpScale: 1.6,
    roughness: 0.58,
    clearcoat: 0.35,
    clearcoatRoughness: 0.42,
  });
  const sphere = new THREE.Mesh(new THREE.SphereGeometry(BALL_RADIUS, options.lite ? 48 : 96, options.lite ? 32 : 64), material);

  const ball = new THREE.Group();
  ball.add(sphere, sandGrains(options.lite ? 700 : 2600));
  return ball;
}
