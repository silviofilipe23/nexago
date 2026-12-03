import { NgOptimizedImage } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  afterNextRender,
  computed,
  effect,
  inject,
  output,
  signal,
  untracked,
  viewChild,
} from '@angular/core';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { SCHEDULE } from './open-data';
import { OpenSparks } from './open-sparks';

gsap.registerPlugin(ScrollTrigger);

/** Céus do dia, do amanhecer à noite do pódio: a rolagem atravessa de um para o outro. */
const SKIES: readonly string[] = [
  'linear-gradient(to top, #f0a35e 0%, #5b7fa6 45%, #1c2d4a 100%)',
  'linear-gradient(to top, #cfe3f0 0%, #6fa8d6 50%, #2f6fb0 100%)',
  'linear-gradient(to top, #ffb347 0%, #e8743b 38%, #6b3a5b 100%)',
  'linear-gradient(to top, #ff6a1a 0%, #5a1f3d 45%, #0b0b1a 100%)',
  'linear-gradient(to top, #1a0f1f 0%, #07070d 60%, #050505 100%)',
];

/**
 * O dia do torneio contado pela rolagem: o palco fica preso, o céu atravessa o dia, o sol cruza
 * a tela em arco e cada horário da programação toma o centro. Nas finais a quadra central ganha
 * a chuva de faíscas, e a página é avisada para estalar o som.
 */
@Component({
  selector: 'app-open-sunday',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage, OpenSparks],
  host: { class: 'block' },
  template: `
    <section #scene class="relative" [style.height]="reducedMotion ? null : sceneHeight">
      <div class="top-0 flex min-h-svh flex-col overflow-hidden" [class.sticky]="!reducedMotion" [class.h-svh]="!reducedMotion">
        @for (sky of skies; track $index) {
          <div class="sky absolute inset-0 -z-20" [style.background]="sky" [style.opacity]="$index === 0 ? 1 : 0"></div>
        }
        <div #sun class="sun absolute -z-10 size-[26vmin] rounded-full" aria-hidden="true"></div>
        <div class="absolute inset-0 -z-10 bg-[linear-gradient(to_top,rgba(5,5,5,0.92)_0%,rgba(5,5,5,0.35)_45%,rgba(5,5,5,0.55)_100%)]" aria-hidden="true"></div>
        <app-open-sparks class="-z-10" mode="fountain" [active]="!reducedMotion && current().final === true" />

        <!-- A quadra central no rodapé do palco. No celular sobe a altura do botão fixo de baixo, para ele não cobrir a quadra. -->
        <div class="absolute inset-x-0 bottom-[5.25rem] -z-10 h-[22%] w-full sm:bottom-0" aria-hidden="true">
          <img ngSrc="rede" ngSrcset="800w, 1600w" [loaderParams]="{ fallback: 1600 }" sizes="(min-width: 1024px) 60vw, 100vw" fill alt="" class="object-contain object-bottom" />
        </div>

        <div class="mx-auto grid w-full max-w-[92rem] flex-1 items-center gap-10 px-5 pb-10 pt-24 sm:px-8 lg:grid-cols-[1.25fr_1fr]">
          <div>
            <p class="op-mono text-sand">Programação · Sábado, 13/03</p>
            <h2 class="op-display mt-4 text-[clamp(2.4rem,5vw,4.5rem)] text-fg">O sábado, hora a hora</h2>

            <div class="mt-8" aria-live="polite">
              <p class="op-mono flex items-center gap-3 text-fg">
                {{ current().day }}
                @if (current().final) {
                  <span class="rounded-1 bg-live px-2 py-1 text-fg">Final · ao vivo</span>
                }
              </p>
              <p class="op-display text-[clamp(6rem,21vw,17rem)] text-fg tabular-nums">{{ current().time }}</p>
              <p class="op-display text-[clamp(2.2rem,5.4vw,5rem)]" [class.text-brand]="current().final" [class.text-sand]="!current().final">
                {{ current().title }}
              </p>
              @if (current().note; as note) {
                <p class="mt-3 text-lg text-fg/80 sm:text-xl">{{ note }}</p>
              }
            </div>
          </div>

          <ol class="border-l border-line-strong lg:block" [class.hidden]="!reducedMotion">
            @for (moment of schedule; track moment.time; let index = $index) {
              <li class="moment flex items-baseline gap-5 py-2.5 pl-6" [class.is-on]="reducedMotion || index === active()" [class.is-past]="index < active()">
                <span class="op-display w-24 shrink-0 text-3xl tabular-nums">{{ moment.time }}</span>
                <span class="text-base font-600">{{ moment.title }}</span>
              </li>
            }
          </ol>
        </div>
      </div>
    </section>
  `,
  styles: `
    .sun {
      left: 0;
      top: 0;
      background: radial-gradient(circle, #fff3d6 0%, #ffd27a 38%, rgba(255, 150, 60, 0) 70%);
      filter: blur(2px);
    }

    .moment {
      position: relative;
      color: var(--color-text-dim);
      transition: color 400ms, transform 500ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .moment::before {
      content: '';
      position: absolute;
      left: -4px;
      top: 50%;
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--color-line-strong);
      transition: background-color 400ms, transform 400ms;
    }

    .moment.is-past {
      color: var(--color-text-mute);
    }

    .moment.is-on {
      color: var(--color-fg);
      transform: translateX(10px);
    }

    .moment.is-on::before {
      background: var(--color-brand);
      transform: scale(1.8);
    }
  `,
})
export class OpenSunday {
  /** Uma final entrou em cena. */
  readonly finalStarted = output<void>();

  protected readonly schedule = SCHEDULE;
  protected readonly skies = SKIES;
  protected readonly reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  protected readonly sceneHeight = `${SCHEDULE.length * 70 + 100}svh`;
  protected readonly active = signal(0);
  protected readonly current = computed(() => SCHEDULE[this.active()]);

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly scene = viewChild.required<ElementRef<HTMLElement>>('scene');
  private readonly sun = viewChild.required<ElementRef<HTMLElement>>('sun');

  constructor() {
    const destroyRef = inject(DestroyRef);

    effect(() => {
      if (this.current().final) untracked(() => this.finalStarted.emit());
    });

    afterNextRender(() => {
      if (this.reducedMotion) return;
      const ctx = gsap.context(() => {
        const timeline = gsap.timeline({
          defaults: { ease: 'none' },
          scrollTrigger: {
            trigger: this.scene().nativeElement,
            start: 'top top',
            end: 'bottom bottom',
            scrub: 0.5,
            onUpdate: (self) => this.active.set(Math.min(SCHEDULE.length - 1, Math.floor(self.progress * SCHEDULE.length))),
          },
        });

        const skies = gsap.utils.toArray<HTMLElement>('.sky');
        skies.slice(1).forEach((sky, index) => timeline.to(sky, { opacity: 1, duration: 1 }, index));

        // O sol nasce à esquerda, passa alto ao meio-dia e se põe à direita antes do pódio.
        const span = skies.length - 1;
        const sun = this.sun().nativeElement;
        timeline.fromTo(sun, { xPercent: -40, x: 0 }, { x: () => window.innerWidth, duration: span }, 0);
        timeline.fromTo(sun, { y: () => window.innerHeight * 0.7 }, { y: () => window.innerHeight * 0.08, duration: span / 2, ease: 'sine.out' }, 0);
        timeline.to(sun, { y: () => window.innerHeight * 0.85, duration: span / 2, ease: 'sine.in' }, span / 2);
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }
}
