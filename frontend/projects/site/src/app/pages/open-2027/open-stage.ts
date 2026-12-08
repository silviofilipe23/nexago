import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, computed, inject, input, output, signal, viewChild } from '@angular/core';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { EVENT_VENUE, EVENT_YEAR, GAME_COURTS, MAIN_DRAW_TEAMS, SCHEDULE, countdownTarget, countdownTo, signupPhase } from './open-data';
import { JOURNEY, filmFrame, journeyState, progressOfStop } from './open-journey';
import type { OpenScene, SceneFrame } from './scene/open-scene';

gsap.registerPlugin(ScrollTrigger);

const HOLD_MS = 900;
/** A partir de quanto da carga o saque sai ao soltar. */
const SERVE_THRESHOLD = 0.3;
const BLUR_MS = 650;
const FILM_LARGE = 'video/open-2027/arena.mp4';
const FILM_SMALL = 'video/open-2027/arena-m.mp4';
/** Menor passo de tempo que vale um novo pedido de quadro (um quadro a 24 fps). */
const FILM_STEP = 1 / 24;

const CLOCK = new Intl.DateTimeFormat('pt-BR', { timeZone: 'America/Sao_Paulo', hour: '2-digit', minute: '2-digit', second: '2-digit' });

function pad(value: number): string {
  return String(value).padStart(2, '0');
}

/**
 * Palco da página: o hero com a bola oficial em 3D e, na rolagem, o roteiro dela pela arena. O
 * palco fica preso na tela (`position: sticky`) e a rolagem só escolhe o ponto do roteiro; a cena
 * (Three.js) é carregada depois da primeira pintura, com uma bola desenhada em CSS no lugar
 * enquanto isso. Sem WebGL, a página segue com a bola estática e os textos das paradas.
 */
@Component({
  selector: 'app-open-stage',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'block' },
  template: `
    <section #track class="track" [style.--stops]="stops.length - 1" aria-label="A bola pela arena do torneio">
      <div #pin class="pin" [class.is-ready]="ready()" [class.is-served]="served()" [class.is-journey]="stop() > 0" [class.is-aerial]="aerial()" (pointermove)="onPointer($event)">
        <div class="fallback" aria-hidden="true"></div>
        <canvas #canvas class="canvas" aria-hidden="true"></canvas>
        <!-- Filme da arena: a rolagem escolhe o quadro. A fonte só entra quando o visitante começa a rolar. -->
        <video #film class="film" muted playsinline preload="auto" disablepictureinpicture aria-hidden="true"></video>

        <!-- HUD: ficha técnica ao vivo. No celular vira uma faixa horizontal no topo. -->
        <dl class="hud" [class.is-dim]="stop() > 0">
          @for (row of hud(); track row.label) {
            <div>
              <dt class="o3-label">{{ row.label }}</dt>
              <dd class="o3-mono tabular-nums">{{ row.value }}</dd>
            </div>
          }
        </dl>

        <div class="hero" [class.is-away]="stop() > 0 || aerial()">
          <p class="o3-label">13.03.2027 · Goiânia · {{ venue }}</p>
          <h1 class="o3-title hero-title">Beach Volley <span>Open {{ year }}</span></h1>
          <p class="o3-body hero-lead">Um dia. Quatro quadras. Sessenta e quatro duplas na areia. E um anel esperando pelos campeões do Open.</p>
        </div>

        <p class="o3-label plan-title" [class.is-shown]="aerial()">Planta técnica · quadra central</p>

        @for (item of stops; track item.id; let index = $index) {
          @if (index > 0) {
            <article class="caption" [class.is-active]="stop() === index" [attr.aria-hidden]="stop() !== index">
              <p class="o3-label"><span class="o3-dot"></span> {{ item.tag }}</p>
              <h2 class="o3-title caption-title">{{ item.title }}</h2>
              <p class="o3-body">{{ item.text }}</p>
            </article>
          }
        }

        <div #notes class="notes" aria-hidden="true">
          @for (item of noteGroups; track $index; let group = $index) {
            @for (note of item; track note.label) {
              <div class="note" [attr.data-group]="group">
                <i class="note-dot"></i>
                <i class="note-lead"></i>
                <p class="note-text">
                  <span class="o3-label">{{ note.label }}</span>
                  <span class="o3-mono">{{ note.detail }}</span>
                </p>
              </div>
            }
          }
        </div>

        <p class="o3-label counter" [class.is-shown]="stop() > 0">{{ counter() }}</p>

        <div class="controls" [class.is-away]="stop() > 0">
          <button type="button" class="control" [attr.aria-pressed]="aerial()" (click)="toggleAerial()">
            <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="6" width="18" height="12" /><path d="M12 6v12" /></svg>
            <span>Vista aérea</span>
          </button>
          <button type="button" class="control" [attr.aria-pressed]="soundOn()" [attr.aria-label]="soundOn() ? 'Desligar o som' : 'Ligar o som'" (click)="soundToggle.emit()">
            <span class="bars" [class.is-on]="soundOn()" aria-hidden="true"><i></i><i></i><i></i><i></i></span>
            <span>{{ soundOn() ? 'Som on' : 'Som off' }}</span>
          </button>
          <button
            #serve
            type="button"
            class="control serve"
            (pointerdown)="startHold($event)"
            (pointerup)="endHold()"
            (pointercancel)="cancelHold()"
            (pointerleave)="cancelHold()"
            (contextmenu)="$event.preventDefault()"
            (click)="onServeClick($event)"
          >
            <svg class="gauge" viewBox="0 0 36 36" aria-hidden="true">
              <circle cx="18" cy="18" r="15" />
              <circle class="gauge-fill" cx="18" cy="18" r="15" pathLength="1" />
              <circle class="gauge-core" cx="18" cy="18" r="5" />
            </svg>
            <span>Segure para sacar</span>
          </button>
        </div>
      </div>
    </section>
  `,
  styleUrl: './open-stage.scss',
})
export class OpenStage {
  readonly soundOn = input(false);
  readonly soundToggle = output<void>();
  /** Sai no instante do saque (a página usa para o estalo da trilha). */
  readonly ballServed = output<void>();

  protected readonly stops = JOURNEY;
  protected readonly noteGroups = JOURNEY.map((stop) => stop.notes);
  protected readonly venue = EVENT_VENUE;
  protected readonly year = EVENT_YEAR;

  protected readonly ready = signal(false);
  protected readonly stop = signal(0);
  protected readonly aerial = signal(false);
  protected readonly served = signal(false);
  private readonly now = signal(new Date());

  protected readonly counter = computed(() => `${pad(this.stop())} / ${pad(this.stops.length - 1)}`);

  protected readonly hud = computed(() => {
    const now = this.now();
    const { label, target } = countdownTarget(signupPhase(now));
    const left = countdownTo(target, now);
    return [
      { label: 'Hora em Goiânia', value: CLOCK.format(now) },
      { label, value: `${left.days}d ${pad(left.hours)}h ${pad(left.minutes)}m ${pad(left.seconds)}s` },
      { label: 'Duplas', value: `${MAIN_DRAW_TEAMS * 4} vagas` },
      { label: 'Quadras', value: `${GAME_COURTS} + 1 aquec.` },
      { label: SCHEDULE[1].title, value: SCHEDULE[1].time },
      { label: SCHEDULE[3].title, value: SCHEDULE[3].time },
    ];
  });

  private readonly track = viewChild.required<ElementRef<HTMLElement>>('track');
  private readonly pin = viewChild.required<ElementRef<HTMLElement>>('pin');
  private readonly canvas = viewChild.required<ElementRef<HTMLCanvasElement>>('canvas');
  private readonly notes = viewChild.required<ElementRef<HTMLElement>>('notes');
  private readonly film = viewChild.required<ElementRef<HTMLVideoElement>>('film');
  private readonly serveButton = viewChild.required<ElementRef<HTMLElement>>('serve');

  private readonly calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  private scene: OpenScene | null = null;
  private noteElements: HTMLElement[][] = [];
  private shownGroup = -1;
  private width = window.innerWidth;
  private filmCover = 0;
  private filmTarget = 0;
  private holdStartedAt = 0;
  private holdFrame = 0;
  private destroyed = false;
  private onScreen = true;

  constructor() {
    const destroyRef = inject(DestroyRef);
    const clock = setInterval(() => this.now.set(new Date()), 1000);

    afterNextRender(() => {
      const pin = this.pin().nativeElement;
      this.noteElements = this.noteGroups.map((_, group) => Array.from(this.notes().nativeElement.querySelectorAll<HTMLElement>(`[data-group="${group}"]`)));

      const scroll = { progress: 0 };
      const apply = (): void => {
        this.scene?.setProgress(scroll.progress);
        // Sem a cena, a rolagem ainda escolhe a legenda da parada.
        if (!this.scene) this.showStop(Math.round(scroll.progress * (this.stops.length - 1)), 1);
        if (scroll.progress > 0.02 && this.aerial()) this.toggleAerial();
        this.showFilm(scroll.progress);
      };
      const ctx = gsap.context(() => {
        gsap.to(scroll, {
          progress: 1,
          ease: 'none',
          onUpdate: apply,
          scrollTrigger: { trigger: this.track().nativeElement, start: 'top top', end: 'bottom bottom', scrub: this.calm ? true : 0.7 },
        });
      });

      const resize = new ResizeObserver(() => {
        this.width = pin.clientWidth;
        this.scene?.resize();
      });
      resize.observe(pin);
      // O observador pode entregar vários avisos de uma vez: vale o mais recente.
      const visibility = new IntersectionObserver((entries) => {
        this.onScreen = entries[entries.length - 1].isIntersecting;
        this.syncScene();
      });
      const film = this.film().nativeElement;
      const seek = (): void => this.seekFilm();
      film.addEventListener('seeked', seek);
      film.addEventListener('loadeddata', seek);
      visibility.observe(pin);

      void this.loadScene(scroll);

      destroyRef.onDestroy(() => {
        ctx.revert();
        resize.disconnect();
        visibility.disconnect();
        film.removeEventListener('seeked', seek);
        film.removeEventListener('loadeddata', seek);
      });
    });

    destroyRef.onDestroy(() => {
      this.destroyed = true;
      clearInterval(clock);
      cancelAnimationFrame(this.holdFrame);
      this.scene?.dispose();
    });
  }

  /** A cena pesa (Three.js): entra num pacote à parte, depois da primeira pintura. */
  private async loadScene(scroll: { progress: number }): Promise<void> {
    try {
      const { OpenScene } = await import('./scene/open-scene');
      if (this.destroyed) return;
      const scene = new OpenScene({
        canvas: this.canvas().nativeElement,
        lite: window.matchMedia('(max-width: 767px), (pointer: coarse)').matches,
        calm: this.calm,
        art: { ice: 'img/patrocinadores/gelo-mineral.webp', acai: 'img/patrocinadores/fast-acai.webp', acaiTube: 'img/patrocinadores/fast-acai-tubo.webp' },
        onFrame: (frame) => this.onFrame(frame),
      });
      scene.setProgress(scroll.progress);
      this.scene = scene;
      this.syncScene();
      this.ready.set(true);
    } catch {
      // Sem WebGL (ou sem rede para o pacote): fica a bola desenhada em CSS.
      this.ready.set(false);
    }
  }

  private onFrame(frame: SceneFrame): void {
    this.showStop(frame.stop, frame.focus);
    const elements = this.noteElements[frame.stop] ?? [];
    frame.notes.forEach((point, index) => {
      const element = elements[index];
      if (!element) return;
      element.style.transform = `translate3d(${point.x.toFixed(1)}px, ${point.y.toFixed(1)}px, 0)`;
      element.style.visibility = point.visible ? 'visible' : 'hidden';
      // Perto da borda a legenda abre para dentro da tela, senão o texto sai cortado.
      const side = point.x > this.width * 0.64 ? 'left' : point.x < this.width * 0.36 ? 'right' : this.noteGroups[frame.stop][index].side;
      element.classList.toggle('is-left', side === 'left');
    });
  }

  private showStop(index: number, focus: number): void {
    const pin = this.pin().nativeElement;
    pin.style.setProperty('--focus', focus.toFixed(3));
    if (index === this.shownGroup) return;
    this.noteElements[this.shownGroup]?.forEach((element) => element.classList.remove('is-shown'));
    this.noteElements[index]?.forEach((element) => element.classList.add('is-shown'));
    this.shownGroup = index;
    this.stop.set(index);
  }

  /**
   * Nas paradas filmadas o filme cobre a cena 3D e a rolagem escolhe o quadro. O arquivo só
   * começa a baixar quando o visitante sai do hero; enquanto não há quadro, a cena 3D continua.
   */
  private showFilm(progress: number): void {
    const film = this.film().nativeElement;
    if (progress > 0.01 && !film.src) {
      film.src = window.matchMedia('(max-width: 767px)').matches ? FILM_SMALL : FILM_LARGE;
      film.load();
    }
    const raw = journeyState(progress, this.stops.length);
    const state = this.calm ? { ...raw, blend: raw.active === raw.to ? 1 : 0 } : raw;
    const frame = filmFrame(state, this.stops);
    const cover = frame && film.readyState >= 2 ? frame.cover : 0;
    if (frame) {
      this.filmTarget = frame.time;
      this.seekFilm();
      film.style.objectPosition = `${(frame.focus * 100).toFixed(1)}% 50%`;
    }
    // Com o filme cobrindo tudo a cena 3D para de desenhar, e é a rolagem que escolhe a legenda.
    if (cover >= 1) this.showStop(state.active, this.calm ? 1 : state.focus);
    if (cover === this.filmCover) return;
    this.filmCover = cover;
    this.pin().nativeElement.style.setProperty('--film', cover.toFixed(3));
    this.syncScene();
  }

  /** Um pedido de quadro por vez: o navegador avisa (seeked) e o próximo sai com o tempo mais novo. */
  private seekFilm(): void {
    const film = this.film().nativeElement;
    if (film.readyState < 1 || film.seeking || Math.abs(film.currentTime - this.filmTarget) < FILM_STEP) return;
    film.currentTime = this.filmTarget;
  }

  /** A cena 3D só desenha quando está na tela e o filme não a cobre inteira. */
  private syncScene(): void {
    if (this.onScreen && this.filmCover < 1) this.scene?.start();
    else this.scene?.stop();
  }

  protected onPointer(event: PointerEvent): void {
    if (event.pointerType !== 'mouse' || !this.scene) return;
    const box = this.pin().nativeElement.getBoundingClientRect();
    this.scene.setPointer(((event.clientX - box.left) / box.width) * 2 - 1, ((event.clientY - box.top) / box.height) * 2 - 1);
  }

  protected toggleAerial(): void {
    const next = !this.aerial();
    this.aerial.set(next);
    this.scene?.setAerial(next);
  }

  protected startHold(event: PointerEvent): void {
    if (event.button !== 0) return;
    cancelAnimationFrame(this.holdFrame);
    this.holdStartedAt = performance.now();
    const fill = (now: number): void => {
      const charge = Math.min(1, (now - this.holdStartedAt) / HOLD_MS);
      this.setCharge(charge);
      if (charge < 1) this.holdFrame = requestAnimationFrame(fill);
    };
    this.holdFrame = requestAnimationFrame(fill);
  }

  protected endHold(): void {
    if (!this.holdStartedAt) return;
    const charge = Math.min(1, (performance.now() - this.holdStartedAt) / HOLD_MS);
    this.cancelHold();
    if (charge >= SERVE_THRESHOLD) this.serve();
  }

  protected cancelHold(): void {
    cancelAnimationFrame(this.holdFrame);
    this.holdStartedAt = 0;
    this.setCharge(0);
  }

  /** Teclado (Enter ou espaço) não tem como segurar: o clique sem ponteiro saca direto. */
  protected onServeClick(event: MouseEvent): void {
    if (event.detail === 0) this.serve();
  }

  private setCharge(charge: number): void {
    this.serveButton().nativeElement.style.setProperty('--charge', charge.toFixed(3));
  }

  /** A bola dispara, a imagem borra por um instante e a página rola até a quadra. */
  private serve(): void {
    if (this.aerial()) this.toggleAerial();
    this.scene?.serve();
    this.ballServed.emit();
    const track = this.track().nativeElement;
    const range = track.offsetHeight - window.innerHeight;
    const top = track.getBoundingClientRect().top + window.scrollY + range * progressOfStop(1, this.stops.length);
    if (this.calm) {
      window.scrollTo({ top, behavior: 'instant' });
      return;
    }
    this.served.set(true);
    setTimeout(() => this.served.set(false), BLUR_MS);
    setTimeout(() => window.scrollTo({ top, behavior: 'smooth' }), 220);
  }
}
