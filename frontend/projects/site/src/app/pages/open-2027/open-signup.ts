import { NgOptimizedImage } from '@angular/common';
import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, inject, viewChild } from '@angular/core';
import { RouterLink } from '@angular/router';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { RevealDirective } from '../../shared/reveal.directive';
import { OpenCta } from './open-cta';
import { BATCHES, EVENT_NAME, EVENT_VENUE, EVENT_YEAR, SIGNUP_FACTS, type SignupPhase, signupPhase } from './open-data';
import { OpenSparks } from './open-sparks';

gsap.registerPlugin(ScrollTrigger);

const HEADLINES: Record<SignupPhase, { readonly lead: string; readonly hot: string }> = {
  before: { lead: 'Abrem em', hot: '11 de janeiro.' },
  'first-batch': { lead: 'Estão', hot: 'abertas.' },
  'second-batch': { lead: 'Últimas', hot: 'vagas.' },
  closed: { lead: 'Inscrições', hot: 'encerradas.' },
};

/** Inscrições (lotes e regras) e a chamada final, sobre a foto do atleta chegando à quadra. */
@Component({
  selector: 'app-open-signup',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage, RouterLink, RevealDirective, OpenCta, OpenSparks],
  host: { class: 'block' },
  template: `
    <section class="border-t border-line-strong">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Inscrições</p>
        <h2 class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          {{ headline.lead }} <span class="text-brand">{{ headline.hot }}</span>
        </h2>

        <div class="mt-12 grid gap-4 lg:grid-cols-[1fr_1fr_1.1fr]">
          @for (batch of batches; track batch.name; let index = $index) {
            <article nxReveal [nxRevealDelay]="index * 100" class="rounded-3 border p-6 sm:p-8" [class.border-brand]="batch.phase === phase" [class.border-line-strong]="batch.phase !== phase">
              <p class="op-mono flex items-center justify-between text-text-mute">
                <span>{{ batch.name }}</span>
                @if (batch.phase === phase) {
                  <span class="rounded-1 bg-brand px-2 py-1 text-on-brand">Aberto agora</span>
                } @else {
                  <span>{{ batch.period }}</span>
                }
              </p>
              <p class="op-display mt-8 text-[clamp(4.5rem,9vw,8rem)] text-fg">{{ batch.perTeam }}</p>
              <p class="mt-2 text-base text-text-mute">por dupla · {{ batch.perAthlete }}</p>
            </article>
          }

          <ul nxReveal [nxRevealDelay]="200" class="flex flex-col justify-center gap-4 rounded-3 bg-surface-1 p-6 sm:p-8">
            @for (fact of facts; track fact) {
              <li class="flex gap-3 text-base text-fg/85 sm:text-lg">
                <svg viewBox="0 0 24 24" class="mt-1 size-5 shrink-0 text-brand" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                  <path d="m5 12 5 5 9-10" />
                </svg>
                {{ fact }}
              </li>
            }
            <li class="op-mono mt-2 border-t border-line-strong pt-4 text-text-mute">Inscrições até 28/02, para o uniforme sair com o seu nome.</li>
          </ul>
        </div>
      </div>
    </section>

    <section #finale class="relative isolate flex min-h-svh flex-col justify-end overflow-hidden bg-black">
      <div #media class="absolute inset-0 -z-10 will-change-transform">
        <img ngSrc="atleta" ngSrcset="960w, 1920w" [loaderParams]="{ fallback: 1920 }" sizes="100vw" fill alt="" class="object-cover object-[62%_50%]" />
      </div>
      <div class="absolute inset-0 -z-10 bg-[linear-gradient(to_top,#000_0%,rgba(0,0,0,0.6)_40%,rgba(0,0,0,0.25)_100%)]" aria-hidden="true"></div>
      <app-open-sparks class="-z-10" />

      <div class="mx-auto w-full max-w-[92rem] px-5 pb-8 pt-40 sm:px-8">
        <p class="op-mono text-sand">13 e 14 de março de 2027 · {{ venue }}</p>
        <h2 class="op-display mt-5 text-[clamp(4.2rem,min(17vw,23svh),16rem)] text-fg">
          <span class="block">A areia</span>
          <span class="block">está <span class="text-brand">chamando.</span></span>
        </h2>
        <div class="mt-9 flex flex-col gap-5 sm:flex-row sm:items-center sm:gap-8">
          <app-open-cta label="Abrir torneios no app" [large]="true" />
          <p class="max-w-sm text-base text-fg/75">Ative as notificações do app para saber na hora em que as inscrições abrirem.</p>
        </div>

        <footer class="op-mono mt-20 flex flex-col gap-3 border-t border-line-strong pt-5 text-text-mute sm:flex-row sm:items-center sm:justify-between">
          <p>{{ name }} {{ year }} · Regras oficiais de vôlei de praia · Pontua no ranking nexaGO</p>
          <a routerLink="/" class="text-fg underline underline-offset-4 hover:text-brand" data-cursor>nexago.com.br</a>
        </footer>
      </div>
    </section>
  `,
})
export class OpenSignup {
  protected readonly batches = BATCHES;
  protected readonly facts = SIGNUP_FACTS;
  protected readonly phase = signupPhase(new Date());
  protected readonly headline = HEADLINES[this.phase];
  protected readonly name = EVENT_NAME;
  protected readonly year = EVENT_YEAR;
  protected readonly venue = EVENT_VENUE;

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly finale = viewChild.required<ElementRef<HTMLElement>>('finale');
  private readonly media = viewChild.required<ElementRef<HTMLElement>>('media');

  constructor() {
    const destroyRef = inject(DestroyRef);

    afterNextRender(() => {
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      const ctx = gsap.context(() => {
        gsap.fromTo(
          this.media().nativeElement,
          { scale: 1.25, yPercent: -8 },
          { scale: 1, yPercent: 0, ease: 'none', scrollTrigger: { trigger: this.finale().nativeElement, start: 'top bottom', end: 'bottom bottom', scrub: true } },
        );
      }, this.host.nativeElement);
      destroyRef.onDestroy(() => ctx.revert());
    });
  }
}
