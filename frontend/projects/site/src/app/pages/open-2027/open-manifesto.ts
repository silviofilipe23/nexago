import { NgOptimizedImage } from '@angular/common';
import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, inject, viewChild } from '@angular/core';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { MANIFESTO, STATS, TICKER } from './open-data';

gsap.registerPlugin(ScrollTrigger);

/**
 * Depois do hero: a faixa que corre com os números do torneio, a frase que acende palavra por
 * palavra com a rolagem (o palco fica preso por `position: sticky`) e os quatro números.
 */
@Component({
  selector: 'app-open-manifesto',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage],
  host: { class: 'block' },
  template: `
    <div class="overflow-hidden border-y border-line-strong bg-brand py-3 text-on-brand" aria-hidden="true">
      <div class="ticker flex w-max">
        @for (copy of [0, 1]; track copy) {
          <div class="flex shrink-0">
            @for (item of ticker; track item) {
              <span class="op-display flex items-center gap-6 px-6 text-3xl sm:text-4xl">{{ item }}<span class="size-2 rotate-45 bg-on-brand"></span></span>
            }
          </div>
        }
      </div>
    </div>

    <section #scene class="relative h-[260svh]">
      <div class="sticky top-0 flex h-svh items-center overflow-hidden">
        <div #backdrop class="absolute inset-0 -z-10 opacity-35 will-change-transform">
          <img ngSrc="match" ngSrcset="960w, 1920w" [loaderParams]="{ fallback: 1920 }" sizes="100vw" fill alt="" class="object-cover" />
        </div>
        <div class="absolute inset-0 -z-10 bg-[linear-gradient(to_bottom,var(--color-bg)_0%,transparent_30%,transparent_70%,var(--color-bg)_100%)]" aria-hidden="true"></div>

        <div class="mx-auto w-full max-w-[92rem] px-5 sm:px-8">
          <p class="op-mono text-sand">O que vem aí</p>
          <p class="op-display mt-6 text-[clamp(2.9rem,9.4vw,9rem)]">
            @for (item of manifesto; track $index) {
              <span class="word inline-block" [class.text-brand]="item.hot">{{ item.word }}</span>{{ ' ' }}
            }
          </p>
        </div>
      </div>
    </section>

    <section #stats class="border-t border-line-strong">
      <dl class="mx-auto grid max-w-[92rem] grid-cols-2 lg:grid-cols-4">
        @for (stat of statList; track stat.label) {
          <div class="border-b border-line-strong px-5 py-10 odd:border-r sm:px-8 sm:py-14 lg:border-r lg:last:border-r-0">
            <dd class="op-display text-[clamp(4.5rem,13vw,11rem)] text-sand tabular-nums" [attr.data-count]="stat.value">{{ stat.value }}</dd>
            <dt class="mt-3 max-w-[14rem] text-base text-text-mute sm:text-lg">{{ stat.label }}</dt>
          </div>
        }
      </dl>
    </section>
  `,
  styles: `
    .ticker {
      animation: ticker 38s linear infinite;
    }

    @keyframes ticker {
      to {
        transform: translateX(-50%);
      }
    }
  `,
})
export class OpenManifesto {
  protected readonly ticker = TICKER;
  protected readonly manifesto = MANIFESTO;
  protected readonly statList = STATS;

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly scene = viewChild.required<ElementRef<HTMLElement>>('scene');
  private readonly backdrop = viewChild.required<ElementRef<HTMLElement>>('backdrop');
  private readonly stats = viewChild.required<ElementRef<HTMLElement>>('stats');

  constructor() {
    const destroyRef = inject(DestroyRef);

    afterNextRender(() => {
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      const ctx = gsap.context(() => {
        const scrollTrigger = { trigger: this.scene().nativeElement, start: 'top top', end: 'bottom bottom', scrub: 0.4 };
        gsap.fromTo('.word', { opacity: 0.12, y: 14 }, { opacity: 1, y: 0, ease: 'none', stagger: 0.5, scrollTrigger });
        gsap.fromTo(this.backdrop().nativeElement, { scale: 1 }, { scale: 1.2, ease: 'none', scrollTrigger });

        for (const node of this.stats().nativeElement.querySelectorAll<HTMLElement>('[data-count]')) {
          const counter = { value: 0 };
          gsap.to(counter, {
            value: Number(node.dataset['count']),
            duration: 1.6,
            ease: 'power3.out',
            scrollTrigger: { trigger: node, start: 'top 88%', once: true },
            onUpdate: () => {
              node.textContent = String(Math.round(counter.value));
            },
          });
        }
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }
}
