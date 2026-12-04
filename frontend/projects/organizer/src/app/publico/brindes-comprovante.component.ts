import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { PrizeDrawStore } from '../painel/brindes/prize-draw.store';
import { logRowOf, prizeDrawStatusLabel, prizeDrawTotals, shortHash } from '../painel/data/prize-draw-selectors';
import { getTournament } from '../painel/data/tournaments-repository';

/**
 * `/brindes/:tournamentId/comprovante` — registro público do Sorteio de brindes: cada
 * sorteio, entrega, ausência e "não cumpriu", com horário do servidor e o hash encadeado.
 * Nada aqui vem das `entries`: o código de retirada nunca aparece.
 */
@Component({
  selector: 'og-brindes-comprovante',
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [PrizeDrawStore],
  imports: [DatePipe],
  template: `
    <div class="bc">
      @if (store.draw(); as draw) {
        <header>
          <span class="bc-kicker">Comprovante do sorteio de brindes</span>
          <h1>{{ tournamentName() || 'Sorteio de brindes' }}</h1>
          <p class="bc-sub">
            {{ statusLabel() }} · {{ totals().prizes }} brindes · {{ totals().drawn }} de {{ totals().units }} unidades sorteadas
          </p>
        </header>
        <section class="bc-meta">
          <div>
            <span class="bc-kicker">Âncora da cadeia</span>
            <span class="bc-mono">{{ hash(draw.genesisHash) }}</span>
          </div>
          <div>
            <span class="bc-kicker">Último registro</span>
            <span class="bc-mono">{{ hash(draw.headHash) }}</span>
          </div>
        </section>
        <p class="bc-explain">
          Cada linha foi gravada no servidor com o hash da anterior: alterar, reordenar ou remover
          qualquer uma quebra a cadeia daí em diante. O ganhador sai de aleatoriedade criptográfica
          no servidor. Ausência e requisito não cumprido ficam registrados e a unidade volta ao sorteio.
        </p>
        <ol class="bc-list">
          @for (row of rows(); track row.index) {
            <li>
              <span class="bc-mono bc-num">#{{ row.index }}</span>
              <span class="bc-mono">{{ row.at ? (row.at | date: 'dd/MM HH:mm:ss') : '—' }}</span>
              <span class="bc-text">
                @if (row.prizeName) {
                  <b>{{ row.prizeName }}</b> ·
                }
                {{ row.text }}
              </span>
              <span class="bc-mono">{{ hash(row.hash) }}</span>
            </li>
          } @empty {
            <li class="bc-muted">Nenhum registro ainda.</li>
          }
        </ol>
      } @else if (store.loading()) {
        <p class="bc-muted">Carregando o comprovante…</p>
      } @else if (store.missing()) {
        <p class="bc-muted">Comprovante não encontrado. Confira o link com a organização.</p>
      } @else {
        <p class="bc-muted">Não foi possível carregar. Verifique a conexão.</p>
      }
    </div>
  `,
  styles: `
    :host {
      display: block;
      min-height: 100dvh;
      background: var(--nx-bg);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
    }
    .bc {
      max-width: 880px;
      margin: 0 auto;
      padding: 40px 16px 64px;
    }
    .bc-kicker {
      display: block;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    h1 {
      margin: 8px 0 0;
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 30px;
      letter-spacing: -0.02em;
    }
    .bc-sub,
    .bc-explain,
    .bc-muted {
      color: var(--nx-text-mute);
      font-size: 14px;
      line-height: 1.6;
    }
    .bc-meta {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
      gap: 12px;
      margin-top: 22px;
      padding: 16px;
      border-radius: 14px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
    }
    .bc-mono {
      font-family: var(--nx-font-mono);
      font-size: 12.5px;
      color: var(--nx-text-dim);
      font-variant-numeric: tabular-nums;
    }
    .bc-meta .bc-mono {
      display: block;
      margin-top: 4px;
      font-size: 14px;
      color: var(--nx-text);
    }
    .bc-list {
      list-style: none;
      margin: 22px 0 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .bc-list li {
      display: grid;
      grid-template-columns: 44px 120px minmax(0, 1fr) 100px;
      gap: 12px;
      align-items: center;
      padding: 11px 13px;
      border-radius: 11px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      font-size: 14px;
    }
    .bc-num {
      color: var(--nx-orange-500);
    }
    .bc-text {
      min-width: 0;
    }
    @media (max-width: 640px) {
      .bc-list li {
        grid-template-columns: 44px minmax(0, 1fr);
      }
      .bc-text {
        grid-column: 1 / -1;
      }
    }
  `,
})
export class BrindesComprovanteComponent {
  readonly tournamentId = input.required<string>();

  protected readonly store = inject(PrizeDrawStore);
  protected readonly tournamentName = signal('');

  protected readonly rows = computed(() => {
    const draw = this.store.draw();
    return draw ? [...draw.log].sort((a, b) => a.index - b.index).map((e) => logRowOf(e, draw)) : [];
  });
  protected readonly totals = computed(() => prizeDrawTotals(this.store.draw()));
  protected readonly statusLabel = computed(() => {
    const draw = this.store.draw();
    return draw ? prizeDrawStatusLabel(draw.status) : '';
  });

  constructor() {
    effect(() => {
      const id = this.tournamentId();
      this.store.tournamentId.set(id);
      void getTournament(id)
        .then((t) => this.tournamentName.set(t?.name ?? ''))
        .catch(() => this.tournamentName.set(''));
    });
  }

  protected hash(value: string): string {
    return shortHash(value);
  }
}
