/**
 * Palco WebGL das páginas de torneio, sem biblioteca (WebGL 1, um quad, um shader).
 *
 * O que o shader faz com a capa:
 * - transição entre duas capas por um limiar de ruído com a borda acesa no laranja da marca
 *   (o "corte" de vídeo: a capa nova queima por cima da antiga);
 * - ondulação de areia em volta do cursor;
 * - na rolagem, a imagem escorre, separa um pouco as cores e afunda no fundo da página.
 *
 * Sem capa, desenha areia procedural nas cores da marca. As cores vêm dos tokens do CSS
 * (`--color-brand`, `--color-bg`), lidas em tempo de execução: nada de cor fixa aqui.
 * Funções puras e o renderizador ficam neste arquivo; o componente (`cover-stage.ts`) só
 * liga o ciclo de vida, a entrada do ponteiro e a rolagem.
 */

const VERTEX = `
attribute vec2 aPos;
varying vec2 vUv;
void main() {
  vUv = aPos * 0.5 + 0.5;
  gl_Position = vec4(aPos, 0.0, 1.0);
}`;

const FRAGMENT = `
precision mediump float;
varying vec2 vUv;
uniform sampler2D uTexA;
uniform sampler2D uTexB;
uniform vec2 uSizeA;
uniform vec2 uSizeB;
uniform float uHasA;
uniform float uHasB;
uniform float uProgress;
uniform float uTime;
uniform vec2 uRes;
uniform vec2 uMouse;
uniform float uPull;
uniform float uScroll;
uniform vec3 uBrand;
uniform vec3 uBg;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
  vec2 i = floor(p); vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
  float v = 0.0; float a = 0.5;
  for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
  return v;
}
vec2 coverUv(vec2 uv, vec2 img) {
  float rs = uRes.x / uRes.y; float ri = img.x / img.y;
  vec2 scale = rs > ri ? vec2(1.0, ri / rs) : vec2(rs / ri, 1.0);
  return (uv - 0.5) * scale + 0.5;
}
vec3 sand(vec2 uv) {
  float n = fbm(uv * vec2(3.0, 6.0) + vec2(uTime * 0.02, 0.0));
  float ridge = smoothstep(0.45, 0.75, fbm(uv * 9.0 + n * 2.0));
  return mix(uBg, uBrand, 0.10 + 0.22 * n) + ridge * uBrand * 0.08;
}
vec3 sampleCover(sampler2D tex, vec2 size, float has, vec2 uv) {
  if (has < 0.5) return sand(uv);
  vec2 c = coverUv(uv, size);
  vec2 split = vec2(uScroll * 0.012, 0.0);
  return vec3(texture2D(tex, c + split).r, texture2D(tex, c).g, texture2D(tex, c - split).b);
}
void main() {
  vec2 uv = vUv;
  float aspect = uRes.x / uRes.y;

  vec2 d = (uv - uMouse) * vec2(aspect, 1.0);
  float dist = length(d);
  float wave = sin(dist * 46.0 - uTime * 5.0) * exp(-dist * 7.0) * uPull;
  uv += normalize(d + 1e-5) * wave * 0.02;

  float melt = fbm(vec2(uv.x * 4.0, uTime * 0.1));
  uv.y += uScroll * 0.16 * melt;

  float n = fbm(vUv * 3.2 + 4.0);
  float edge = 0.08;
  float t = uProgress * (1.0 + edge);
  float mask = smoothstep(t - edge, t, n);
  vec3 a = uHasA > 1.5 ? uBg : sampleCover(uTexA, uSizeA, uHasA, uv);
  vec3 b = sampleCover(uTexB, uSizeB, uHasB, uv);
  vec3 col = mix(b, a, mask);
  float burn = smoothstep(edge, 0.0, abs(n - t)) * step(uProgress, 0.999) * step(0.001, uProgress);
  col += uBrand * burn * 1.4;

  col = mix(col, uBg, clamp(uScroll * 1.1, 0.0, 0.85));
  col += (hash(vUv * uRes + uTime) - 0.5) * 0.035;
  gl_FragColor = vec4(col, 1.0);
}`;

export interface StageColors {
  brand: [number, number, number];
  bg: [number, number, number];
}

/** "#ff6a1a", "#f60" ou "rgb(255 106 26)" → [0..1]³. Valor que não dá para ler cai em `fallback`. */
export function parseCssColor(value: string, fallback: [number, number, number]): [number, number, number] {
  const v = value.trim();
  const hex = /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(v);
  if (hex) {
    const h = hex[1].length === 3 ? hex[1].replace(/./g, (c) => c + c) : hex[1];
    return [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16) / 255) as [number, number, number];
  }
  const rgb = /^rgba?\(\s*([\d.]+)[\s,]+([\d.]+)[\s,]+([\d.]+)/i.exec(v);
  if (rgb) return [Number(rgb[1]) / 255, Number(rgb[2]) / 255, Number(rgb[3]) / 255];
  return fallback;
}

/** Cores do palco a partir dos tokens do elemento (respeita `.nx-night` e o tema claro). */
export function readStageColors(el: Element): StageColors {
  const css = getComputedStyle(el);
  return {
    brand: parseCssColor(css.getPropertyValue('--color-brand'), [1, 0.42, 0.1]),
    bg: parseCssColor(css.getPropertyValue('--color-bg'), [0.02, 0.02, 0.02]),
  };
}

/** Curva da transição: começa e termina suave, como um corte de vídeo. */
export function easeInOutCubic(x: number): number {
  const t = Math.min(1, Math.max(0, x));
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
}

interface Slot {
  tex: WebGLTexture;
  size: [number, number];
  /** 0 sem imagem (areia), 1 com imagem, 2 fundo liso (entrada da página). */
  has: number;
}

export interface StageFrame {
  progress: number;
  time: number;
  mouse: [number, number];
  pull: number;
  scroll: number;
}

export class CoverStageRenderer {
  private readonly gl: WebGLRenderingContext;
  private readonly program: WebGLProgram;
  private readonly loc: Record<string, WebGLUniformLocation | null> = {};
  private a: Slot;
  private b: Slot;
  private colors: StageColors;

  private constructor(gl: WebGLRenderingContext, program: WebGLProgram, colors: StageColors) {
    this.gl = gl;
    this.program = program;
    this.colors = colors;
    this.a = { tex: this.blankTexture(), size: [1, 1], has: 2 };
    this.b = { tex: this.blankTexture(), size: [1, 1], has: 0 };
  }

  /** `null` quando o aparelho não tem WebGL: a página segue com a `<img>` comum. */
  static create(canvas: HTMLCanvasElement, colors: StageColors): CoverStageRenderer | null {
    const gl = canvas.getContext('webgl', { antialias: false, premultipliedAlpha: false });
    if (!gl) return null;
    const program = linkProgram(gl);
    if (!program) return null;
    const renderer = new CoverStageRenderer(gl, program, colors);
    renderer.setupQuad();
    return renderer;
  }

  setColors(colors: StageColors): void {
    this.colors = colors;
  }

  /** A capa atual vira a de saída; a nova (ou a areia, sem imagem) entra. */
  push(image: HTMLImageElement | null): void {
    this.gl.deleteTexture(this.a.tex);
    this.a = this.b;
    this.b = image
      ? { tex: this.imageTexture(image), size: [image.naturalWidth, image.naturalHeight], has: 1 }
      : { tex: this.blankTexture(), size: [1, 1], has: 0 };
  }

  render(width: number, height: number, frame: StageFrame): void {
    const { gl } = this;
    gl.viewport(0, 0, width, height);
    gl.useProgram(this.program);
    this.bindSlot(0, this.a, 'A');
    this.bindSlot(1, this.b, 'B');
    gl.uniform1f(this.loc['uProgress'], frame.progress);
    gl.uniform1f(this.loc['uTime'], frame.time);
    gl.uniform2f(this.loc['uRes'], width, height);
    gl.uniform2f(this.loc['uMouse'], frame.mouse[0], frame.mouse[1]);
    gl.uniform1f(this.loc['uPull'], frame.pull);
    gl.uniform1f(this.loc['uScroll'], frame.scroll);
    gl.uniform3fv(this.loc['uBrand'], this.colors.brand);
    gl.uniform3fv(this.loc['uBg'], this.colors.bg);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }

  dispose(): void {
    const { gl } = this;
    gl.deleteTexture(this.a.tex);
    gl.deleteTexture(this.b.tex);
    gl.deleteProgram(this.program);
    gl.getExtension('WEBGL_lose_context')?.loseContext();
  }

  private bindSlot(unit: number, slot: Slot, name: 'A' | 'B'): void {
    const { gl } = this;
    gl.activeTexture(unit === 0 ? gl.TEXTURE0 : gl.TEXTURE1);
    gl.bindTexture(gl.TEXTURE_2D, slot.tex);
    gl.uniform1i(this.loc[`uTex${name}`], unit);
    gl.uniform2f(this.loc[`uSize${name}`], slot.size[0], slot.size[1]);
    gl.uniform1f(this.loc[`uHas${name}`], slot.has);
  }

  private setupQuad(): void {
    const { gl, program } = this;
    const buffer = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    const pos = gl.getAttribLocation(program, 'aPos');
    gl.enableVertexAttribArray(pos);
    gl.vertexAttribPointer(pos, 2, gl.FLOAT, false, 0, 0);
    for (const name of [
      'uTexA', 'uTexB', 'uSizeA', 'uSizeB', 'uHasA', 'uHasB', 'uProgress', 'uTime',
      'uRes', 'uMouse', 'uPull', 'uScroll', 'uBrand', 'uBg',
    ]) {
      this.loc[name] = gl.getUniformLocation(program, name);
    }
  }

  private blankTexture(): WebGLTexture {
    const { gl } = this;
    const tex = gl.createTexture()!;
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 255]));
    return tex;
  }

  private imageTexture(image: HTMLImageElement): WebGLTexture {
    const { gl } = this;
    const tex = gl.createTexture()!;
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image);
    // WebGL 1 com imagem de qualquer tamanho: sem mipmap e com bordas presas.
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    return tex;
  }
}

function linkProgram(gl: WebGLRenderingContext): WebGLProgram | null {
  const vs = compile(gl, gl.VERTEX_SHADER, VERTEX);
  const fs = compile(gl, gl.FRAGMENT_SHADER, FRAGMENT);
  if (!vs || !fs) return null;
  const program = gl.createProgram()!;
  gl.attachShader(program, vs);
  gl.attachShader(program, fs);
  gl.linkProgram(program);
  gl.deleteShader(vs);
  gl.deleteShader(fs);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    console.error('[cover-stage] link falhou:', gl.getProgramInfoLog(program));
    return null;
  }
  return program;
}

function compile(gl: WebGLRenderingContext, type: number, source: string): WebGLShader | null {
  const shader = gl.createShader(type)!;
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
    console.error('[cover-stage] shader falhou:', gl.getShaderInfoLog(shader));
    gl.deleteShader(shader);
    return null;
  }
  return shader;
}

/** Carrega a capa para virar textura. CORS liberado no Storage (`storage.cors.json`); a arte
 *  do esporte é da mesma origem. Falha resolve `null` e o palco fica na areia. */
export function loadCoverImage(src: string): Promise<HTMLImageElement | null> {
  return new Promise((resolve) => {
    const img = new Image();
    if (/^https?:/i.test(src) && !src.startsWith(location.origin)) img.crossOrigin = 'anonymous';
    img.decoding = 'async';
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = src;
  });
}
