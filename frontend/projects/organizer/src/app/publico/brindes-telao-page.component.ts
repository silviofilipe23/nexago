import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal } from '@angular/core';
import { BrindesTelaoScreenComponent } from '../painel/brindes/brindes-telao-screen.component';
import { PrizeDrawStore } from '../painel/brindes/prize-draw.store';
import { getTournament } from '../painel/data/tournaments-repository';
import { drawCanvasFor, isPortraitViewport } from '../painel/sorteio/draw-canvas-orientation';
import { DrawClockService } from '../painel/sorteio/draw-clock.service';
import { TelaoStageComponent } from '../painel/telao/telao-stage.component';

/**
 * `/brindes/:tournamentId` — telão do Sorteio de brindes, PÚBLICO, sem guard: é o link da TV
 * da arena e do OBS. Lê só `prizeDraws/{id}` (leitura pública, escrita só por callable) e o
 * nome do torneio (`tournaments`, também público). Vira em pé no celular, como o telão do
 * sorteio de chaves.
 */
@Component({
  selector: 'og-brindes-telao-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [PrizeDrawStore, DrawClockService],
  imports: [TelaoStageComponent, BrindesTelaoScreenComponent],
  template: `
    @if (store.draw(); as draw) {
      <og-telao-stage class="bp-stage" [canvasWidth]="canvas().width" [canvasHeight]="canvas().height">
        <og-brindes-telao-screen
          [draw]="draw"
          [now]="clock.now()"
          [tournamentName]="tournamentName()"
          [portrait]="portrait()"
        />
      </og-telao-stage>
    } @else {
      <div class="bp-empty">
        @if (store.loading()) {
          <p>Carregando o sorteio…</p>
        } @else if (store.missing()) {
          <p class="bp-title">Sorteio não encontrado</p>
          <p>Confira o link com a organização do torneio.</p>
        } @else {
          <p class="bp-title">Não foi possível carregar</p>
          <p>Verifique a conexão. A tela volta sozinha assim que a rede voltar.</p>
        }
      </div>
    }
  `,
  styles: `
    :host {
      display: block;
      width: 100vw;
      height: 100dvh;
      background: var(--nx-bg);
    }
    .bp-stage {
      width: 100%;
      height: 100%;
    }
    .bp-empty {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      gap: 10px;
      height: 100%;
      padding: 24px;
      text-align: center;
      color: var(--nx-text-mute);
      font-size: 16px;
    }
    .bp-empty p {
      margin: 0;
    }
    .bp-title {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 24px;
      color: var(--nx-text);
    }
  `,
})
export class BrindesTelaoPageComponent {
  /** Preenchido pelo router (`withComponentInputBinding`). */
  readonly tournamentId = input.required<string>();

  protected readonly store = inject(PrizeDrawStore);
  protected readonly clock = inject(DrawClockService);
  protected readonly tournamentName = signal('');

  private readonly viewport = signal({ width: 0, height: 0 });
  protected readonly portrait = computed(() => isPortraitViewport(this.viewport().width, this.viewport().height));
  protected readonly canvas = computed(() => drawCanvasFor(this.portrait()));

  constructor() {
    effect(() => {
      const id = this.tournamentId();
      this.store.tournamentId.set(id);
      void getTournament(id)
        .then((t) => this.tournamentName.set(t?.name ?? ''))
        // Sem nome o telão segue funcionando: o cabeçalho só fica sem o título.
        .catch(() => this.tournamentName.set(''));
    });

    const measure = () => this.viewport.set({ width: window.innerWidth, height: window.innerHeight });
    measure();
    window.addEventListener('resize', measure, { passive: true });
    window.addEventListener('orientationchange', measure);
    inject(DestroyRef).onDestroy(() => {
      window.removeEventListener('resize', measure);
      window.removeEventListener('orientationchange', measure);
    });
  }
}
