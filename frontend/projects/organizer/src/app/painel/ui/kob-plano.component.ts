import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { kobPlanSummary, kobScoringText } from '../data/kob-plan-summary';
import type { KobWordGender } from '../data/kob-words';
import type { KobDraftConfig } from '../data/tournament-create.model';
import { OgIconComponent } from './icon.component';

/** Plano do Rei/Rainha da Praia em blocos: a classificatória, cada fase seguinte e a final. */
@Component({
  selector: 'og-kob-plano',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <div class="kp-head">
      <h3>{{ heading() }}</h3>
      <span aria-live="polite"><strong>{{ plan().totalGames }}</strong> jogos no total</span>
    </div>
    <ol class="kp-stages">
      <li class="kp-stage">
        <div class="kp-name">Classificatória</div>
        <div class="kp-number"><strong>{{ plan().spots }}</strong> vagas</div>
        <p class="kp-games">{{ plan().stage1Games }} jogos, {{ plan().gamesPerAthlete }} por atleta</p>
        @if (firstScoring()) { <p class="kp-scoring">Placar: {{ firstScoring() }}</p> }
        <p>{{ plan().qualifierText }}</p>
      </li>
      @for (stage of plan().laterStages; track stage.stage) {
        <li class="kp-arrow" aria-hidden="true"><og-icon name="chevron" [size]="14" /></li>
        <li class="kp-stage">
          <div class="kp-name">{{ stage.title }}</div>
          <div class="kp-number"><strong>{{ stage.entrants }}</strong> atletas{{ stage.groupCount > 1 ? ' em ' + stage.groupCount + ' grupos' : '' }}</div>
          <p class="kp-games">+ {{ stage.games }} jogos, {{ stage.gamesPerAthlete }} por atleta</p>
          @if (stage.scoringText) { <p class="kp-scoring">Placar: {{ stage.scoringText }}</p> }
          <p>Tabela zerada. {{ stage.qualifierText }}.</p>
        </li>
      }
      <li class="kp-arrow" aria-hidden="true"><og-icon name="chevron" [size]="14" /></li>
      <li class="kp-stage">
        <div class="kp-name">Final</div>
        <div class="kp-number"><strong>2</strong> finalistas</div>
        <p class="kp-games">1 jogo, dupla contra dupla</p>
        @if (finalScoring()) { <p class="kp-scoring">Placar: {{ finalScoring() }}</p> }
        <p>Cada finalista escolhe quem joga ao seu lado.</p>
      </li>
    </ol>
  `,
  styles: `
    :host {
      display: block;
      font-family: var(--nx-font-ui);
      color: var(--nx-text-mute);
    }
    .kp-head {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      justify-content: space-between;
      gap: 6px 16px;
      font-size: 13px;
    }
    h3 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 15px;
      line-height: 1.3;
      letter-spacing: -0.01em;
      color: var(--nx-text);
    }
    strong {
      font-family: var(--nx-font-mono);
      font-weight: 600;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .kp-stages {
      display: flex;
      flex-wrap: wrap;
      gap: 4px;
      margin: 14px 0 0;
      padding: 0;
      list-style: none;
    }
    .kp-stage {
      flex: 1 1 170px;
      min-width: 0;
      box-sizing: border-box;
      padding: 16px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
    }
    .kp-name {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13.5px;
      color: var(--nx-text);
    }
    .kp-number {
      display: flex;
      align-items: baseline;
      gap: 7px;
      margin-top: 10px;
      font-size: 12.5px;
    }
    .kp-number strong {
      font-size: 30px;
      line-height: 1;
      letter-spacing: -0.03em;
    }
    p {
      margin: 0;
      font-size: 12.5px;
      line-height: 1.5;
    }
    .kp-games {
      margin-top: 10px;
      color: var(--nx-text);
    }
    .kp-arrow {
      flex: none;
      display: grid;
      place-items: center;
      width: 16px;
      color: var(--nx-text-dim);
    }
  `,
})
export class OgKobPlanoComponent {
  readonly config = input.required<KobDraftConfig>();
  readonly gender = input<KobWordGender>(null);
  readonly heading = input('O que isso significa');

  protected readonly plan = computed(() => kobPlanSummary(this.config(), this.gender()));
  protected readonly firstScoring = computed(() => kobScoringText(this.config().firstScoring));
  protected readonly finalScoring = computed(() => kobScoringText(this.config().finalScoring));
}
