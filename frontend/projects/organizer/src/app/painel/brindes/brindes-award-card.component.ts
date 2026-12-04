import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, effect, input, linkedSignal, output, signal, untracked } from '@angular/core';
import type { Prize, PrizeAward, PrizeDrawEntry } from '../data/prize-draw.model';
import { luckyLabel, requirementLabel } from '../data/prize-draw-selectors';
import { watchPrizeDrawEntry } from '../data/prize-draws-repository';
import { instagramProfileUrl, pickupCodeOf } from './brindes-console-logic';

export interface AwardAction {
  readonly award: PrizeAward;
  readonly checkedRequirementIds: readonly string[];
}

/**
 * Ganhador pendente (A3): Instagram, checklist dos requisitos declarados e as três saídas —
 * Entregue (confere o código de retirada), Não cumpriu e Ausente (as duas sorteiam de novo).
 * Ouve a `entry` do ganhador: é onde estão Instagram, declarações e código.
 */
@Component({
  selector: 'og-brindes-award-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [DatePipe],
  template: `
    <div class="ac">
      <div class="ac-head">
        <div>
          <span class="ac-kicker">Aguardando retirada</span>
          <b class="ac-name">{{ award().displayName }}</b>
        </div>
        <span class="ac-num">Nº {{ lucky() }}</span>
      </div>

      <div class="ac-insta">
        @if (entryError()) {
          <span class="ac-muted">Não foi possível carregar os dados do ganhador.</span>
        } @else if (entry(); as e) {
          @if (e.instagramHandle) {
            Instagram: <b>{{ e.instagramHandle }}</b>
            @if (instagramUrl(); as url) {
              · <a [href]="url" target="_blank" rel="noopener noreferrer">Abrir perfil</a>
            }
          } @else {
            <span class="ac-muted">Sem Instagram informado.</span>
          }
        } @else {
          <span class="ac-muted">Carregando…</span>
        }
      </div>

      @if (prize().requirements.length > 0) {
        <div class="ac-reqs">
          <span class="ac-kicker">Requisitos do apoiador · confira antes de entregar</span>
          @for (req of prize().requirements; track req.id) {
            <label class="ac-req">
              <input type="checkbox" [checked]="isChecked(req.id)" (change)="toggle(req.id)" />
              <span class="ac-req-text">{{ label(req) }}</span>
              <span class="ac-muted">
                @if (declaredAt(req.id); as at) {
                  declarou às {{ at | date: 'HH:mm' }} ·
                }
                {{ isChecked(req.id) ? 'conferido' : 'marque ao conferir' }}
              </span>
            </label>
          }
        </div>
      }

      <div class="ac-actions">
        <button type="button" class="og-mini-btn og-mini-btn-primary ac-main" [disabled]="busy()" (click)="emitDeliver()">
          Entregue{{ pickupCode() ? ' · confirmar código ' + pickupCode() : '' }}
        </button>
        @if (prize().requirements.length > 0) {
          <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="unmet.emit(action())">
            Não cumpriu · sortear de novo
          </button>
        }
        <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="absent.emit(action())">
          Ausente · sortear de novo
        </button>
      </div>
    </div>
  `,
  styles: `
    .ac {
      display: flex;
      flex-direction: column;
      gap: 12px;
      padding: 16px;
      border-radius: var(--nx-r-3);
      border: 1px solid rgb(255 106 26 / 40%);
      background: var(--nx-surface-0);
    }
    .ac-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }
    .ac-head > div {
      display: flex;
      flex-direction: column;
      gap: 2px;
      min-width: 0;
    }
    .ac-kicker {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .ac-name {
      font-family: var(--nx-font-display);
      font-size: 20px;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .ac-num {
      font-family: var(--nx-font-mono);
      font-size: 20px;
      font-weight: 800;
      color: var(--nx-orange-500);
    }
    .ac-insta {
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .ac-insta b {
      color: var(--nx-text);
    }
    .ac-insta a {
      color: var(--nx-orange-400);
    }
    .ac-reqs {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .ac-req {
      display: flex;
      align-items: center;
      gap: 10px;
      font-size: 13.5px;
      cursor: pointer;
      flex-wrap: wrap;
    }
    .ac-req input {
      width: 18px;
      height: 18px;
      accent-color: var(--nx-win);
    }
    .ac-req-text {
      flex: 1;
      min-width: 160px;
    }
    .ac-muted {
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .ac-actions {
      display: flex;
      gap: 8px;
      flex-wrap: wrap;
    }
    .ac-actions .og-mini-btn {
      height: 44px;
    }
    .ac-main {
      flex: 1;
      justify-content: center;
      min-width: 200px;
    }
  `,
})
export class BrindesAwardCardComponent {
  readonly tournamentId = input.required<string>();
  readonly prize = input.required<Prize>();
  readonly award = input.required<PrizeAward>();
  readonly busy = input(false);

  /** `pickupCode` vai junto para o console confirmar o código na entrega. */
  readonly deliver = output<AwardAction & { pickupCode: string | null }>();
  readonly unmet = output<AwardAction>();
  readonly absent = output<AwardAction>();

  protected readonly entry = signal<PrizeDrawEntry | null>(null);
  protected readonly entryError = signal(false);

  /** Recomeça só quando muda o ganhador (uid + índice), não a cada snapshot. */
  private readonly awardKey = computed(() => `${this.award().uid}#${this.award().index}`);
  protected readonly checked = linkedSignal<string, readonly string[]>({
    source: () => this.awardKey(),
    computation: () => untracked(() => this.award().checkedRequirementIds),
  });
  private readonly winnerUid = computed(() => this.award().uid);

  protected readonly lucky = computed(() => luckyLabel(this.award().luckyNumber));
  protected readonly pickupCode = computed(() => pickupCodeOf(this.entry(), this.prize().id, this.award().index));
  protected readonly instagramUrl = computed(() => instagramProfileUrl(this.entry()?.instagramHandle ?? null));

  constructor() {
    effect((onCleanup) => {
      const tid = this.tournamentId();
      const uid = this.winnerUid();
      this.entry.set(null);
      this.entryError.set(false);
      const unsubscribe = watchPrizeDrawEntry(
        tid,
        uid,
        (entry) => this.entry.set(entry),
        () => this.entryError.set(true),
      );
      onCleanup(() => unsubscribe());
    });
  }

  protected isChecked(reqId: string): boolean {
    return this.checked().includes(reqId);
  }

  protected toggle(reqId: string): void {
    this.checked.update((list) => (list.includes(reqId) ? list.filter((id) => id !== reqId) : [...list, reqId]));
  }

  protected declaredAt(reqId: string): number | null {
    return this.entry()?.declarations[this.prize().id]?.[reqId] || null;
  }

  protected label(req: Prize['requirements'][number]): string {
    return requirementLabel(req);
  }

  protected action(): AwardAction {
    return { award: this.award(), checkedRequirementIds: this.checked() };
  }

  protected emitDeliver(): void {
    this.deliver.emit({ ...this.action(), pickupCode: this.pickupCode() });
  }
}
