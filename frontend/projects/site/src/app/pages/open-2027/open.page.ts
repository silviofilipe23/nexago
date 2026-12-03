import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, inject, signal, viewChild } from '@angular/core';
import { Meta, Title } from '@angular/platform-browser';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { HOME_IMAGE_LOADER } from '../../../lib/home-images';
import { OpenAttractions } from './open-attractions';
import { OpenAudio } from './open-audio';
import { OpenCategories } from './open-categories';
import { OpenCta } from './open-cta';
import { OpenDraw } from './open-draw';
import { OpenExtras } from './open-extras';
import { OpenGate } from './open-gate';
import { OpenHero } from './open-hero';
import { OpenJersey } from './open-jersey';
import { OpenKit } from './open-kit';
import { OpenManifesto } from './open-manifesto';
import { OpenPodiumGifts } from './open-podium-gifts';
import { OpenSignup } from './open-signup';
import { OpenSponsors } from './open-sponsors';
import { OpenSunday } from './open-sunday';

const PAGE_TITLE = 'nexaGO Beach Volley Open 2027 · 13 de março';
const PAGE_DESCRIPTION =
  'O torneio de vôlei de praia da nexaGO: 64 duplas, 4 categorias, 4 quadras de jogo, finais ao vivo, anel de campeão e prêmio em dinheiro no Open. Inscrições pelo app a partir de 11 de janeiro.';

/** A música cresce até as finais (pouco depois da metade da página) e baixa para a chamada do fim. */
const MUSIC_PEAK_AT = 0.57;
const MUSIC_FLOOR = 0.12;
const MUSIC_OUTRO = 0.45;

function musicIntensity(progress: number): number {
  if (progress <= MUSIC_PEAK_AT) return MUSIC_FLOOR + (1 - MUSIC_FLOOR) * (progress / MUSIC_PEAK_AT);
  return 1 - (1 - MUSIC_OUTRO) * ((progress - MUSIC_PEAK_AT) / (1 - MUSIC_PEAK_AT));
}

/**
 * Página de pré-lançamento do nexaGO Beach Volley Open 2027 (`/open-2027`). Sai sem o cabeçalho
 * e o rodapé do site (ver `BARE_PREFIXES` em `app.ts`): tem cabeçalho próprio, porta de entrada
 * com escolha de som, trilha que acompanha a rolagem e é sempre noturna (`nx-night`).
 */
@Component({
  selector: 'app-open-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OpenGate, OpenHero, OpenManifesto, OpenAttractions, OpenCategories, OpenDraw, OpenSunday, OpenJersey, OpenKit, OpenPodiumGifts, OpenExtras, OpenSponsors, OpenSignup, OpenCta],
  providers: [HOME_IMAGE_LOADER],
  host: { class: 'nx-night block bg-bg', '(window:scroll)': 'onScroll()', '(window:pointermove)': 'onPointer($event)' },
  template: `
    @if (gateOpen()) {
      <app-open-gate (enter)="onEnter($event)" (gone)="gateOpen.set(false)" />
    }

    <div class="fixed inset-x-0 top-0 z-50 h-0.5" aria-hidden="true"><div #progress class="h-full origin-left scale-x-0 bg-brand"></div></div>

    <header class="pointer-events-none fixed inset-x-0 top-0 z-40 flex items-center justify-between gap-4 p-4 sm:p-6">
      <a href="/" class="pointer-events-auto flex items-center gap-3" aria-label="nexaGO, página inicial" data-cursor>
        <img src="brand/logo.png" width="36" height="36" alt="" class="size-9" />
      </a>

      <div class="pointer-events-auto flex items-center gap-3">
        <button
          type="button"
          class="sound flex h-[3.1rem] items-center gap-3 rounded-1 border border-line-strong bg-glass px-3.5 backdrop-blur"
          [class.is-playing]="soundOn()"
          [attr.aria-pressed]="soundOn()"
          aria-label="Som da página"
          (click)="toggleSound()"
          data-cursor
        >
          <span class="flex h-4 items-end gap-[3px]" aria-hidden="true"><i></i><i></i><i></i><i></i></span>
          <span class="op-mono hidden text-fg sm:inline">{{ soundOn() ? 'Som ligado' : 'Som desligado' }}</span>
        </button>
        <div class="hidden sm:block"><app-open-cta label="Abrir no app" /></div>
      </div>
    </header>

    <app-open-hero [entered]="entered()" />
    <app-open-manifesto />
    <app-open-attractions />
    <app-open-categories />
    <app-open-draw />
    <app-open-sunday (finalStarted)="audio.spark()" />
    <app-open-jersey />
    <app-open-kit />
    <app-open-podium-gifts />
    <app-open-extras />
    <app-open-sponsors />
    <app-open-signup />

    <!-- Barra do celular: o CTA do cabeçalho não cabe lá em cima. -->
    <div class="mobile-cta fixed inset-x-0 bottom-0 z-40 p-3 sm:hidden" [class.is-shown]="barShown()">
      <app-open-cta />
    </div>

    <div class="grain pointer-events-none fixed inset-0 z-[60]" aria-hidden="true"></div>
    <div #cursor class="cursor pointer-events-none fixed left-0 top-0 z-[70] hidden rounded-full border border-fg" [class.is-hover]="cursorHover()" aria-hidden="true"></div>
  `,
  styles: `
    .sound i {
      display: block;
      width: 3px;
      height: 3px;
      background: var(--color-text-mute);
      transition: height 200ms;
    }

    .sound.is-playing i {
      background: var(--color-brand);
      animation: bars 900ms ease-in-out infinite alternate;
    }

    .sound.is-playing i:nth-child(2) {
      animation-delay: -300ms;
    }

    .sound.is-playing i:nth-child(3) {
      animation-delay: -600ms;
    }

    .sound.is-playing i:nth-child(4) {
      animation-delay: -150ms;
    }

    @keyframes bars {
      from {
        height: 3px;
      }
      to {
        height: 16px;
      }
    }

    .mobile-cta {
      transform: translateY(110%);
      transition: transform 400ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .mobile-cta.is-shown {
      transform: none;
    }

    .mobile-cta ::ng-deep .op-cta {
      display: flex;
      justify-content: space-between;
      box-shadow: 0 10px 40px rgba(0, 0, 0, 0.6);
    }

    /* Grão de filme por cima de tudo: tira a cara de tela e junta as fotos com o desenhado. */
    .grain {
      opacity: 0.09;
      mix-blend-mode: overlay;
      background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='220' height='220'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.85' numOctaves='2' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23n)'/%3E%3C/svg%3E");
    }

    .cursor {
      width: 28px;
      height: 28px;
      margin: -14px 0 0 -14px;
      mix-blend-mode: difference;
      transition: width 250ms, height 250ms, margin 250ms, background-color 250ms;
    }

    .cursor.is-hover {
      width: 64px;
      height: 64px;
      margin: -32px 0 0 -32px;
      background: var(--color-fg);
    }

    @media (hover: hover) and (pointer: fine) {
      .cursor {
        display: block;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .cursor {
        display: none;
      }
    }
  `,
})
export class OpenPage {
  protected readonly gateOpen = signal(true);
  protected readonly entered = signal(false);
  protected readonly soundOn = signal(false);
  protected readonly cursorHover = signal(false);
  /** Barra do celular: some no hero e na chamada final, que já têm o botão na tela. */
  protected readonly barShown = signal(false);
  protected readonly audio = new OpenAudio();

  private readonly progress = viewChild.required<ElementRef<HTMLElement>>('progress');
  private readonly cursor = viewChild.required<ElementRef<HTMLElement>>('cursor');

  constructor() {
    const title = inject(Title);
    const meta = inject(Meta);
    const previousTitle = title.getTitle();
    const previousDescription = meta.getTag('name="description"')?.content ?? '';
    title.setTitle(PAGE_TITLE);
    meta.updateTag({ name: 'description', content: PAGE_DESCRIPTION });

    // A porta cobre a tela: a página não rola atrás dela.
    const root = document.documentElement;
    root.style.overflow = 'hidden';
    window.scrollTo({ top: 0, behavior: 'instant' });

    afterNextRender(() => this.onScroll());

    inject(DestroyRef).onDestroy(() => {
      this.audio.dispose();
      root.style.overflow = '';
      title.setTitle(previousTitle);
      meta.updateTag({ name: 'description', content: previousDescription });
    });
  }

  protected onEnter(withSound: boolean): void {
    document.documentElement.style.overflow = '';
    this.entered.set(true);
    if (withSound) this.soundOn.set(this.audio.start());
    this.onScroll();
    // A barra de rolagem voltou: os gatilhos medem de novo.
    ScrollTrigger.refresh();
  }

  protected toggleSound(): void {
    const next = !this.soundOn();
    if (next && !this.audio.start()) return;
    this.audio.setMuted(!next);
    this.soundOn.set(next);
    this.onScroll();
  }

  protected onScroll(): void {
    const root = document.documentElement;
    const range = root.scrollHeight - window.innerHeight;
    const progress = range > 0 ? Math.min(1, Math.max(0, window.scrollY / range)) : 0;
    this.progress().nativeElement.style.transform = `scaleX(${progress})`;
    this.audio.setIntensity(musicIntensity(progress));
    this.barShown.set(window.scrollY > window.innerHeight * 0.8 && range - window.scrollY > window.innerHeight * 0.9);
  }

  protected onPointer(event: PointerEvent): void {
    if (event.pointerType !== 'mouse') return;
    this.cursor().nativeElement.style.transform = `translate3d(${event.clientX}px, ${event.clientY}px, 0)`;
    const target = event.target as Element | null;
    this.cursorHover.set(Boolean(target?.closest?.('[data-cursor]')));
  }
}
