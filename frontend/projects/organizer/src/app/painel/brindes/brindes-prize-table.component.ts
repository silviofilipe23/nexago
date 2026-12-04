import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import type { PrizeRowSummary } from '../data/prize-draw-selectors';
import { OgPillComponent } from '../ui/pill.component';

/**
 * Tabela de brindes (A1). Grid único no cabeçalho e nas linhas — as colunas alinham por
 * construção; abaixo de 720px de card a linha vira bloco (container query).
 */
@Component({
  selector: 'og-brindes-prize-table',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPillComponent],
  template: `
    <div class="pt-head" aria-hidden="true">
      <span>Brinde</span>
      <span>Quem participa</span>
      <span>Requisitos</span>
      <span class="num">Unid.</span>
      <span class="num">Na lista</span>
      <span>Situação</span>
      <span></span>
    </div>
    @for (r of rows(); track r.id) {
      <div class="pt-row">
        <div class="pt-name">
          <b>{{ r.name }}</b>
          <span>{{ r.sponsorLabel }}</span>
        </div>
        <span class="pt-cell" data-label="Quem participa">{{ r.eligibilityLabel }}</span>
        <span class="pt-cell" data-label="Requisitos">{{ r.requirementsLabel }}</span>
        <span class="pt-cell num" data-label="Unidades">
          @if (r.used > 0) {
            {{ r.used }}/{{ r.quantity }}
          } @else {
            {{ r.quantity }}
          }
        </span>
        <span class="pt-cell num" data-label="Na lista">{{ r.entrants }}</span>
        <span class="pt-cell"><og-pill [tone]="r.statusTone">{{ r.statusLabel }}</og-pill></span>
        <button type="button" class="og-mini-btn" (click)="edit.emit(r.id)">Editar</button>
      </div>
    }
  `,
  styles: `
    :host {
      display: block;
      container-type: inline-size;
      --pt-cols: minmax(180px, 2fr) minmax(110px, 1fr) minmax(110px, 1fr) 64px 72px 120px 74px;
    }
    .pt-head,
    .pt-row {
      display: grid;
      grid-template-columns: var(--pt-cols);
      gap: 14px;
      align-items: center;
      padding: 12px 18px;
    }
    .pt-head {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      border-bottom: 1px solid var(--nx-line);
    }
    .pt-row {
      border-bottom: 1px solid var(--nx-line);
      font-size: 13px;
    }
    .pt-row:last-child {
      border-bottom: none;
    }
    .pt-name {
      display: flex;
      flex-direction: column;
      gap: 3px;
      min-width: 0;
    }
    .pt-name b {
      font-family: var(--nx-font-display);
      font-size: 14px;
    }
    .pt-name span,
    .pt-cell {
      color: var(--nx-text-mute);
      min-width: 0;
    }
    .num {
      text-align: right;
      font-family: var(--nx-font-mono);
      font-variant-numeric: tabular-nums;
    }
    @container (max-width: 720px) {
      .pt-head {
        display: none;
      }
      .pt-row {
        grid-template-columns: 1fr 1fr;
        gap: 8px 12px;
      }
      .pt-name {
        grid-column: 1 / -1;
      }
      .pt-cell::before {
        content: attr(data-label) ': ';
        color: var(--nx-text-dim);
      }
      .num {
        text-align: left;
      }
    }
  `,
})
export class BrindesPrizeTableComponent {
  readonly rows = input.required<readonly PrizeRowSummary[]>();
  readonly edit = output<string>();
}
