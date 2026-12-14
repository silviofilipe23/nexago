import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { CategoriesPanorama } from './categorias-panorama';

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });

/** Coluna fixa do passo de categorias: panorama do torneio (contagem, vagas, receita, agenda
 *  por dia) + o preço padrão. Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-categorias-panorama',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: { class: 'og-cat-panorama' },
  template: `
    <section class="og-card og-cat-panorama-card" aria-labelledby="og-cat-panorama-title">
      <header class="og-cat-panorama-head">
        <div class="og-cat-panorama-kicker">Resumo das categorias</div>
        <h2 id="og-cat-panorama-title" class="og-cat-panorama-title">Panorama do torneio</h2>
      </header>

      <div class="og-cat-panorama-kpis">
        <div class="og-cat-panorama-kpi">
          <span class="og-cat-panorama-label">Categorias</span>
          <span class="og-cat-panorama-kpi-value">{{ panorama().count }}</span>
          <span class="og-cat-panorama-kpi-sub">{{ panorama().genderSplit || 'Nenhuma ainda' }}</span>
        </div>
        <div class="og-cat-panorama-kpi">
          <span class="og-cat-panorama-label">Total de vagas</span>
          <span class="og-cat-panorama-kpi-value">{{ panorama().spots }}</span>
          <span class="og-cat-panorama-kpi-sub">{{ spotsSub() }}</span>
        </div>
      </div>

      <dl class="og-cat-panorama-rows">
        <div class="og-cat-panorama-row">
          <dt>Receita máx. estimada</dt>
          <dd class="revenue">{{ brl(panorama().revenueCents) }}</dd>
        </div>
        @for (day of panorama().days; track day.label) {
          <div class="og-cat-panorama-row">
            <dt>{{ day.label }}</dt>
            <dd>{{ day.categories }} cat. · {{ day.spots }} {{ panorama().unit }}</dd>
          </div>
        }
        @if (panorama().unscheduled; as u) {
          <div class="og-cat-panorama-row">
            <dt>{{ u.label }}</dt>
            <dd>{{ u.categories }} cat. · {{ u.spots }} {{ panorama().unit }}</dd>
          </div>
        }
      </dl>

      <button type="button" class="og-mini-btn og-mini-btn-primary og-cat-panorama-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        {{ ctaLabel() }}<og-icon name="chevron" [size]="15" />
      </button>
    </section>

    <section class="og-card og-cat-panorama-card" aria-labelledby="og-cat-panorama-price">
      <header class="og-cat-panorama-head">
        <div class="og-cat-panorama-label">Padrão</div>
        <h2 id="og-cat-panorama-price" class="og-cat-panorama-subtitle">Preço padrão do torneio (R$)</h2>
      </header>
      <label class="og-cat-panorama-price">
        <span aria-hidden="true">R$</span>
        <input
          type="number"
          min="0"
          step="10"
          inputmode="decimal"
          aria-label="Preço padrão do torneio em reais"
          [value]="defaultPriceCents() / 100"
          (input)="defaultPriceChange.emit($any($event.target).value)"
        />
      </label>
      <p class="og-cat-panorama-hint">Valor sugerido ao criar novas categorias. Categorias com preço próprio mantêm seu valor personalizado.</p>
    </section>
  `,
  styles: `
    :host {
      display: flex;
      flex-direction: column;
      gap: 16px;
    }
    .og-cat-panorama-card {
      gap: 16px;
    }
    .og-cat-panorama-head {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }
    .og-cat-panorama-kicker,
    .og-cat-panorama-label {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-mute);
    }
    .og-cat-panorama-kicker {
      color: var(--nx-orange-500);
    }
    .og-cat-panorama-title,
    .og-cat-panorama-subtitle {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      color: var(--nx-text);
      letter-spacing: -0.01em;
    }
    .og-cat-panorama-title {
      font-size: 21px;
      line-height: 1.25;
    }
    .og-cat-panorama-subtitle {
      font-size: 16px;
      line-height: 1.35;
    }
    .og-cat-panorama-kpis {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 12px;
    }
    .og-cat-panorama-kpi {
      display: flex;
      flex-direction: column;
      gap: 4px;
      padding: 12px;
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
      min-width: 0;
    }
    .og-cat-panorama-kpi-value {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 22px;
      line-height: 1.25;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-panorama-kpi-sub {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-panorama-rows {
      margin: 0;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .og-cat-panorama-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }
    .og-cat-panorama-row dt {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
    .og-cat-panorama-row dd {
      margin: 0;
      text-align: right;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-panorama-row dd.revenue {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 16px;
      color: var(--nx-win);
    }
    .og-cat-panorama-cta {
      width: 100%;
      height: 44px;
      justify-content: center;
      font-size: 13.5px;
    }
    .og-cat-panorama-cta:disabled {
      opacity: 0.5;
      cursor: not-allowed;
    }
    .og-cat-panorama-price {
      display: flex;
      align-items: center;
      gap: 6px;
      height: 46px;
      padding: 0 14px;
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-size: 14px;
      color: var(--nx-text-mute);
      cursor: text;
    }
    .og-cat-panorama-price:focus-within {
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 1px var(--nx-orange-500);
    }
    .og-cat-panorama-price input {
      flex: 1;
      min-width: 0;
      height: 100%;
      background: transparent;
      border: 0;
      outline: none;
      padding: 0;
      font: inherit;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-panorama-hint {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.45;
      color: var(--nx-text-mute);
      text-wrap: pretty;
    }
  `,
})
export class OgCategoriasPanoramaComponent {
  readonly panorama = input.required<CategoriesPanorama>();
  readonly defaultPriceCents = input.required<number>();
  readonly ctaLabel = input('Continuar');
  readonly ctaDisabled = input(false);

  readonly cta = output<void>();
  /** Valor digitado em reais, cru — o wizard converte e propaga pras categorias no padrão. */
  readonly defaultPriceChange = output<string>();

  protected readonly spotsSub = computed(() => {
    const p = this.panorama();
    // Individual: vaga já é atleta — repetir o número em parênteses só faria ruído.
    if (p.unit === 'atletas' || p.count === 0) return p.unit;
    return `${p.unit} (${p.athletes} atletas)`;
  });

  protected brl(cents: number): string {
    return BRL.format(cents / 100);
  }
}
