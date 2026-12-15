import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { chartAxis, chartPoints } from './home-chart-scale';

export type HomeChartTab = 'Faturamento' | 'Reservas';

const REVENUE_MIN_STEP = 50;
const COUNT_MIN_STEP = 1;

function formatTick(tab: HomeChartTab, value: number): string {
  const n = value.toLocaleString('pt-BR', { maximumFractionDigits: 0 });
  return tab === 'Faturamento' ? `R$ ${n}` : n;
}

/** Card "Desempenho da operação" (últimos 7 dias). O SVG estica na largura do card
 *  (`preserveAspectRatio="none"` + traço que não escala); os pontos são HTML posicionado em %,
 *  pra continuarem redondos em qualquer largura. Cada ponto fica no centro da coluna do seu dia,
 *  alinhado ao rótulo do eixo X. */
@Component({
  selector: 'ar-home-performance-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="card" aria-label="Desempenho da operação">
      <div class="head">
        <div class="titles">
          <span class="kicker">Últimos 7 dias</span>
          <h2>Desempenho da operação</h2>
        </div>
        @if (tabs().length > 1) {
          <div class="tabs" role="group" aria-label="Métrica do gráfico">
            @for (t of tabs(); track t) {
              <button type="button" [class.active]="t === active()" [attr.aria-pressed]="t === active()" (click)="tabChange.emit(t)">
                {{ t }}
              </button>
            }
          </div>
        }
      </div>

      <div class="chart">
        <div class="y-axis" aria-hidden="true">
          @for (t of tickLabels(); track $index) {
            <span [style.top.%]="($index / (tickLabels().length - 1)) * 100">{{ t }}</span>
          }
        </div>

        <div class="plot-col">
          <div class="plot">
            <svg viewBox="0 0 100 100" preserveAspectRatio="none" role="img" [attr.aria-label]="ariaLabel()">
              <defs>
                <linearGradient id="arHomeChartFill" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stop-color="#FF6A1A" stop-opacity="0.28" />
                  <stop offset="100%" stop-color="#FF6A1A" stop-opacity="0" />
                </linearGradient>
              </defs>
              @for (f of gridLines; track f) {
                <line x1="0" [attr.y1]="f" x2="100" [attr.y2]="f" class="grid" vector-effect="non-scaling-stroke" />
              }
              <line x1="0" y1="100" x2="100" y2="100" class="baseline" vector-effect="non-scaling-stroke" />
              <path [attr.d]="areaPath()" fill="url(#arHomeChartFill)" />
              <path [attr.d]="linePath()" class="line" vector-effect="non-scaling-stroke" />
            </svg>
            @for (p of points(); track $index; let last = $last) {
              <span class="dot" [class.last]="last" [style.left.%]="p.x" [style.top.%]="p.y"></span>
            }
          </div>

          <div class="x-axis" [style.grid-template-columns]="'repeat(' + labels().length + ', minmax(0, 1fr))'">
            @for (l of labels(); track $index; let last = $last) {
              <span [class.today]="last">{{ l }}</span>
            }
          </div>
        </div>
      </div>
    </section>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: block;
      min-width: 0;
    }

    .card {
      display: flex;
      flex-direction: column;
      gap: 16px;
      padding: 24px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }

    .head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
    }

    .titles {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }

    .kicker {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      color: var(--nx-text);
    }

    .tabs {
      display: inline-flex;
      gap: 4px;
      padding: 4px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
    }

    .tabs button {
      padding: 4px 12px;
      border: none;
      border-radius: 8px;
      background: transparent;
      color: var(--nx-text-dim);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      line-height: 16px;
      cursor: pointer;
      transition: color var(--nx-d-fast) ease-out, background var(--nx-d-fast) ease-out;
    }

    .tabs button:hover {
      color: var(--nx-text);
    }

    .tabs button.active {
      background: var(--nx-surface-2);
      color: var(--nx-text);
    }

    .chart {
      display: flex;
      gap: 12px;
    }

    /* Mesma altura da área do gráfico: cada rótulo fica centrado na sua linha de grade. */
    .y-axis {
      position: relative;
      flex: none;
      width: 52px;
      height: 176px;
    }

    .y-axis span {
      position: absolute;
      right: 0;
      transform: translateY(-50%);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 500;
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
      color: var(--nx-text-dim);
    }

    .plot-col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 8px;
    }

    .plot {
      position: relative;
      height: 176px;
    }

    svg {
      display: block;
      width: 100%;
      height: 100%;
      overflow: visible;
    }

    .grid {
      stroke: var(--nx-line-strong);
      stroke-width: 1;
      stroke-dasharray: 4 4;
      opacity: 0.6;
    }

    .baseline {
      stroke: var(--nx-line-strong);
      stroke-width: 1;
    }

    .line {
      fill: none;
      stroke: var(--nx-orange-500);
      stroke-width: 2.5;
      stroke-linecap: round;
      stroke-linejoin: round;
    }

    .dot {
      position: absolute;
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--nx-orange-500);
      transform: translate(-50%, -50%);
      pointer-events: none;
    }

    .dot.last {
      width: 10px;
      height: 10px;
      box-shadow: 0 0 0 2px var(--nx-surface-0);
    }

    .x-axis {
      display: grid;
      text-align: center;
    }

    .x-axis span {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    .x-axis span.today {
      color: var(--nx-text);
    }

    @include ar.below(sm) {
      .card {
        padding: 16px;
      }

      .y-axis {
        width: 44px;
      }

      .y-axis,
      .plot {
        height: 140px;
      }

      .x-axis span {
        letter-spacing: 0.02em;
      }
    }
  `,
})
export class HomePerformanceCardComponent {
  readonly tabs = input.required<HomeChartTab[]>();
  readonly active = input.required<HomeChartTab>();
  readonly values = input.required<number[]>();
  readonly labels = input.required<string[]>();
  readonly tabChange = output<HomeChartTab>();

  protected readonly gridLines = [0, 100 / 3, 200 / 3];

  private readonly axis = computed(() =>
    chartAxis(this.values(), this.active() === 'Faturamento' ? REVENUE_MIN_STEP : COUNT_MIN_STEP),
  );

  protected readonly tickLabels = computed(() => this.axis().ticks.map((t) => formatTick(this.active(), t)));
  protected readonly points = computed(() => chartPoints(this.values(), this.axis().max));

  protected readonly linePath = computed(() => {
    const pts = this.points();
    return pts.length ? 'M' + pts.map((p) => `${p.x.toFixed(2)},${p.y.toFixed(2)}`).join(' L') : '';
  });

  protected readonly areaPath = computed(() => {
    const pts = this.points();
    if (!pts.length) return '';
    return `${this.linePath()} L${pts[pts.length - 1]!.x.toFixed(2)},100 L${pts[0]!.x.toFixed(2)},100 Z`;
  });

  protected readonly ariaLabel = computed(
    () => `${this.active()} dos últimos ${this.values().length} dias: ${this.values().map((v) => formatTick(this.active(), v)).join(', ')}`,
  );
}
