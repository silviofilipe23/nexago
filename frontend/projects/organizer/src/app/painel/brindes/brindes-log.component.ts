import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import type { PrizeLogRow } from '../data/prize-draw-selectors';

/** Registro do sorteio no console (A3): mais novo em cima. Só leitura — é o comprovante público. */
@Component({
  selector: 'og-brindes-log',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [DatePipe],
  template: `
    <ol class="lg">
      @for (row of rows(); track row.index) {
        <li>
          <span class="lg-time">{{ row.at ? (row.at | date: 'HH:mm:ss') : '—' }}</span>
          <span>
            @if (row.prizeName) {
              <b>{{ row.prizeName }}</b> ·
            }
            {{ row.text }}
          </span>
        </li>
      } @empty {
        <li class="lg-empty">Nada registrado ainda.</li>
      }
    </ol>
  `,
  styles: `
    .lg {
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 6px;
      max-height: 280px;
      overflow-y: auto;
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
    .lg li {
      display: flex;
      gap: 10px;
      line-height: 1.45;
    }
    .lg-time {
      flex: none;
      font-family: var(--nx-font-mono);
      color: var(--nx-text-dim);
      font-variant-numeric: tabular-nums;
    }
    .lg b {
      color: var(--nx-text);
    }
    .lg-empty {
      color: var(--nx-text-dim);
    }
  `,
})
export class BrindesLogComponent {
  readonly rows = input.required<readonly PrizeLogRow[]>();
}
