import { NgOptimizedImage } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  afterNextRender,
  computed,
  inject,
  input,
  signal,
  viewChild,
} from '@angular/core';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { OpenCta } from './open-cta';
import { EVENT_VENUE, countdownTarget, countdownTo, signupPhase } from './open-data';
import { OpenSparks } from './open-sparks';
import { OpenTilt } from './open-tilt';

gsap.registerPlugin(ScrollTrigger);

const TITLE_LINES: readonly string[] = ['Beach', 'Volley', 'Open'];

/** Zoom de base da foto quando há mouse: abre a folga para ela deslizar sem mostrar a borda. */
const PHOTO_ZOOM = 1.06;
/** Quanto a foto desliza para cada lado, em % do próprio tamanho. Tem de caber na folga do zoom. */
const PHOTO_DRIFT_PERCENT = 1.5;
/**
 * Inclinação máxima do título: menor que a dos cartões, porque ele é muito maior. No template, quem
 * inclina é um bloco interno, a partir da borda esquerda: pelo centro, as letras sairiam da tela.
 */
const TITLE_TILT_DEG = 3;

function letters(word: string): readonly string[] {
  return [...word];
}

function twoDigits(value: number): string {
  return String(value).padStart(2, '0');
}

/**
 * Primeira tela: a bola sob os refletores, o nome do torneio subindo letra por letra quando a
 * porta abre, a data e a contagem para a abertura das inscrições.
 */
@Component({
  selector: 'app-open-hero',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage, OpenCta, OpenSparks, OpenTilt],
  host: { class: 'block' },
  template: `
    <section class="relative isolate flex min-h-svh flex-col justify-end overflow-hidden bg-black" [class.is-in]="entered()">
      <div #media class="absolute inset-0 -z-10 will-change-transform">
        <!-- Camada própria para o mouse: a rolagem move o pai, o ponteiro move esta. -->
        <div #photo class="absolute inset-0 will-change-transform">
          <img ngSrc="final" ngSrcset="960w, 1920w" [loaderParams]="{ fallback: 1920 }" sizes="100vw" fill priority alt="" class="object-cover object-[68%_30%]" />
        </div>
      </div>
      <div #glow class="glow -z-10" aria-hidden="true"></div>
      <div class="absolute inset-0 -z-10 bg-[linear-gradient(to_top,#000_4%,rgba(0,0,0,0.55)_45%,rgba(0,0,0,0.2)_100%)]" aria-hidden="true"></div>
      <div class="absolute inset-0 -z-10 bg-[radial-gradient(circle_at_70%_30%,transparent_0%,rgba(0,0,0,0.5)_70%)]" aria-hidden="true"></div>
      <app-open-sparks class="-z-10" />

      <div #content class="mx-auto w-full max-w-[92rem] px-5 pb-8 pt-28 sm:px-8 sm:pb-10">
        <p class="fade op-mono flex flex-wrap items-center gap-x-4 gap-y-2 text-sand">
          <span class="flex items-center gap-2"><span class="size-1.5 animate-pulse rounded-full bg-brand" aria-hidden="true"></span>13 e 14 de março de 2027</span>
          <span class="text-text-mute">{{ venue }}</span>
        </p>

        <h1 [opTilt]="titleTilt" class="op-display mt-5 text-[clamp(4.4rem,min(24vw,21svh),17rem)] text-fg" aria-label="Beach Volley Open 2027">
          <!-- Quem inclina é este bloco, a partir da borda esquerda; o h1 fica parado e só escuta o mouse. -->
          <span class="op-tilt block origin-left" aria-hidden="true">
          @for (line of lines; track line.word; let row = $index) {
            <span #line class="block overflow-hidden whitespace-nowrap pb-[0.04em]" aria-hidden="true">
              @for (letter of line.letters; track $index; let col = $index) {
                <span class="letter" [style.animation-delay.ms]="row * 130 + col * 38">{{ letter }}</span>
              }
              @if ($last) {
                <span class="letter op-outline ml-[0.12em]" [style.animation-delay.ms]="row * 130 + 260">27</span>
              }
            </span>
          }
          </span>
        </h1>

        <div class="fade mt-8 flex flex-col gap-8 border-t border-line-strong pt-6 [animation-delay:900ms] lg:flex-row lg:items-end lg:justify-between">
          <div class="max-w-xl">
            <p class="hidden text-pretty text-lg leading-relaxed text-fg/85 sm:block sm:text-xl">
              O torneio de vôlei de praia da nexaGO. Sessenta e quatro duplas, quatro quadras, finais ao vivo e um anel para
              quem ficar por último na areia.
            </p>
            <div class="sm:mt-6"><app-open-cta [large]="true" /></div>
          </div>

          <div class="shrink-0" role="timer" [attr.aria-label]="target.label">
            <p class="op-mono text-text-mute">{{ target.label }}</p>
            <div class="mt-3 flex gap-4 sm:gap-6">
              @for (unit of units(); track unit.label) {
                <div>
                  <p class="op-display text-6xl text-sand tabular-nums sm:text-7xl">{{ unit.value }}</p>
                  <p class="op-mono mt-1.5 text-text-dim">{{ unit.label }}</p>
                </div>
              }
            </div>
          </div>
        </div>

        <p class="fade op-mono mt-8 flex items-center gap-3 text-text-dim [animation-delay:1300ms]">
          <span class="cue h-8 w-px bg-sand" aria-hidden="true"></span>Role para descobrir
        </p>
      </div>
    </section>
  `,
  styles: `
    .letter {
      display: inline-block;
      transform: translateY(112%) rotate(6deg);
    }

    .fade {
      opacity: 0;
    }

    .is-in .letter {
      animation: letter-up 1000ms cubic-bezier(0.19, 1, 0.22, 1) both;
    }

    .is-in .fade {
      animation: fade-up 900ms cubic-bezier(0.22, 1, 0.36, 1) 500ms both;
    }

    /* Refletor que segue o ponteiro sobre a foto; só acende com mouse. */
    .glow {
      position: absolute;
      top: 0;
      left: 0;
      width: 70vmax;
      height: 70vmax;
      border-radius: 50%;
      background: radial-gradient(circle, rgba(255, 176, 96, 0.3) 0%, rgba(255, 176, 96, 0.08) 38%, transparent 62%);
      mix-blend-mode: screen;
      opacity: 0;
      pointer-events: none;
      will-change: transform, opacity;
    }

    .cue {
      transform-origin: top;
      animation: cue 1800ms cubic-bezier(0.65, 0, 0.35, 1) infinite;
    }

    @keyframes letter-up {
      to {
        transform: none;
      }
    }

    @keyframes fade-up {
      from {
        opacity: 0;
        transform: translateY(20px);
      }
      to {
        opacity: 1;
        transform: none;
      }
    }

    @keyframes cue {
      0% {
        transform: scaleY(0);
      }
      50% {
        transform: scaleY(1);
      }
      100% {
        transform: scaleY(1) translateY(100%);
        opacity: 0;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .letter {
        transform: none;
      }
      .fade {
        opacity: 1;
      }
    }
  `,
})
export class OpenHero {
  /** A porta abriu: é a deixa para o título entrar. */
  readonly entered = input(false);

  protected readonly venue = EVENT_VENUE;
  protected readonly titleTilt = TITLE_TILT_DEG;
  protected readonly lines = TITLE_LINES.map((word) => ({ word, letters: letters(word) }));
  protected readonly target = countdownTarget(signupPhase(new Date()));

  private readonly now = signal(new Date());
  protected readonly units = computed(() => {
    const left = countdownTo(this.target.target, this.now());
    return [
      { value: twoDigits(left.days), label: 'dias' },
      { value: twoDigits(left.hours), label: 'horas' },
      { value: twoDigits(left.minutes), label: 'min' },
      { value: twoDigits(left.seconds), label: 'seg' },
    ];
  });

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly media = viewChild.required<ElementRef<HTMLElement>>('media');
  private readonly photo = viewChild.required<ElementRef<HTMLElement>>('photo');
  private readonly glow = viewChild.required<ElementRef<HTMLElement>>('glow');
  private readonly content = viewChild.required<ElementRef<HTMLElement>>('content');

  constructor() {
    const destroyRef = inject(DestroyRef);
    const clock = setInterval(() => this.now.set(new Date()), 1000);
    destroyRef.onDestroy(() => clearInterval(clock));

    afterNextRender(() => {
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      const ctx = gsap.context(() => {
        const scrollTrigger = { trigger: this.host.nativeElement, start: 'top top', end: 'bottom top', scrub: true };
        gsap.to(this.media().nativeElement, { yPercent: 16, scale: 1.12, ease: 'none', scrollTrigger });
        gsap.to(this.content().nativeElement, { autoAlpha: 0, y: -70, ease: 'none', scrollTrigger });
        this.followPointer(destroyRef);
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }

  /**
   * A foto desliza contra o ponteiro e um refletor o acompanha. Só com mouse: no toque não há
   * ponteiro parado sobre a tela, e a foto fica como estava.
   */
  private followPointer(destroyRef: DestroyRef): void {
    if (!window.matchMedia('(hover: hover) and (pointer: fine)').matches) return;

    const host = this.host.nativeElement;
    const photo = this.photo().nativeElement;
    const glow = this.glow().nativeElement;
    const drift = { duration: 0.9, ease: 'power3.out' };
    const light = { duration: 0.5, ease: 'power3.out' };

    // A folga do zoom (metade de PHOTO_ZOOM - 1 de cada lado) cobre o deslocamento máximo.
    gsap.set(photo, { scale: PHOTO_ZOOM });
    gsap.set(glow, { xPercent: -50, yPercent: -50 });
    const photoX = gsap.quickTo(photo, 'xPercent', drift);
    const photoY = gsap.quickTo(photo, 'yPercent', drift);
    const glowX = gsap.quickTo(glow, 'x', light);
    const glowY = gsap.quickTo(glow, 'y', light);

    const onMove = (event: PointerEvent): void => {
      if (event.pointerType !== 'mouse') return;
      const box = host.getBoundingClientRect();
      const x = event.clientX - box.left;
      const y = event.clientY - box.top;
      photoX((0.5 - x / box.width) * PHOTO_DRIFT_PERCENT * 2);
      photoY((0.5 - y / box.height) * PHOTO_DRIFT_PERCENT * 2);
      glowX(x);
      glowY(y);
      gsap.to(glow, { opacity: 1, duration: 0.6, overwrite: 'auto' });
    };
    const onLeave = (): void => {
      photoX(0);
      photoY(0);
      gsap.to(glow, { opacity: 0, duration: 0.8, overwrite: 'auto' });
    };

    host.addEventListener('pointermove', onMove, { passive: true });
    host.addEventListener('pointerleave', onLeave);
    destroyRef.onDestroy(() => {
      host.removeEventListener('pointermove', onMove);
      host.removeEventListener('pointerleave', onLeave);
    });
  }
}
