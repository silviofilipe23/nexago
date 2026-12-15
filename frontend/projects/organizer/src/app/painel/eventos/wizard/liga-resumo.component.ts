import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent, type OgIconName } from '../../ui/icon.component';
import type { LeagueAsideSummary } from './liga-resumo';

let nextId = 0;

/** Coluna fixa dos passos do wizard de liga: kicker, título, linhas rótulo → valor e o atalho
 *  pro próximo passo. Conteúdo projetado (a prévia do circuito) entra entre o título e as
 *  linhas. Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-liga-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-step-aside-card" [attr.aria-labelledby]="titleId">
      <header class="og-step-aside-head">
        <div class="og-step-aside-kicker">{{ kicker() }}</div>
        <h2 [id]="titleId" class="og-step-aside-title">{{ summary().title }}</h2>
      </header>

      <ng-content />

      @if (summary().rows.length > 0) {
        <dl class="og-step-summary-rows">
          @for (row of summary().rows; track row.label) {
            <div class="og-step-summary-row">
              <dt>{{ row.label }}</dt>
              <dd [class]="row.tone ?? ''">{{ row.value }}</dd>
            </div>
          }
        </dl>
      }

      <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        @if (ctaIcon(); as icon) {
          <og-icon [name]="icon" [size]="15" />
        }
        {{ ctaLabel() }}
        @if (!ctaIcon()) {
          <og-icon name="chevron" [size]="15" />
        }
      </button>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
  `,
})
export class OgLigaResumoComponent {
  readonly kicker = input.required<string>();
  readonly summary = input.required<LeagueAsideSummary>();
  readonly ctaLabel = input.required<string>();
  /** Ícone à esquerda do rótulo (ex.: `check` em "Salvar etapa"); sem ele, seta à direita. */
  readonly ctaIcon = input<OgIconName | null>(null);
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();

  protected readonly titleId = `og-liga-aside-title-${nextId++}`;
}
