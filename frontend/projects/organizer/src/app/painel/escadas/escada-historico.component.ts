import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { listLadderRounds, listRoundGroups } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { formatDayKey, type LadderSummary } from './escada.model';
import {
  athleteName,
  deltaLabel,
  deltaTone,
  formatDateTime,
  groupSituation,
  type LadderGroup,
  type LadderRound,
} from './escada-rodada.model';

/** Histórico das rodadas fechadas: escolhe a rodada e vê, grupo a grupo, a colocação, o
 *  movimento (▲ sobe, ▼ desce) e os W.O. gravados no fechamento. Só leitura: a Fase 1 não
 *  reabre rodada fechada. */
@Component({
  selector: 'og-escada-historico',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgCardComponent, OgPillComponent],
  template: `
    @if (loading()) {
      <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
    } @else if (loadError(); as msg) {
      <div class="og-alert" role="alert">{{ msg }}</div>
    } @else if (closedRounds().length === 0) {
      <og-card><p class="og-empty">Nenhuma rodada fechada ainda. O histórico aparece depois do 1º fechamento.</p></og-card>
    } @else {
      <div class="og-hist-rounds" role="tablist" aria-label="Rodadas fechadas">
        @for (r of closedRounds(); track r.round) {
          <button type="button" class="og-chip" role="tab" [class.active]="r.round === selected()" [attr.aria-selected]="r.round === selected()" (click)="select(r.round)">
            Rodada {{ r.round }}
          </button>
        }
      </div>

      @if (selectedRound(); as r) {
        <p class="og-hist-note">
          De {{ day(r.startDate) }} · fechada em {{ when(r.closedAtMs) }}.
          @if (idleCount() > 0) {
            {{ idleCount() }} atleta(s) ficaram sem grupo e mantiveram a posição.
          }
        </p>
      }

      @if (loadingGroups()) {
        <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
      } @else {
        <div class="og-hist-grid">
          @for (g of divisionGroups(); track g.id) {
            <og-card [title]="'Grupo ' + g.index" pad="0">
              <div class="og-hist-head">
                <og-pill [tone]="situation(g).tone">{{ situation(g).label }}</og-pill>
                <a class="og-ghost-btn" [routerLink]="['/painel/escadas', ladder().id, 'grupos', g.id]">Ver grupo</a>
              </div>
              <div>
                @for (s of g.standings; track s.uid) {
                  <div class="og-hist-row">
                    <span class="og-hist-mono">{{ s.place }}º</span>
                    <span class="og-hist-name">{{ name(g, s.uid) }}</span>
                    <og-pill [tone]="tone(s.delta)">{{ s.walkover ? 'W.O. ' : '' }}{{ delta(s.delta) }}</og-pill>
                  </div>
                } @empty {
                  <p class="og-empty">Sem classificação gravada.</p>
                }
              </div>
            </og-card>
          } @empty {
            <og-card><p class="og-empty">Esta divisão não teve grupos nesta rodada.</p></og-card>
          }
        </div>
      }
    }
  `,
  styles: `
    :host {
      display: grid;
      gap: 12px;
    }
    .og-hist-row {
      display: grid;
      grid-template-columns: 32px 1fr auto;
      gap: 10px;
      align-items: center;
      padding: 9px 16px;
      border-top: 1px solid var(--nx-line);
    }
    .og-hist-rounds {
      display: flex;
      gap: 6px;
      flex-wrap: wrap;
    }
    .og-hist-note {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
    .og-hist-grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
      gap: 12px;
    }
    .og-hist-head {
      display: flex;
      justify-content: space-between;
      align-items: center;
      padding: 0 16px 8px;
    }
    .og-hist-mono {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-hist-name {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
  `,
})
export class EscadaHistoricoComponent {
  readonly ladder = input.required<LadderSummary>();
  readonly divisionId = input.required<string>();

  protected readonly rounds = signal<LadderRound[]>([]);
  protected readonly groups = signal<LadderGroup[]>([]);
  protected readonly selected = signal(0);
  protected readonly loading = signal(true);
  protected readonly loadingGroups = signal(false);
  protected readonly loadError = signal<string | null>(null);

  protected readonly closedRounds = computed(() => this.rounds().filter((r) => r.status === 'closed'));
  protected readonly selectedRound = computed(() => this.closedRounds().find((r) => r.round === this.selected()) ?? null);
  protected readonly divisionGroups = computed(() => this.groups().filter((g) => g.divisionId === this.divisionId()));
  protected readonly idleCount = computed(() => this.selectedRound()?.idle[this.divisionId()]?.length ?? 0);

  constructor() {
    effect(() => {
      void this.load(this.ladder().id, this.ladder().currentRound);
    });
  }

  protected situation(g: LadderGroup) {
    return groupSituation(g);
  }

  protected name(g: LadderGroup, uid: string): string {
    return athleteName(g, uid);
  }

  protected delta(d: number): string {
    return deltaLabel(d);
  }

  protected tone(d: number) {
    return deltaTone(d);
  }

  protected day(key: string): string {
    return formatDayKey(key);
  }

  protected when(ms: number | null): string {
    return formatDateTime(ms);
  }

  /** `currentRound` entra na dependência só para recarregar depois de um fechamento. */
  private async load(ladderId: string, _currentRound: number): Promise<void> {
    this.loading.set(true);
    this.loadError.set(null);
    try {
      this.rounds.set(await listLadderRounds(ladderId));
      const latest = this.closedRounds()[0];
      if (latest) await this.select(latest.round);
    } catch (e) {
      this.loadError.set(friendlyLadderError(e, 'Não foi possível carregar o histórico.'));
    } finally {
      this.loading.set(false);
    }
  }

  protected async select(round: number): Promise<void> {
    this.selected.set(round);
    this.loadingGroups.set(true);
    try {
      this.groups.set(await listRoundGroups(this.ladder().id, round));
    } catch (e) {
      this.loadError.set(friendlyLadderError(e, 'Não foi possível carregar a rodada.'));
    } finally {
      this.loadingGroups.set(false);
    }
  }
}
