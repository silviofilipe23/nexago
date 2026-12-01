import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import {
  QUALIFY_ALL_CLASSIFIED_MESSAGE,
  QUALIFY_ALL_FIT_MESSAGE,
  qualifyPlanLabel,
  type QualifyPlan,
} from '../data/qualify-plan';
import { OgCardComponent } from '../ui/card.component';

/** Formato da categoria de qualify na tela de seeds: fixo (sem chips) e a prévia da chave.
 *  Sem plano (`null`) há vaga para todos — quem chama troca "Publicar chave" por "Classificar todos". */
@Component({
  selector: 'og-qualify-seeds-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent],
  template: `
    <og-card kicker="Formato" title="Sistema de disputa">
      <div class="og-qualify-format">
        <span class="og-chip active" aria-current="true">Qualify</span>
      </div>
      <p class="og-qualify-preview" data-testid="qualify-preview">{{ preview() }}</p>
    </og-card>
  `,
  styles: `
    .og-qualify-format {
      display: flex;
    }
    .og-qualify-format .og-chip {
      cursor: default;
    }
    .og-qualify-preview {
      margin: 12px 0 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-dim);
    }
  `,
})
export class QualifySeedsCardComponent {
  readonly plan = input<QualifyPlan | null>(null);
  /** O qualify já foi concluído (`bracketStatus: completed`): todos já estão na principal. */
  readonly classified = input(false);

  protected readonly preview = computed(() => {
    const plan = this.plan();
    if (plan) return qualifyPlanLabel(plan);
    return this.classified() ? QUALIFY_ALL_CLASSIFIED_MESSAGE : QUALIFY_ALL_FIT_MESSAGE;
  });
}
