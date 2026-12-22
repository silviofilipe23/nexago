import { ChangeDetectionStrategy, Component, computed, input, linkedSignal, output, signal } from '@angular/core';
import { updateLadder } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { EscadaVitrineCamposComponent } from './escada-vitrine-campos.component';
import {
  LADDER_STAGE_LABEL,
  formatDayKey,
  ladderStages,
  showcaseOf,
  showcasePayload,
  type LadderShowcase,
  type LadderStageState,
  type LadderSummary,
} from './escada.model';

const STAGE_TONE: Record<LadderStageState, 'green' | 'yellow' | 'dim'> = { done: 'dim', current: 'green', upcoming: 'yellow' };

/** A liga por trás do ranking: as etapas (uma por rodada) e o que o atleta vê na listagem. */
@Component({
  selector: 'og-escada-liga',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgPillComponent, EscadaVitrineCamposComponent],
  template: `
    <og-card title="Na lista de ligas do atleta">
      <og-escada-vitrine-campos [value]="draft()" (changed)="patch($event)" />
      @if (error(); as msg) {
        <div class="og-alert" role="alert">{{ msg }}</div>
      }
      <div class="og-liga-foot">
        <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="!dirty() || saving()" (click)="save()">
          {{ saving() ? 'Salvando…' : 'Salvar' }}
        </button>
      </div>
    </og-card>

    <og-card title="Etapas da liga" pad="0">
      <div class="og-table-head">
        <span style="flex:1">Etapa</span>
        <span style="width:240px">Período</span>
        <span style="width:130px">Situação</span>
      </div>
      <div class="og-table-body">
        @for (s of stages(); track s.round) {
          <div class="og-row">
            <span style="flex:1" class="og-liga-name">Rodada {{ s.round }}</span>
            <span style="width:240px" class="og-liga-dates">{{ day(s.startsOn) }} a {{ day(s.lastDay) }}</span>
            <span style="width:130px"><og-pill [tone]="stageTone[s.state]">{{ stageLabel[s.state] }}</og-pill></span>
          </div>
        } @empty {
          <p class="og-empty">Nenhuma rodada aconteceu nesta liga.</p>
        }
      </div>
    </og-card>
    @if (openEnded()) {
      <p class="og-liga-note">Sem número de rodadas definido: a próxima etapa aparece quando a atual fecha.</p>
    }
  `,
  styles: `
    :host {
      display: grid;
      gap: 12px;
    }
    .og-liga-foot {
      display: flex;
      justify-content: flex-end;
      margin-top: 16px;
    }
    .og-liga-name {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-liga-dates {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-liga-note {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
  `,
})
export class EscadaLigaComponent {
  readonly ladder = input.required<LadderSummary>();
  /** Gravou: a tela recarrega o ranking. */
  readonly saved = output<void>();

  protected readonly draft = linkedSignal<LadderShowcase>(() => showcaseOf(this.ladder()));
  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly dirty = computed(
    () => JSON.stringify(showcasePayload(this.draft())) !== JSON.stringify(showcasePayload(showcaseOf(this.ladder()))),
  );
  protected readonly stages = computed(() => ladderStages(this.ladder()));
  protected readonly openEnded = computed(() => {
    const l = this.ladder();
    return l.finalRound == null && (l.status === 'draft' || l.status === 'running');
  });

  protected readonly stageLabel = LADDER_STAGE_LABEL;
  protected readonly stageTone = STAGE_TONE;
  protected readonly day = formatDayKey;

  protected patch(change: Partial<LadderShowcase>): void {
    this.draft.update((d) => ({ ...d, ...change }));
  }

  protected async save(): Promise<void> {
    this.saving.set(true);
    this.error.set(null);
    try {
      await updateLadder(this.ladder().id, showcasePayload(this.draft()));
      this.saved.emit();
    } catch (e) {
      this.error.set(friendlyLadderError(e, 'Não foi possível salvar. Tente de novo em instantes.'));
    } finally {
      this.saving.set(false);
    }
  }
}
