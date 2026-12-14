import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { OgIconComponent, type OgIconName } from './icon.component';

/** Card base do painel — cabeçalho opcional (ícone/kicker/título/ação) + conteúdo livre. */
@Component({
  selector: 'og-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: {
    class: 'og-card',
    '[class.og-card-pad-sm]': 'pad() === "sm"',
    '[class.og-card-pad-0]': 'pad() === "0"',
    '[style.flex]': 'flex()',
  },
  template: `
    @if (title() || kicker()) {
      <div class="og-card-head">
        @if (icon(); as name) {
          <og-icon class="og-card-head-icon" [name]="name" [size]="20" />
        }
        <div class="og-card-head-text">
          @if (kicker()) {
            <div class="og-card-kicker">{{ kicker() }}</div>
          }
          @if (title()) {
            <div class="og-card-title">{{ title() }}</div>
          }
        </div>
        <div class="og-card-head-spacer"></div>
        <ng-content select="[card-action]" />
      </div>
    }
    <ng-content />
  `,
})
export class OgCardComponent {
  readonly title = input<string>('');
  readonly kicker = input<string>('');
  readonly pad = input<'lg' | 'sm' | '0'>('lg');
  readonly flex = input<string>('');
  /** Ícone laranja à esquerda do kicker/título (passos do wizard). */
  readonly icon = input<OgIconName | null>(null);
}
