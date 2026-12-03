import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, inject, signal, viewChild } from '@angular/core';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { OpenAttractionArt } from './open-attraction-art';
import { ATTRACTIONS } from './open-data';

gsap.registerPlugin(ScrollTrigger);

/**
 * As atrações em rolagem horizontal: o palco fica preso (sticky) e a rolagem vertical empurra a
 * fila de painéis para o lado. Com movimento reduzido os painéis viram uma pilha vertical comum.
 */
@Component({
  selector: 'app-open-attractions',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OpenAttractionArt],
  host: { class: 'block' },
  template: `
    <section #scene id="atracoes" class="relative" [class.is-static]="reducedMotion" [style.height]="reducedMotion ? null : sceneHeight">
      <div class="stage sticky top-0 flex h-svh flex-col overflow-hidden">
        <header class="mx-auto flex w-full max-w-[92rem] items-end justify-between gap-6 px-5 pb-4 pt-24 sm:px-8">
          <h2 class="op-display text-[clamp(2.6rem,6vw,5.5rem)] text-fg">As atrações</h2>
          <p class="op-display text-3xl text-sand tabular-nums sm:text-5xl" aria-hidden="true">
            {{ pad(active() + 1) }}<span class="text-text-dim"> / {{ pad(attractions.length) }}</span>
          </p>
        </header>

        <div #track class="track flex min-h-0 flex-1 will-change-transform">
          @for (attraction of attractions; track attraction.art; let index = $index) {
            <article class="panel grid w-screen shrink-0 grid-rows-[minmax(0,1fr)_auto] gap-6 px-5 pb-24 sm:px-8 sm:pb-8 lg:grid-cols-2 lg:grid-rows-1 lg:items-center lg:gap-16 lg:pb-12">
              <div class="min-h-0 lg:h-[72%]">
                <app-open-attraction-art [art]="attraction.art" [active]="reducedMotion || active() === index" />
              </div>
              <div class="max-w-xl">
                <p class="op-mono text-brand">{{ pad(index + 1) }} · {{ attraction.tag }}</p>
                <h3 class="op-display mt-4 text-[clamp(2.8rem,6.6vw,6.5rem)] text-fg">{{ attraction.title }}</h3>
                <p class="mt-5 text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">{{ attraction.text }}</p>
                @if (attraction.detail; as detail) {
                  <p class="mt-4 text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">{{ detail }}</p>
                }
              </div>
            </article>
          }
        </div>

        <div class="h-px bg-line-strong" aria-hidden="true"><div #bar class="h-px origin-left scale-x-0 bg-brand"></div></div>
      </div>
    </section>
  `,
  styles: `
    .is-static .stage {
      position: static;
      height: auto;
    }

    .is-static .track {
      flex-direction: column;
    }

    .is-static .panel {
      min-height: 80svh;
    }
  `,
})
export class OpenAttractions {
  protected readonly attractions = ATTRACTIONS;
  protected readonly reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  /** Uma tela de rolagem por painel. */
  protected readonly sceneHeight = `${ATTRACTIONS.length * 100}svh`;
  protected readonly active = signal(0);

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly scene = viewChild.required<ElementRef<HTMLElement>>('scene');
  private readonly track = viewChild.required<ElementRef<HTMLElement>>('track');
  private readonly bar = viewChild.required<ElementRef<HTMLElement>>('bar');

  constructor() {
    const destroyRef = inject(DestroyRef);

    afterNextRender(() => {
      if (this.reducedMotion) return;
      const last = ATTRACTIONS.length - 1;
      const ctx = gsap.context(() => {
        const scrollTrigger: ScrollTrigger.Vars = {
          trigger: this.scene().nativeElement,
          start: 'top top',
          end: 'bottom bottom',
          scrub: 0.5,
          // Cada painel para centrado: a rolagem encaixa no mais próximo.
          // Sem inércia: encaixa no painel mais próximo de onde a rolagem parou, sem pular painéis.
          snap: { snapTo: 1 / last, inertia: false, duration: { min: 0.2, max: 0.5 }, delay: 0.08, ease: 'power2.inOut' },
          invalidateOnRefresh: true,
          onUpdate: (self) => this.active.set(Math.round(self.progress * last)),
        };
        gsap.to(this.track().nativeElement, { x: () => -window.innerWidth * last, ease: 'none', scrollTrigger });
        gsap.to(this.bar().nativeElement, { scaleX: 1, ease: 'none', scrollTrigger: { ...scrollTrigger, onUpdate: undefined, snap: undefined } });
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }

  protected pad(value: number): string {
    return String(value).padStart(2, '0');
  }
}
