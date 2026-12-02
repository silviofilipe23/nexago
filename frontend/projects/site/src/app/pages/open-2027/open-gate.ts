import { ChangeDetectionStrategy, Component, DestroyRef, afterNextRender, computed, inject, output, signal } from '@angular/core';
import { NgOptimizedImage } from '@angular/common';
import { EVENT_NAME, EVENT_YEAR } from './open-data';

const LOAD_MS = 1900;
const LEAVE_MS = 900;

/**
 * Porta de entrada: um contador de 0 a 100 e a escolha de entrar com ou sem som. A escolha é o
 * gesto de que o navegador precisa para deixar a trilha tocar. O fundo é a foto da quadra à noite;
 * no celular ela cobre a altura da tela, por isso o `sizes` pede 193vh (proporção 1740/904).
 */
@Component({
  selector: 'app-open-gate',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage],
  host: { class: 'contents' },
  template: `
    <div
      class="gate fixed inset-0 z-[100] flex flex-col justify-between bg-bg p-5 sm:p-8"
      [class.is-leaving]="leaving()"
      role="dialog"
      aria-modal="true"
      aria-label="Entrada da página do torneio"
    >
      <!-- Fundo: a quadra à noite. O véu escurece o centro e as bordas para o contador e os textos lerem. -->
      <div class="absolute inset-0 -z-10" aria-hidden="true">
        <img ngSrc="arena-noite" ngSrcset="960w, 1920w" [loaderParams]="{ fallback: 1920 }" sizes="(max-aspect-ratio: 1740/904) 193vh, 100vw" fill priority alt="" class="object-cover object-[55%_50%]" />
        <div class="veil absolute inset-0"></div>
      </div>

      <p class="op-mono text-text-mute">nexaGO apresenta</p>

      <div class="flex flex-col items-center text-center">
        <p class="op-display text-[clamp(7rem,34vw,22rem)] text-sand tabular-nums" aria-hidden="true">{{ padded() }}</p>
        <div class="mt-8 flex min-h-24 flex-col items-center gap-4" [class.is-ready]="ready()">
          @if (ready()) {
            <button type="button" class="op-cta op-cta-lg choice" (click)="choose(true)">
              <span>Entrar com som</span>
              <span class="op-cta-box" aria-hidden="true">
                <svg viewBox="0 0 24 24" class="size-5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
                  <path d="M11 5 6 9H3v6h3l5 4zM15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13" />
                </svg>
              </span>
            </button>
            <button type="button" class="op-mono choice text-text-mute underline underline-offset-4 hover:text-fg [animation-delay:120ms]" (click)="choose(false)">
              Entrar sem som
            </button>
          } @else {
            <p class="op-mono text-text-dim">Preparando a quadra</p>
          }
        </div>
      </div>

      <div>
        <div class="h-px w-full bg-line-strong">
          <div class="h-px origin-left bg-brand" [style.transform]="'scaleX(' + count() / 100 + ')'"></div>
        </div>
        <p class="op-mono mt-4 flex justify-between text-text-mute">
          <span>{{ name }}</span>
          <span>{{ year }}</span>
        </p>
      </div>
    </div>
  `,
  styles: `
    .veil {
      background:
        radial-gradient(ellipse 70% 55% at 50% 50%, rgb(0 0 0 / 0.55), transparent 75%),
        linear-gradient(to bottom, rgb(0 0 0 / 0.6), rgb(0 0 0 / 0.15) 30%, rgb(0 0 0 / 0.2) 65%, rgb(0 0 0 / 0.75));
    }

    .gate {
      /* Mesmo tempo de LEAVE_MS. */
      transition: clip-path 900ms cubic-bezier(0.76, 0, 0.24, 1);
      clip-path: inset(0 0 0 0);
    }

    .gate.is-leaving {
      clip-path: inset(0 0 100% 0);
      pointer-events: none;
    }

    .choice {
      animation: choice-in 600ms cubic-bezier(0.22, 1, 0.36, 1) both;
    }

    @keyframes choice-in {
      from {
        opacity: 0;
        transform: translateY(14px);
      }
      to {
        opacity: 1;
        transform: none;
      }
    }
  `,
})
export class OpenGate {
  /** `true` = com som. Sai quando a cortina começa a subir. */
  readonly enter = output<boolean>();
  /** Sai quando a cortina terminou de subir e a porta pode ser removida. */
  readonly gone = output<void>();

  protected readonly name = EVENT_NAME;
  protected readonly year = EVENT_YEAR;
  protected readonly count = signal(0);
  protected readonly ready = computed(() => this.count() >= 100);
  protected readonly padded = computed(() => String(this.count()).padStart(3, '0'));
  protected readonly leaving = signal(false);

  constructor() {
    const destroyRef = inject(DestroyRef);
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    afterNextRender(() => {
      if (reducedMotion) {
        this.count.set(100);
        return;
      }
      const startedAt = performance.now();
      let frame = 0;
      const step = (now: number): void => {
        const progress = Math.min(1, (now - startedAt) / LOAD_MS);
        // Acelera no meio e segura no fim, como carga de verdade.
        const eased = 1 - Math.pow(1 - progress, 3);
        this.count.set(Math.round(eased * 100));
        if (progress < 1) frame = requestAnimationFrame(step);
      };
      frame = requestAnimationFrame(step);
      destroyRef.onDestroy(() => cancelAnimationFrame(frame));
    });
  }

  protected choose(withSound: boolean): void {
    if (this.leaving()) return;
    this.leaving.set(true);
    this.enter.emit(withSound);
    setTimeout(() => this.gone.emit(), LEAVE_MS);
  }
}
