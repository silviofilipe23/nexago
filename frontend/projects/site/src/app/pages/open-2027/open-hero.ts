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

gsap.registerPlugin(ScrollTrigger);

const TITLE_LINES: readonly string[] = ['Beach', 'Volley', 'Open'];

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
  imports: [NgOptimizedImage, OpenCta, OpenSparks],
  host: { class: 'block' },
  template: `
    <section class="relative isolate flex min-h-svh flex-col justify-end overflow-hidden bg-black" [class.is-in]="entered()">
      <div #media class="absolute inset-0 -z-10 will-change-transform">
        <img ngSrc="final" ngSrcset="960w, 1920w" [loaderParams]="{ fallback: 1920 }" sizes="100vw" fill priority alt="" class="object-cover object-[68%_30%]" />
      </div>
      <div class="absolute inset-0 -z-10 bg-[linear-gradient(to_top,#000_4%,rgba(0,0,0,0.55)_45%,rgba(0,0,0,0.2)_100%)]" aria-hidden="true"></div>
      <div class="absolute inset-0 -z-10 bg-[radial-gradient(circle_at_70%_30%,transparent_0%,rgba(0,0,0,0.5)_70%)]" aria-hidden="true"></div>
      <app-open-sparks class="-z-10" />

      <div #content class="mx-auto w-full max-w-[92rem] px-5 pb-8 pt-28 sm:px-8 sm:pb-10">
        <p class="fade op-mono flex flex-wrap items-center gap-x-4 gap-y-2 text-sand">
          <span class="flex items-center gap-2"><span class="size-1.5 animate-pulse rounded-full bg-brand" aria-hidden="true"></span>13 e 14 de março de 2027</span>
          <span class="text-text-mute">{{ venue }}</span>
        </p>

        <h1 class="op-display mt-5 text-[clamp(4.4rem,min(24vw,21svh),17rem)] text-fg" aria-label="Beach Volley Open 2027">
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
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }
}
