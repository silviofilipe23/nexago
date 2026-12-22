import { kobStageTitle, type KobScoring } from '@nexago/king-of-beach';
import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { kobStageDrafts, patchKobStage } from '../../data/kob-stage-plan';
import type { KobDraftConfig } from '../../data/tournament-create.model';
import { kobSpots } from '../../data/kob-plan-summary';
import { OgKobStepperComponent } from '../../ui/kob-stepper.component';

const TARGET_MIN = 5;
const TARGET_MAX = 50;

interface ScoringRow {
  key: string;
  title: string;
  scoring: KobScoring | undefined;
  patchWith: (scoring: KobScoring | undefined) => Partial<KobDraftConfig>;
}

const CHOICES = [
  { bestOf: null, label: 'O da categoria' },
  { bestOf: 1, label: 'Set único' },
  { bestOf: 3, label: 'Melhor de 3' },
] as const;

/** Placar por fase do Rei/Rainha da Praia: cada uma segue o da categoria até o organizador trocar. */
@Component({
  selector: 'og-kob-placares',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgKobStepperComponent],
  template: `
    <div>
      <h3>Placar por fase</h3>
      <p>Uma fase pode ter placar próprio, como a final em melhor de 3.</p>
    </div>
    <ul>
      @for (row of rows(); track row.key) {
        <li>
          <div class="line">
            <span class="name" [id]="'kob-placar-' + row.key">{{ row.title }}</span>
            <div class="chips" role="radiogroup" [attr.aria-labelledby]="'kob-placar-' + row.key">
              @for (choice of choices; track choice.label) {
                <button type="button" role="radio" [class.active]="isActive(row, choice.bestOf)" [attr.aria-checked]="isActive(row, choice.bestOf)" (click)="choose(row, choice.bestOf)">{{ choice.label }}</button>
              }
            </div>
          </div>
          @if (row.scoring; as own) {
            <div class="targets">
              <og-kob-stepper label="Set até" [value]="own.setTarget" [min]="min" [max]="max" [less]="'Menos pontos por set: ' + row.title" [more]="'Mais pontos por set: ' + row.title" (valueChange)="setTarget(row, own, $event)" />
              @if (own.bestOf > 1) {
                <og-kob-stepper label="Set decisivo até" [value]="own.decidingSetTarget" [min]="min" [max]="own.setTarget" [less]="'Menos pontos no set decisivo: ' + row.title" [more]="'Mais pontos no set decisivo: ' + row.title" (valueChange)="emit(row, { bestOf: own.bestOf, setTarget: own.setTarget, decidingSetTarget: $event })" />
              }
            </div>
          }
        </li>
      }
    </ul>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 12px; min-width: 0; font-family: var(--nx-font-ui); color: var(--nx-text); }
    h3 { margin: 0; font-family: var(--nx-font-display); font-size: 15px; font-weight: 700; line-height: 1.3; letter-spacing: -0.01em; }
    p { margin: 4px 0 0; font-size: 12.5px; line-height: 1.5; color: var(--nx-text-mute); }
    ul { margin: 0; padding: 0; list-style: none; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); }
    li { padding: 12px 16px; }
    li + li { border-top: 1px solid var(--nx-line); }
    .line { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 8px 16px; }
    .name { font-family: var(--nx-font-display); font-size: 14px; font-weight: 600; }
    .chips { display: flex; flex-wrap: wrap; gap: 6px; }
    button { min-height: 40px; padding: 0 14px; border: 1px solid var(--nx-line-strong); border-radius: var(--nx-r-pill); background: var(--nx-surface-1); color: var(--nx-text); font-family: var(--nx-font-display); font-weight: 600; font-size: 13px; cursor: pointer; }
    button.active { border-color: var(--nx-orange-500); background: var(--nx-orange-tint); color: var(--nx-orange-400); }
    button:focus-visible { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
    .targets { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 180px), 1fr)); gap: 16px; margin-top: 14px; }
  `,
})
export class OgKobPlacaresComponent {
  readonly config = input.required<KobDraftConfig>();
  /** O placar da categoria: ponto de partida quando a fase ganha o dela. */
  readonly base = input.required<Pick<KobScoring, 'setTarget' | 'decidingSetTarget'>>();
  readonly configChange = output<Partial<KobDraftConfig>>();

  protected readonly choices = CHOICES;
  protected readonly min = TARGET_MIN;
  protected readonly max = TARGET_MAX;

  protected readonly rows = computed<ScoringRow[]>(() => {
    const config = this.config();
    return [
      { key: 'first', title: kobStageTitle(1), scoring: config.firstScoring, patchWith: (firstScoring) => ({ firstScoring }) },
      ...kobStageDrafts(config).map(({ scoring }, index): ScoringRow => ({
        key: String(index + 2),
        title: kobStageTitle(index + 2),
        scoring,
        patchWith: (next) => ({ stages: undefined, ...patchKobStage(config, index, { scoring: next }, kobSpots(config)) }),
      })),
      { key: 'final', title: 'Final', scoring: config.finalScoring, patchWith: (finalScoring) => ({ finalScoring }) },
    ];
  });

  protected isActive(row: ScoringRow, bestOf: number | null): boolean {
    return (row.scoring?.bestOf ?? null) === bestOf;
  }

  protected choose(row: ScoringRow, bestOf: number | null): void {
    const { setTarget, decidingSetTarget } = row.scoring ?? this.base();
    this.emit(row, bestOf === null ? undefined : { bestOf, setTarget, decidingSetTarget: Math.min(decidingSetTarget, setTarget) });
  }

  /** O decisivo nunca passa do alvo do set. */
  protected setTarget(row: ScoringRow, own: KobScoring, setTarget: number): void {
    this.emit(row, { ...own, setTarget, decidingSetTarget: Math.min(own.decidingSetTarget, setTarget) });
  }

  protected emit(row: ScoringRow, scoring: KobScoring | undefined): void {
    this.configChange.emit(row.patchWith(scoring));
  }
}
