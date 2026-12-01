import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import type { PromoteNotice } from '../eventos/qualify-category-view';
import { OgIconComponent } from '../ui/icon.component';

export interface QualifyClassifiedTeam {
  teamId: string;
  label: string;
}

/** Coluna final da chave do qualify: quem já se classificou para a principal. O qualify não tem
 *  pódio — este é o lugar dele. "Classificar" leva os classificados à principal. */
@Component({
  selector: 'og-qualify-classificados',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, NxSpinnerComponent],
  template: `
    <section class="og-card og-qualify-classified" aria-label="Classificados">
      <div class="og-bracket-round-label">Classificados</div>
      @if (teams().length === 0) {
        <p class="og-qualify-classified-empty">Os vencedores da última rodada aparecem aqui.</p>
      } @else {
        <ol class="og-qualify-classified-list">
          @for (t of teams(); track t.teamId) {
            <li>{{ t.label }}</li>
          }
        </ol>
      }
      @if (canPromote()) {
        <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="promoting()" (click)="promote.emit()">
          @if (promoting()) {
            <app-nx-spinner [size]="14" tone="dark" />
          } @else {
            <og-icon name="trophy" [size]="14" />
          }
          Classificar
        </button>
      }
      @if (notice(); as n) {
        <p
          class="og-qualify-classified-notice"
          data-testid="qualify-notice"
          [class.is-success]="n.kind === 'success'"
          [class.is-info]="n.kind === 'info'"
          [class.is-warning]="n.kind === 'warning'"
          [class.is-error]="n.kind === 'error'"
          [attr.role]="n.kind === 'error' ? 'alert' : 'status'"
        >
          {{ n.message }}
        </p>
      }
    </section>
  `,
  styles: `
    .og-qualify-classified {
      display: flex;
      flex-direction: column;
      gap: 10px;
      width: 220px;
      flex: none;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-qualify-classified-list {
      margin: 0;
      padding-left: 20px;
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .og-qualify-classified-empty {
      margin: 0;
      color: var(--nx-text-dim);
    }
    /* Mesmos tons dos selos (og-pill-*): verde, neutro, amarelo e vermelho. */
    .og-qualify-classified-notice {
      margin: 0;
      padding: 8px 10px;
      border: 1px solid var(--nx-line-strong);
      border-radius: var(--nx-r-2, 8px);
      background: var(--nx-surface-1);
      color: var(--nx-text-mute);
      line-height: 1.4;
    }
    .og-qualify-classified-notice.is-success {
      background: rgba(43, 209, 126, 0.1);
      border-color: rgba(43, 209, 126, 0.28);
      color: var(--nx-win);
    }
    .og-qualify-classified-notice.is-warning {
      background: rgba(244, 197, 67, 0.1);
      border-color: rgba(244, 197, 67, 0.28);
      color: var(--nx-pending);
    }
    .og-qualify-classified-notice.is-error {
      background: rgba(255, 59, 48, 0.1);
      border-color: rgba(255, 59, 48, 0.28);
      color: var(--nx-live);
    }
  `,
})
export class QualifyClassificadosComponent {
  readonly teams = input<readonly QualifyClassifiedTeam[]>([]);
  readonly canPromote = input(false);
  readonly promoting = input(false);
  /** Resultado do último "Classificar"; o tom decide o estilo (erro só para falha real). */
  readonly notice = input<PromoteNotice | null>(null);
  readonly promote = output<void>();
}
