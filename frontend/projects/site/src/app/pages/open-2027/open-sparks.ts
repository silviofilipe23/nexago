import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, effect, inject, input } from '@angular/core';

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  life: number;
  ttl: number;
  size: number;
}

export type SparksMode = 'embers' | 'fountain';

const EMBER_COUNT = 46;
const FOUNTAIN_PER_FRAME = 10;
const FOUNTAIN_MAX = 900;
const GRAVITY = 0.16;
/** Onde ficam as duas máquinas de faísca, em fração da largura. */
const FOUNTAIN_ORIGINS: readonly number[] = [0.14, 0.86];

/**
 * Faíscas desenhadas em canvas. `embers` são brasas que sobem devagar (clima do hero e do fim);
 * `fountain` é a chuva de faíscas da entrada das finais: dois jatos que sobem e caem em arco.
 * Só desenha enquanto está na tela e `active`; com movimento reduzido não desenha nada.
 */
@Component({
  selector: 'app-open-sparks',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'pointer-events-none absolute inset-0 block', 'aria-hidden': 'true' },
  template: `<canvas class="size-full"></canvas>`,
})
export class OpenSparks {
  readonly mode = input<SparksMode>('embers');
  readonly active = input(true);

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  private particles: Particle[] = [];
  private canvas: HTMLCanvasElement | null = null;
  private context: CanvasRenderingContext2D | null = null;
  private frame = 0;
  private onScreen = false;
  private width = 0;
  private height = 0;

  constructor() {
    const destroyRef = inject(DestroyRef);

    afterNextRender(() => {
      if (this.reducedMotion) return;
      this.canvas = this.host.nativeElement.querySelector('canvas');
      this.context = this.canvas?.getContext('2d') ?? null;
      if (!this.canvas || !this.context) return;

      const resize = new ResizeObserver(() => this.resize());
      resize.observe(this.host.nativeElement);
      const visibility = new IntersectionObserver((entries) => {
        this.onScreen = entries[entries.length - 1].isIntersecting;
        this.sync();
      });
      visibility.observe(this.host.nativeElement);

      destroyRef.onDestroy(() => {
        resize.disconnect();
        visibility.disconnect();
        cancelAnimationFrame(this.frame);
      });
    });

    effect(() => {
      this.active();
      this.sync();
    });
  }

  /** Liga o laço quando há o que desenhar e deixa parar sozinho quando as faíscas acabam. */
  private sync(): void {
    if (!this.context || this.frame) return;
    if (this.onScreen && (this.active() || this.particles.length > 0)) {
      this.frame = requestAnimationFrame(() => this.tick());
    }
  }

  private resize(): void {
    if (!this.canvas || !this.context) return;
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    const box = this.host.nativeElement.getBoundingClientRect();
    this.width = box.width;
    this.height = box.height;
    this.canvas.width = Math.round(box.width * ratio);
    this.canvas.height = Math.round(box.height * ratio);
    this.context.setTransform(ratio, 0, 0, ratio, 0, 0);
  }

  private tick(): void {
    this.frame = 0;
    const context = this.context;
    if (!context || !this.onScreen) return;

    if (this.active()) this.emit();
    context.clearRect(0, 0, this.width, this.height);
    context.globalCompositeOperation = 'lighter';
    context.lineCap = 'round';

    const fountain = this.mode() === 'fountain';
    const alive: Particle[] = [];
    for (const particle of this.particles) {
      const fromX = particle.x;
      const fromY = particle.y;
      particle.life += 1;
      particle.x += particle.vx;
      particle.y += particle.vy;
      if (fountain) particle.vy += GRAVITY;
      else particle.vx += (Math.random() - 0.5) * 0.04;
      if (particle.life >= particle.ttl || particle.y > this.height + 20) continue;
      alive.push(particle);

      const fade = 1 - particle.life / particle.ttl;
      const heat = fountain ? 205 + Math.round(50 * fade) : 150;
      context.strokeStyle = `rgba(255, ${heat}, ${Math.round(90 * fade * fade)}, ${fade})`;
      context.lineWidth = particle.size * (fountain ? 1 : fade + 0.3);
      context.beginPath();
      context.moveTo(fromX, fromY);
      context.lineTo(particle.x, particle.y);
      context.stroke();
    }
    this.particles = alive;
    this.sync();
  }

  private emit(): void {
    if (this.mode() === 'fountain') {
      if (this.particles.length > FOUNTAIN_MAX) return;
      for (const origin of FOUNTAIN_ORIGINS) {
        for (let i = 0; i < FOUNTAIN_PER_FRAME; i++) {
          const power = this.height * 0.024 * (0.5 + Math.random() * 0.6);
          this.particles.push({
            x: this.width * origin,
            y: this.height,
            vx: (Math.random() - 0.5) * 4.4,
            vy: -power,
            life: 0,
            ttl: 60 + Math.random() * 50,
            size: 0.8 + Math.random() * 1.6,
          });
        }
      }
      return;
    }
    if (this.particles.length >= EMBER_COUNT) return;
    this.particles.push({
      x: Math.random() * this.width,
      y: this.height + 6,
      vx: (Math.random() - 0.5) * 0.5,
      vy: -(0.35 + Math.random() * 1.1),
      life: 0,
      ttl: 260 + Math.random() * 320,
      size: 0.9 + Math.random() * 1.9,
    });
  }
}
