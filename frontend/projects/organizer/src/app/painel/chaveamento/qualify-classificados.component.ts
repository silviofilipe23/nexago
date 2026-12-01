import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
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
      @if (error(); as message) {
        <p class="og-qualify-classified-error" role="alert">{{ message }}</p>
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
    .og-qualify-classified-error {
      margin: 0;
      color: var(--nx-red-500, #e5484d);
    }
  `,
})
export class QualifyClassificadosComponent {
  readonly teams = input<readonly QualifyClassifiedTeam[]>([]);
  readonly canPromote = input(false);
  readonly promoting = input(false);
  readonly error = input<string | null>(null);
  readonly promote = output<void>();
}
