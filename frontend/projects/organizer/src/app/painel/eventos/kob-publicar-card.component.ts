import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import type { KobPlanRow } from '../data/kob-generation';
import { OgIconComponent } from '../ui/icon.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';

/** "O que será criado": os jogos por fase, o motivo de não poder publicar e o botão. */
@Component({
  selector: 'og-kob-publicar-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, NxSpinnerComponent],
  template: `
    <aside aria-label="Publicar">
      <h2>O que será criado</h2>
      <dl>
        @for (row of rows(); track row.label) {
          <div>
            <dt>{{ row.label }}<span>{{ row.detail }}</span></dt>
            <dd>{{ row.games }}</dd>
          </div>
        }
      </dl>
      <div class="og-kpc-total"><span>Total de jogos</span><strong>{{ total() }}</strong></div>
      @if (error(); as message) {
        <div class="og-kpc-error" role="alert"><og-icon name="alert" [size]="16" /><span>{{ message }}</span></div>
      }
      <button type="button" [disabled]="blocked() || publishing()" [attr.aria-busy]="publishing()" (click)="publish.emit()">
        @if (publishing()) {
          <app-nx-spinner [size]="16" />Publicando…
        } @else {
          <og-icon name="bracket" [size]="16" [strokeWidth]="2" />Publicar grupos e jogos
        }
      </button>
      <p>Dá para refazer os grupos enquanto nenhum jogo começou.</p>
    </aside>
  `,
  styles: `
    :host {
      display: block;
      min-width: 0;
    }
    aside {
      padding: 22px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
    }
    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 17px;
      font-weight: 700;
      line-height: 1.3;
      letter-spacing: -0.01em;
    }
    dl {
      margin: 16px 0 0;
    }
    dl > div {
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 14px;
      padding: 12px 0;
      border-top: 1px solid var(--nx-line);
    }
    dt {
      min-width: 0;
      font-size: 13.5px;
      font-weight: 500;
    }
    dt span {
      display: block;
      margin-top: 2px;
      font-size: 12.5px;
      font-weight: 400;
      line-height: 1.45;
      color: var(--nx-text-mute);
    }
    dd {
      margin: 0;
      font-family: var(--nx-font-mono);
      font-size: 20px;
      font-weight: 700;
    }
    .og-kpc-total {
      display: flex;
      align-items: baseline;
      justify-content: space-between;
      padding: 14px 0 18px;
      border-top: 1px solid var(--nx-line-strong);
      font-family: var(--nx-font-display);
      font-size: 14px;
      font-weight: 600;
    }
    .og-kpc-total strong {
      font-family: var(--nx-font-mono);
      font-size: 28px;
      line-height: 1;
    }
    .og-kpc-error {
      display: flex;
      align-items: flex-start;
      gap: 9px;
      margin-bottom: 14px;
      padding: 12px 14px;
      border: 1px solid color-mix(in srgb, var(--nx-live) 40%, transparent);
      border-radius: var(--nx-r-3);
      background: color-mix(in srgb, var(--nx-live) 10%, transparent);
      font-size: 13px;
      line-height: 1.5;
    }
    .og-kpc-error og-icon {
      flex: none;
      margin-top: 2px;
      color: var(--nx-live);
    }
    button {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      width: 100%;
      min-height: 48px;
      border: 1px solid var(--nx-orange-500);
      border-radius: var(--nx-r-2);
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
      font-family: var(--nx-font-display);
      font-size: 14px;
      font-weight: 600;
      cursor: pointer;
    }
    button:hover:not(:disabled) {
      background: var(--nx-orange-400);
    }
    button:disabled {
      border-color: var(--nx-line-strong);
      background: var(--nx-surface-2);
      color: var(--nx-text-mute);
      cursor: default;
    }
    p {
      margin: 12px 0 0;
      font-size: 12.5px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
  `,
})
export class KobPublicarCardComponent {
  readonly rows = input.required<readonly KobPlanRow[]>();
  readonly total = input.required<number>();
  readonly error = input<string | null>(null);
  /** A montagem ainda não pode ser publicada (a mensagem está em `error`). */
  readonly blocked = input(false);
  readonly publishing = input(false);
  readonly publish = output<void>();
}
