import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, inject, signal, viewChild } from '@angular/core';
import { Meta, Title } from '@angular/platform-browser';
import { OpenArena } from './open-arena';
import { OpenAthletes } from './open-athletes';
import { OpenAudio } from './open-audio';
import { OpenBracket } from './open-bracket';
import { APP_TOURNAMENTS_URL, EVENT_NAME, EVENT_VENUE, EVENT_YEAR } from './open-data';
import { OpenInfo } from './open-info';
import { OpenSignup } from './open-signup';
import { OpenSponsors } from './open-sponsors';
import { OpenStage } from './open-stage';
import { OpenTorneio } from './open-torneio';

const PAGE_TITLE = 'nexaGO Beach Volley Open 2027 · 13 de março';
const PAGE_DESCRIPTION =
  'O torneio de vôlei de praia da nexaGO: 64 duplas, 4 categorias, 4 quadras de jogo, finais ao vivo, anel de campeão e prêmio em dinheiro no Open. Inscrições pelo app a partir de 11 de janeiro.';
const FONTS_URL = 'https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@400;500;700&family=Space+Mono:wght@400;700&display=swap';
const PAGE_THEME_COLOR = '#f4f1ec';

/** A música cresce até a parada do show (perto do meio da página) e baixa para a chamada do fim. */
const MUSIC_PEAK_AT = 0.5;
const MUSIC_FLOOR = 0.12;
const MUSIC_OUTRO = 0.45;

function musicIntensity(progress: number): number {
  if (progress <= MUSIC_PEAK_AT) return MUSIC_FLOOR + (1 - MUSIC_FLOOR) * (progress / MUSIC_PEAK_AT);
  return 1 - (1 - MUSIC_OUTRO) * ((progress - MUSIC_PEAK_AT) / (1 - MUSIC_PEAK_AT));
}

const NAV: readonly { readonly id: string; readonly label: string }[] = [
  { id: 'torneio', label: 'Torneio' },
  { id: 'chaves', label: 'Chaves' },
  { id: 'atletas', label: 'Atletas' },
  { id: 'arena', label: 'Arena' },
  { id: 'info', label: 'Info' },
];

/**
 * Página do nexaGO Beach Volley Open 2027 (`/open-2027`): editorial, clara, com a bola oficial em
 * 3D no hero e o roteiro dela pela arena na rolagem (`OpenStage`). Sai sem o cabeçalho e o rodapé
 * do site (ver `BARE_PREFIXES` em `app.ts`): tem os seus. As fontes da página (Space Grotesk e
 * Space Mono) entram só aqui, por um link no `head` que sai junto com a página.
 */
@Component({
  selector: 'app-open-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OpenStage, OpenTorneio, OpenBracket, OpenAthletes, OpenArena, OpenInfo, OpenSponsors, OpenSignup],
  host: { class: 'o3', '(window:scroll)': 'onScroll()' },
  template: `
    <div class="progress" aria-hidden="true"><div #progress></div></div>

    <header class="bar">
      <a href="/" class="brand" aria-label="nexaGO, página inicial">
        <strong>nexaGO Open</strong>
        <span>BV-27</span>
      </a>
      <nav aria-label="Seções da página">
        @for (item of nav; track item.id) {
          <a [href]="'open-2027#' + item.id" (click)="goTo($event, item.id)">{{ item.label }}</a>
        }
      </nav>
      <a class="o3-btn enroll" [href]="url">Inscrever</a>
    </header>

    <main>
      <app-open-stage [soundOn]="soundOn()" (soundToggle)="toggleSound()" (ballServed)="audio.spark()" />
      <app-open-torneio />
      <app-open-bracket />
      <app-open-athletes />
      <app-open-arena />
      <app-open-info />
      <app-open-sponsors />
      <app-open-signup />
    </main>

    <footer class="foot o3-rule">
      <p class="o3-label">{{ name }} {{ year }} · {{ venue }} · Goiânia</p>
      <p class="links o3-label">
        <a href="https://instagram.com/nexagobr" target="_blank" rel="noopener">Instagram</a>
        <a href="mailto:contato@nexago.com.br">contato&#64;nexago.com.br</a>
        <a href="/">nexago.com.br</a>
      </p>
    </footer>
  `,
  styles: `
    .progress {
      position: fixed;
      inset: 0 0 auto;
      z-index: 60;
      height: 2px;
    }

    .progress div {
      height: 100%;
      background: var(--o3-sun);
      transform: scaleX(0);
      transform-origin: left;
    }

    .bar {
      position: fixed;
      inset: 0 0 auto;
      z-index: 50;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 1.5rem;
      height: 3.4rem;
      padding: 0 clamp(1.25rem, 4vw, 3.5rem);
      border-bottom: 1px solid var(--o3-line);
      /* Metal escovado bem claro: um brilho estreito atravessando o cinza. */
      background: linear-gradient(100deg, rgb(226 223 217 / 0.82), rgb(250 249 246 / 0.9) 42%, rgb(232 229 223 / 0.82) 60%, rgb(244 241 236 / 0.86));
      backdrop-filter: blur(14px);
      -webkit-backdrop-filter: blur(14px);
      font-family: var(--o3-mono);
      font-size: 10.5px;
      letter-spacing: 0.3em;
      text-transform: uppercase;
    }

    .brand {
      display: flex;
      align-items: baseline;
      gap: 0.9rem;
      white-space: nowrap;
    }

    .brand strong {
      font-weight: 700;
    }

    .brand span {
      color: var(--o3-mute);
    }

    .brand span::before {
      content: '·';
      margin-right: 0.9rem;
    }

    nav {
      display: none;
      gap: 2.2rem;
    }

    nav a {
      position: relative;
      padding: 0.4rem 0;
      color: var(--o3-mute);
      transition: color 200ms;
    }

    nav a::after {
      content: '';
      position: absolute;
      inset: auto 0.3em 0 0;
      height: 1px;
      background: var(--o3-sun);
      transform: scaleX(0);
      transform-origin: left;
      transition: transform 350ms var(--o3-ease);
    }

    nav a:hover {
      color: var(--o3-ink);
    }

    nav a:hover::after {
      transform: none;
    }

    .enroll {
      padding: 0.5rem 0.9rem;
      font-size: 10.5px;
    }

    .foot {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      gap: 1.2rem 2rem;
      padding: 2.2rem clamp(1.25rem, 4vw, 3.5rem) 2.6rem;
    }

    .links {
      display: flex;
      flex-wrap: wrap;
      gap: 0.8rem 2rem;
    }

    .links a:hover {
      color: var(--o3-ink);
    }

    @media (min-width: 900px) {
      nav {
        display: flex;
      }
    }
  `,
})
export class OpenPage {
  protected readonly nav = NAV;
  protected readonly url = APP_TOURNAMENTS_URL;
  protected readonly name = EVENT_NAME;
  protected readonly year = EVENT_YEAR;
  protected readonly venue = EVENT_VENUE;
  protected readonly soundOn = signal(false);
  protected readonly audio = new OpenAudio();

  private readonly progress = viewChild.required<ElementRef<HTMLElement>>('progress');
  private readonly calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  constructor() {
    const title = inject(Title);
    const meta = inject(Meta);
    const previousTitle = title.getTitle();
    const previousDescription = meta.getTag('name="description"')?.content ?? '';
    const previousThemeColor = meta.getTag('name="theme-color"')?.content ?? '';
    title.setTitle(PAGE_TITLE);
    meta.updateTag({ name: 'description', content: PAGE_DESCRIPTION });
    meta.updateTag({ name: 'theme-color', content: PAGE_THEME_COLOR });

    const fonts = document.createElement('link');
    fonts.rel = 'stylesheet';
    fonts.href = FONTS_URL;
    document.head.appendChild(fonts);

    afterNextRender(() => this.onScroll());

    inject(DestroyRef).onDestroy(() => {
      this.audio.dispose();
      fonts.remove();
      title.setTitle(previousTitle);
      meta.updateTag({ name: 'description', content: previousDescription });
      meta.updateTag({ name: 'theme-color', content: previousThemeColor });
    });
  }

  protected toggleSound(): void {
    const next = !this.soundOn();
    if (next && !this.audio.start()) return;
    this.audio.setMuted(!next);
    this.soundOn.set(next);
    this.onScroll();
  }

  protected goTo(event: Event, id: string): void {
    event.preventDefault();
    document.getElementById(id)?.scrollIntoView({ behavior: this.calm ? 'instant' : 'smooth' });
  }

  protected onScroll(): void {
    const root = document.documentElement;
    const range = root.scrollHeight - window.innerHeight;
    const progress = range > 0 ? Math.min(1, Math.max(0, window.scrollY / range)) : 0;
    this.progress().nativeElement.style.transform = `scaleX(${progress})`;
    this.audio.setIntensity(musicIntensity(progress));
  }
}
