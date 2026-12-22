import { kobStageName, kobStageTitle } from '@nexago/king-of-beach';
import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import {
  addKobStage,
  canAddKobStage,
  canRemoveKobStage,
  kobEntrantLimits,
  kobGroupCountLimits,
  kobStageDrafts,
  kobStageGroupSizes,
  patchKobStage,
  removeKobStage,
  type KobStageChain,
  type KobStageDraft,
} from '../data/kob-stage-plan';
import { OgIconComponent } from './icon.component';
import { OgKobStepperComponent } from './kob-stepper.component';

function divisionText(draft: KobStageDraft): string {
  const sizes = kobStageGroupSizes(draft);
  return sizes.length === 1 ? `Um grupo de ${sizes[0]}.` : `Divisão: ${sizes.join(' · ')}`;
}

/** As fases entre a classificatória e a final: quantos passam para cada uma e em quantos grupos
 *  jogam. Usada na criação da categoria e na geração dos grupos; só emite o plano novo. */
@Component({
  selector: 'og-kob-fases-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, OgKobStepperComponent],
  template: `
    <div class="head">
      <h3>Fases até a final</h3>
      <p>Cada fase zera a tabela e refaz os grupos com quem passou. Da última saem os 2 finalistas.</p>
    </div>
    @for (row of rows(); track row.stage) {
      <section class="stage" [attr.aria-label]="row.title">
        <div class="title">
          <h4>{{ row.title }}</h4>
          @if (canRemove()) {
            <button type="button" class="link" [disabled]="disabled()" [attr.aria-label]="'Remover ' + row.name" (click)="remove(row.index)">Remover</button>
          }
        </div>
        <div class="fields">
          <og-kob-stepper
            label="Classificados"
            [value]="row.draft.entrants"
            [min]="row.entrants.min"
            [max]="row.entrants.max"
            [less]="'Menos classificados para a ' + row.name"
            [more]="'Mais classificados para a ' + row.name"
            [hint]="'Passam da ' + row.previousName + ' para cá.'"
            [disabled]="disabled()"
            (valueChange)="patch(row.index, { entrants: $event })"
          />
          <og-kob-stepper
            label="Grupos"
            [value]="row.draft.groupCount"
            [min]="row.groups.min"
            [max]="row.groups.max"
            [less]="'Menos grupos na ' + row.name"
            [more]="'Mais grupos na ' + row.name"
            [hint]="row.division"
            [disabled]="disabled()"
            (valueChange)="patch(row.index, { groupCount: $event })"
          />
        </div>
      </section>
    } @empty {
      <p class="empty">{{ emptyText() }}</p>
    }
    @if (canAdd()) {
      <button type="button" class="add" [disabled]="disabled()" (click)="add()"><og-icon name="plus" [size]="16" />Adicionar fase</button>
    }
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 12px; min-width: 0; font-family: var(--nx-font-ui); color: var(--nx-text); }
    h3, h4 { margin: 0; font-family: var(--nx-font-display); line-height: 1.3; }
    h3 { font-size: 15px; font-weight: 700; letter-spacing: -0.01em; }
    h4 { font-size: 14px; font-weight: 600; }
    p { margin: 4px 0 0; font-size: 12.5px; line-height: 1.5; color: var(--nx-text-mute); }
    .stage { padding: 14px 16px 16px; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); }
    .title { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 40px; margin-bottom: 8px; }
    .fields { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 180px), 1fr)); gap: 16px; }
    .empty { margin: 0; padding: 14px 16px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); }
    button { font-family: var(--nx-font-display); font-weight: 600; font-size: 13px; cursor: pointer; }
    button:disabled { opacity: 0.45; cursor: default; }
    button:focus-visible { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
    .link { min-height: 40px; padding: 0 12px; border: 0; border-radius: var(--nx-r-2); background: transparent; color: var(--nx-text-mute); }
    .link:hover:not(:disabled) { background: var(--nx-surface-1); color: var(--nx-text); }
    .add { display: inline-flex; align-items: center; justify-content: center; gap: 8px; min-height: 44px; border: 1px dashed var(--nx-line-strong); border-radius: var(--nx-r-3); background: transparent; color: var(--nx-text); }
    .add:hover:not(:disabled) { background: var(--nx-surface-1); }
  `,
})
export class OgKobFasesEditorComponent {
  readonly chain = input.required<KobStageChain>();
  /** Quantos jogam a classificatória. */
  readonly athletes = input.required<number>();
  /** Grupos da classificatória: só com um dá para ir direto à final. */
  readonly firstGroupCount = input.required<number>();
  readonly disabled = input(false);
  readonly chainChange = output<KobStageChain>();

  protected readonly rows = computed(() => {
    const drafts = kobStageDrafts(this.chain());
    return drafts.map((draft, index) => ({
      index,
      draft,
      stage: index + 2,
      title: kobStageTitle(index + 2),
      name: kobStageName(index + 2),
      previousName: kobStageName(index + 1),
      entrants: kobEntrantLimits(drafts, index, this.athletes()),
      groups: kobGroupCountLimits(draft.entrants),
      division: divisionText(draft),
    }));
  });
  protected readonly canAdd = computed(() => canAddKobStage(this.chain(), this.athletes()));
  protected readonly canRemove = computed(() => canRemoveKobStage(this.chain(), this.firstGroupCount()));
  protected readonly emptyText = computed(() =>
    this.canAdd()
      ? 'Sem segunda fase: os 2 primeiros do grupo vão direto à final.'
      : 'Com 4 atletas não há segunda fase: os 2 primeiros do grupo vão direto à final.',
  );

  protected patch(index: number, patch: Partial<KobStageDraft>): void {
    this.chainChange.emit(patchKobStage(this.chain(), index, patch, this.athletes()));
  }

  protected add(): void {
    this.chainChange.emit(addKobStage(this.chain(), this.athletes()));
  }

  protected remove(index: number): void {
    this.chainChange.emit(removeKobStage(this.chain(), index, this.athletes()));
  }
}
