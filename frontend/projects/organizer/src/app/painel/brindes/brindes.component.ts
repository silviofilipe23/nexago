import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { environment } from '../../../environments/environment';
import { updatePrizeDrawRules } from '../data/organizer-ops.service';
import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import { DEFAULT_PRIZE_DRAW_RULES } from '../data/prize-draw.model';
import { prizeDrawTotals, prizeRowSummary } from '../data/prize-draw-selectors';
import { countPrizeDrawEntries } from '../data/prize-draws-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { BrindeEditorComponent } from './brinde-editor.component';
import { BrindesPrizeTableComponent } from './brindes-prize-table.component';
import { BrindesRulesCardComponent, type PrizeRulesChange } from './brindes-rules-card.component';
import { BrindesShareCardComponent } from './brindes-share-card.component';
import { prizeAppUrl } from './prize-draw-links';
import { PrizeDrawStore } from './prize-draw.store';

/** Editor aberto: `'new'` ou o id do brinde. */
type EditorTarget = 'new' | string;

/**
 * Sorteio de brindes — lista do torneio (A1): brindes, regras e divulgação. O sorteio em si
 * acontece no console (`./console`). Lê `prizeDraws/{id}` ao vivo; escreve só por callable.
 */
@Component({
  selector: 'og-brindes',
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [PrizeDrawStore],
  imports: [
    DatePipe,
    RouterLink,
    OgPageHeaderComponent,
    OgCardComponent,
    OgIconComponent,
    BrindesPrizeTableComponent,
    BrindesRulesCardComponent,
    BrindesShareCardComponent,
    BrindeEditorComponent,
  ],
  template: `
    <og-page-header title="Sorteio de brindes" subtitle="Os atletas entram na lista pelo app. Você sorteia ao vivo daqui.">
      <button type="button" class="og-mini-btn" (click)="editor.set('new')">
        <og-icon name="plus" [size]="14" />Novo brinde
      </button>
      <a class="og-mini-btn og-mini-btn-primary" routerLink="console">
        <og-icon name="tv" [size]="14" />Abrir console do sorteio
      </a>
    </og-page-header>

    <div class="og-content">
      @if (feedback(); as msg) {
        <p class="br-feedback" [class.error]="feedbackIsError()" role="status">{{ msg }}</p>
      }

      @if (store.loading()) {
        <og-card pad="sm"><div class="og-skeleton-line" style="width:100%"></div></og-card>
      } @else if (store.error()) {
        <og-card>
          <p class="br-empty">Não foi possível carregar o sorteio. Verifique a conexão: a tela volta sozinha.</p>
        </og-card>
      } @else {
        <div class="og-kpi-row br-kpis">
          <og-card pad="sm" class="br-kpi">
            <div class="og-kpi-label">Brindes</div>
            <div class="og-kpi-value sm">{{ totals().prizes }}</div>
            <div class="og-kpi-sub">{{ totals().units }} {{ totals().units === 1 ? 'unidade' : 'unidades' }}</div>
          </og-card>
          <og-card pad="sm" class="br-kpi">
            <div class="og-kpi-label">Atletas na lista</div>
            <div class="og-kpi-value sm">{{ entrantsLabel() }}</div>
            <div class="og-kpi-sub">em ao menos um brinde</div>
          </og-card>
          <og-card pad="sm" class="br-kpi">
            <div class="og-kpi-label">Sorteados</div>
            <div class="og-kpi-value sm">{{ totals().drawn }} / {{ totals().units }}</div>
            <div class="og-kpi-sub">
              @if (draw()?.drawAt; as at) {
                Sorteio {{ at | date: "EEE HH:mm" }}
              } @else {
                Horário a definir
              }
            </div>
          </og-card>
          <og-card pad="sm" class="br-kpi">
            <div class="og-kpi-label">Entregues</div>
            <div class="og-kpi-value sm br-win">{{ totals().delivered }}</div>
            <div class="og-kpi-sub">Confirme na retirada</div>
          </og-card>
        </div>

        <div class="br-grid">
          <og-card pad="0" title="Brindes" class="br-list">
            @if (rows().length > 0) {
              <og-brindes-prize-table [rows]="rows()" (edit)="editor.set($event)" />
            } @else {
              <div class="br-empty-box">
                <og-icon name="trophy" [size]="26" />
                <p>Nenhum brinde ainda. Cadastre o primeiro e publique para abrir a lista no app.</p>
                <button type="button" class="og-mini-btn og-mini-btn-primary" (click)="editor.set('new')">Novo brinde</button>
              </div>
            }
          </og-card>
          <div class="br-side">
            <og-brindes-rules-card
              [rules]="draw()?.rules ?? defaultRules"
              [drawAt]="draw()?.drawAt ?? null"
              [locked]="rulesLocked()"
              [busy]="savingRules()"
              (changed)="saveRules($event)"
            />
            <og-brindes-share-card [url]="shareUrl()" />
          </div>
        </div>
      }
    </div>

    @if (editor() !== null) {
      <og-brinde-editor
        [tournamentId]="id()"
        [prize]="editingPrize()"
        (closed)="editor.set(null)"
        (saved)="onSaved($event)"
      />
    }
  `,
  styles: `
    .br-kpis {
      flex-wrap: wrap;
    }
    .br-kpi {
      flex: 1;
      min-width: 160px;
    }
    .br-win {
      color: var(--nx-win);
    }
    .br-grid {
      display: grid;
      grid-template-columns: minmax(0, 1fr) 340px;
      gap: 16px;
      align-items: start;
    }
    .br-side {
      display: flex;
      flex-direction: column;
      gap: 16px;
      min-width: 0;
    }
    .br-empty-box {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 10px;
      padding: 36px 20px;
      text-align: center;
      color: var(--nx-text-mute);
      font-size: 13px;
    }
    .br-empty-box p,
    .br-empty {
      margin: 0;
      color: var(--nx-text-mute);
      font-size: 13px;
    }
    .br-feedback {
      margin: 0;
      padding: 10px 14px;
      border-radius: 10px;
      background: rgb(43 209 126 / 12%);
      color: var(--nx-win);
      font-size: 13px;
    }
    .br-feedback.error {
      background: rgb(255 59 48 / 12%);
      color: var(--nx-live);
    }
    @media (max-width: 1100px) {
      .br-grid {
        grid-template-columns: 1fr;
      }
    }
  `,
})
export class BrindesComponent {
  /** `:id` do torneio (router input binding). */
  readonly id = input.required<string>();

  protected readonly store = inject(PrizeDrawStore);

  protected readonly defaultRules = DEFAULT_PRIZE_DRAW_RULES;
  protected readonly editor = signal<EditorTarget | null>(null);
  protected readonly entrants = signal<number | null>(null);
  protected readonly savingRules = signal(false);
  protected readonly feedback = signal<string | null>(null);
  protected readonly feedbackIsError = signal(false);

  protected readonly draw = this.store.draw;
  protected readonly totals = computed(() => prizeDrawTotals(this.draw()));
  protected readonly rows = computed(() => {
    const draw = this.draw();
    return draw ? draw.prizes.map((p) => prizeRowSummary(p, draw)) : [];
  });
  protected readonly editingPrize = computed(() => {
    const target = this.editor();
    if (target === null || target === 'new') return null;
    return this.draw()?.prizes.find((p) => p.id === target) ?? null;
  });
  protected readonly rulesLocked = computed(() => {
    const status = this.draw()?.status;
    return status === 'live' || status === 'closed';
  });
  protected readonly shareUrl = computed(() => prizeAppUrl(environment.athleteAppUrl, this.id()));
  protected readonly entrantsLabel = computed(() => {
    const n = this.entrants();
    return n == null ? '—' : String(n);
  });

  constructor() {
    effect(() => {
      const id = this.id();
      this.store.tournamentId.set(id);
      this.entrants.set(null);
      // Contagem por agregação: não baixa as entradas. Falha só deixa o KPI em "—".
      void countPrizeDrawEntries(id)
        .then((n) => this.entrants.set(n))
        .catch(() => this.entrants.set(null));
    });
  }

  protected onSaved(message: string): void {
    this.editor.set(null);
    this.showFeedback(message, false);
  }

  protected async saveRules(change: PrizeRulesChange): Promise<void> {
    if (this.savingRules()) return;
    this.savingRules.set(true);
    try {
      await updatePrizeDrawRules(this.id(), change.rules, change.drawAt);
      this.showFeedback('Regras salvas.', false);
    } catch (e) {
      this.showFeedback(friendlyPrizeDrawError(e, 'Não foi possível salvar as regras.'), true);
    } finally {
      this.savingRules.set(false);
    }
  }

  private showFeedback(message: string, isError: boolean): void {
    this.feedback.set(message);
    this.feedbackIsError.set(isError);
  }
}
