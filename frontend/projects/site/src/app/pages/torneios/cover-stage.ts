import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  afterNextRender,
  effect,
  inject,
  input,
  signal,
  untracked,
  viewChild,
} from '@angular/core';
import {
  CoverStageRenderer,
  easeInOutCubic,
  loadCoverImage,
  readStageColors,
  type StageFrame,
} from './cover-stage-gl';

/** Duração do corte entre capas. */
const TRANSITION_MS = 1300;
/** Densidade máxima de pixels do canvas: acima disso o shader pesa no celular sem ganho visível. */
const MAX_DPR = 1.5;

/**
 * Palco WebGL de uma capa de torneio (shader em `cover-stage-gl.ts`). Por baixo fica sempre a
 * `<img>` comum: é ela que aparece sem WebGL, antes do primeiro quadro e se a textura falhar.
 * O canvas só aparece depois de desenhar.
 *
 * `scrollLinked`: a rolagem faz a capa escorrer e afundar (herói da página do torneio). Na
 * lista o palco fica preso e a rolagem não mexe nele. `prefers-reduced-motion` desliga a
 * ondulação, a rolagem e o corte (a capa troca direto) e o laço de quadros.
 */
@Component({
  selector: 'app-cover-stage',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: {
    class: 'tn-stage',
    '(pointermove)': 'onPointer($event)',
    '(pointerleave)': 'pull = 0',
  },
  template: `
    @if (src(); as cover) {
      <img [src]="cover" alt="" class="tn-stage-img" />
    } @else {
      <div aria-hidden="true" class="tn-stage-img tn-stage-sand"></div>
    }
    <canvas #canvas aria-hidden="true" class="tn-stage-canvas" [class.is-live]="live()"></canvas>
  `,
})
export class CoverStage {
  /** Capa a mostrar; `null` desenha areia nas cores da marca. */
  readonly src = input<string | null>(null);
  readonly scrollLinked = input(false);

  protected readonly live = signal(false);
  protected pull = 0;

  private readonly host = inject(ElementRef<HTMLElement>).nativeElement as HTMLElement;
  private readonly canvas = viewChild.required<ElementRef<HTMLCanvasElement>>('canvas');
  private renderer: CoverStageRenderer | null = null;
  private reduced = false;
  private visible = true;
  private frameId = 0;
  private started = 0;
  private transitionAt = -Infinity;
  private loadToken = 0;
  private readonly mouse: [number, number] = [0.5, 0.5];
  private readonly mouseTarget: [number, number] = [0.5, 0.5];
  private smoothPull = 0;

  constructor() {
    const destroyRef = inject(DestroyRef);

    afterNextRender(() => {
      this.reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
      this.renderer = CoverStageRenderer.create(this.canvas().nativeElement, readStageColors(this.host));
      if (!this.renderer) return;
      this.started = performance.now();
      this.swapTo(untracked(this.src));

      const io = new IntersectionObserver(([entry]) => {
        this.visible = entry.isIntersecting;
        if (this.visible) this.requestFrame();
      });
      io.observe(this.host);

      // O tema claro troca os tokens no <html>: relê as cores do palco.
      const themeWatch = new MutationObserver(() => {
        this.renderer?.setColors(readStageColors(this.host));
        this.requestFrame();
      });
      themeWatch.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });

      const onScroll = () => this.requestFrame();
      window.addEventListener('scroll', onScroll, { passive: true });
      window.addEventListener('resize', onScroll, { passive: true });

      destroyRef.onDestroy(() => {
        io.disconnect();
        themeWatch.disconnect();
        window.removeEventListener('scroll', onScroll);
        window.removeEventListener('resize', onScroll);
        cancelAnimationFrame(this.frameId);
        this.renderer?.dispose();
        this.renderer = null;
      });
    });

    // Troca de capa depois de montado (a lista muda a linha ativa).
    let first = true;
    effect(() => {
      const src = this.src();
      if (first) {
        first = false;
        return;
      }
      untracked(() => this.swapTo(src));
    });
  }

  protected onPointer(event: PointerEvent): void {
    if (this.reduced) return;
    const rect = this.host.getBoundingClientRect();
    this.mouseTarget[0] = (event.clientX - rect.left) / rect.width;
    this.mouseTarget[1] = 1 - (event.clientY - rect.top) / rect.height;
    this.pull = 1;
    this.requestFrame();
  }

  private swapTo(src: string | null): void {
    const token = ++this.loadToken;
    const load = src ? loadCoverImage(src) : Promise.resolve(null);
    void load.then((image) => {
      if (token !== this.loadToken || !this.renderer) return;
      this.renderer.push(image);
      this.transitionAt = this.reduced ? -Infinity : performance.now();
      this.requestFrame();
    });
  }

  private requestFrame(): void {
    if (this.frameId || !this.renderer || !this.visible) return;
    this.frameId = requestAnimationFrame((now) => {
      this.frameId = 0;
      if (this.draw(now)) this.requestFrame();
    });
  }

  /** Desenha um quadro; devolve `true` enquanto ainda há movimento a mostrar. */
  private draw(now: number): boolean {
    const renderer = this.renderer;
    if (!renderer) return false;
    const canvas = this.canvas().nativeElement;
    const dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR);
    const width = Math.max(1, Math.round(canvas.clientWidth * dpr));
    const height = Math.max(1, Math.round(canvas.clientHeight * dpr));
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width;
      canvas.height = height;
    }

    const raw = (now - this.transitionAt) / TRANSITION_MS;
    const progress = easeInOutCubic(raw);
    this.mouse[0] += (this.mouseTarget[0] - this.mouse[0]) * 0.12;
    this.mouse[1] += (this.mouseTarget[1] - this.mouse[1]) * 0.12;
    this.smoothPull += (this.pull - this.smoothPull) * 0.06;

    const frame: StageFrame = {
      progress,
      time: this.reduced ? 0 : (now - this.started) / 1000,
      mouse: [this.mouse[0], this.mouse[1]],
      pull: this.smoothPull,
      scroll: this.scrollAmount(),
    };
    renderer.render(width, height, frame);
    if (!this.live()) this.live.set(true);

    if (this.reduced) return false;
    // Com o cursor em cima a areia continua ondulando; sem ele, para quando a onda some.
    return raw < 1 || this.pull > 0 || this.smoothPull > 0.01;
  }

  private scrollAmount(): number {
    if (!this.scrollLinked() || this.reduced) return 0;
    const rect = this.host.getBoundingClientRect();
    return Math.min(1, Math.max(0, -rect.top / Math.max(1, rect.height)));
  }
}
