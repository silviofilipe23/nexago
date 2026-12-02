import { ChangeDetectionStrategy, Component, computed, input, output, signal } from '@angular/core';
import type { TournamentInscription } from '../data/inscriptions-repository';
import { distributeQualifyByLevel, swapQualifySides } from '../data/organizer-ops.service';
import type { TeamLevelScore } from '../data/team-level-score';
import type { OrganizerTournament } from '../data/tournament.model';
import {
  distributionRows,
  rebalanceLinkOf,
  swapCandidates,
  swapConfirm,
  type DistributionMove,
} from './qualify-rebalance-view';

const EMPTY_SCORE: TeamLevelScore = { points: null, rating: null, members: [] };

/**
 * Remanejamento principal ↔ qualify da tela Equipes: o botão "Distribuir por nível" (prévia do
 * servidor → aplicar) e o diálogo "Trocar com…", aberto pela gaveta da dupla (`openSwap`).
 * Design: docs/superpowers/specs/2026-12-02-qualify-remanejo-por-nivel-design.md
 */
@Component({
  selector: 'og-qualify-rebalance',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (link()) {
      <button type="button" class="og-mini-btn" data-testid="distribute-by-level" (click)="openDistribution()">
        Distribuir por nível
      </button>
    }

    @if (distribution(); as d) {
      <div class="og-rb-backdrop" (click)="closeDistribution()" (document:keydown.escape)="closeDistribution()">
        <div class="og-rb-dialog" role="dialog" aria-modal="true" aria-label="Distribuir por nível" (click)="$event.stopPropagation()">
          <div class="og-rb-title">Distribuir por nível</div>
          @if (d.loading) {
            <p class="og-rb-text">Calculando pela pontuação de nível…</p>
          } @else if (d.moves.length === 0 && !d.error) {
            <p class="og-rb-text">As duplas já estão distribuídas pela pontuação de nível. Nada a mover.</p>
          } @else if (d.moves.length > 0) {
            <p class="og-rb-text">
              As duplas de maior pontuação ficam com as vagas diretas da principal; as demais jogam o qualify.
            </p>
            @for (group of groups(); track group.title) {
              @if (group.rows.length) {
                <div class="og-rb-group">{{ group.title }}</div>
                <ul class="og-rb-list">
                  @for (r of group.rows; track r.id) {
                    <li>
                      <span class="og-rb-name">{{ r.name }}</span>
                      <span class="og-rb-score">{{ r.scoreLabel }}</span>
                      @if (r.feeLine) {
                        <span class="og-rb-fee">{{ r.feeLine }}</span>
                      }
                    </li>
                  }
                </ul>
              }
            }
            <p class="og-rb-hint">O valor pago fica como está. Os atletas movidos são avisados.</p>
          }
          @if (d.error) {
            <p class="og-rb-error" role="alert">{{ d.error }}</p>
          }
          <div class="og-rb-actions">
            <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="closeDistribution()">Voltar</button>
            @if (d.moves.length > 0) {
              <button type="button" class="og-mini-btn og-mini-btn-primary" data-testid="apply-distribution" [disabled]="busy()" (click)="applyDistribution()">
                {{ busy() ? 'Aguarde…' : 'Aplicar' }}
              </button>
            }
          </div>
        </div>
      </div>
    }

    @if (swapFromInsc(); as from) {
      <div class="og-rb-backdrop" (click)="closeSwap()" (document:keydown.escape)="closeSwap()">
        <div class="og-rb-dialog" role="dialog" aria-modal="true" aria-label="Trocar de lado" (click)="$event.stopPropagation()">
          <div class="og-rb-title">Trocar {{ from.teamName }} com…</div>
          @if (candidates().length === 0) {
            <p class="og-rb-text">Não há dupla do outro lado para trocar.</p>
          } @else {
            <label class="og-rb-label" for="og-rb-swap">Dupla do outro lado</label>
            <select id="og-rb-swap" class="og-rb-select" data-testid="swap-target" [value]="swapToId() ?? ''" (change)="swapToId.set($any($event.target).value || null)">
              <option value="">Escolha a dupla</option>
              @for (c of candidates(); track c.id) {
                <option [value]="c.id">{{ c.name }} · {{ c.scoreLabel }}</option>
              }
            </select>
            @if (swapText(); as t) {
              <p class="og-rb-text">{{ t.message }}</p>
              @if (t.warning) {
                <p class="og-rb-warning" role="status" data-testid="swap-warning">{{ t.warning }}</p>
              }
            }
          }
          @if (swapError()) {
            <p class="og-rb-error" role="alert">{{ swapError() }}</p>
          }
          <div class="og-rb-actions">
            <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="closeSwap()">Voltar</button>
            <button type="button" class="og-mini-btn og-mini-btn-primary" data-testid="confirm-swap" [disabled]="busy() || !swapText()" (click)="confirmSwap()">
              {{ busy() ? 'Aguarde…' : 'Trocar' }}
            </button>
          </div>
        </div>
      </div>
    }
  `,
  styles: `
    .og-rb-backdrop {
      position: fixed;
      inset: 0;
      z-index: 60;
      display: grid;
      place-items: center;
      padding: 20px;
      background: rgba(7, 7, 8, 0.66);
      backdrop-filter: blur(4px);
    }
    .og-rb-dialog {
      width: min(480px, 100%);
      max-height: calc(100vh - 40px);
      overflow: auto;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      padding: 22px;
      box-shadow: 0 24px 64px rgba(0, 0, 0, 0.45);
      font-family: var(--nx-font-ui);
    }
    .og-rb-title {
      font-family: var(--nx-font-display);
      font-size: 17px;
      font-weight: 800;
      color: var(--nx-text);
    }
    .og-rb-text,
    .og-rb-hint {
      font-size: 13px;
      line-height: 1.55;
      color: var(--nx-text-mute);
      margin: 8px 0 0;
    }
    .og-rb-hint {
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-rb-group {
      margin: 14px 0 6px;
      font-size: 12px;
      font-weight: 700;
      color: var(--nx-text);
    }
    .og-rb-list {
      margin: 0;
      padding: 0;
      list-style: none;
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .og-rb-list li {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      gap: 4px 10px;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-rb-score {
      color: var(--nx-text-dim);
      font-size: 12px;
    }
    .og-rb-fee {
      flex-basis: 100%;
      font-size: 12px;
      color: var(--nx-pending);
    }
    .og-rb-label {
      display: block;
      margin: 16px 0 6px;
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text);
    }
    .og-rb-select {
      width: 100%;
      padding: 9px 11px;
      border: 1px solid var(--nx-line);
      border-radius: 8px;
      background: var(--nx-surface-1, var(--nx-surface-0));
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
    }
    .og-rb-warning {
      margin: 10px 0 0;
      padding: 8px 10px;
      border: 1px solid rgba(244, 197, 67, 0.28);
      border-radius: 8px;
      background: rgba(244, 197, 67, 0.1);
      color: var(--nx-pending);
      font-size: 12.5px;
      line-height: 1.45;
    }
    .og-rb-error {
      margin: 10px 0 0;
      font-size: 12.5px;
      color: var(--nx-live);
    }
    .og-rb-actions {
      display: flex;
      justify-content: flex-end;
      gap: 8px;
      margin-top: 20px;
    }
  `,
})
export class QualifyRebalanceComponent {
  readonly tournament = input<OrganizerTournament | null>(null);
  readonly categoryId = input('');
  /** Inscrições das DUAS categorias do vínculo (principal e qualify). */
  readonly inscriptions = input<readonly TournamentInscription[]>([]);
  readonly scores = input<ReadonlyMap<string, TeamLevelScore>>(new Map());
  /** Algo mudou de lado: a tela recarrega e mostra a mensagem. */
  readonly changed = output<string>();

  protected readonly link = computed(() => rebalanceLinkOf(this.tournament(), this.categoryId()));
  protected readonly busy = signal(false);

  protected readonly distribution = signal<{ loading: boolean; moves: DistributionMove[]; error: string | null } | null>(null);
  protected readonly groups = computed(() => {
    const d = this.distribution();
    const t = this.tournament();
    if (!d || !t) return [];
    const rows = distributionRows(d.moves, new Map(this.inscriptions().map((i) => [i.id, i])), t);
    return [
      { title: 'Sobem para a principal', rows: rows.up },
      { title: 'Descem para o qualify', rows: rows.down },
    ];
  });

  private readonly swapFromId = signal<string | null>(null);
  protected readonly swapToId = signal<string | null>(null);
  protected readonly swapError = signal<string | null>(null);
  protected readonly swapFromInsc = computed(() => this.inscriptions().find((i) => i.id === this.swapFromId()) ?? null);
  protected readonly candidates = computed(() => {
    const from = this.swapFromInsc();
    return from ? swapCandidates(from, this.inscriptions(), this.tournament(), this.scores()) : [];
  });
  protected readonly swapText = computed(() => {
    const from = this.swapFromInsc();
    const to = this.inscriptions().find((i) => i.id === this.swapToId());
    const t = this.tournament();
    if (!from || !to || !t) return null;
    return swapConfirm({
      from,
      to,
      fromScore: this.scores().get(from.id) ?? EMPTY_SCORE,
      toScore: this.scores().get(to.id) ?? EMPTY_SCORE,
      tournament: t,
    });
  });

  /** Chamado pela gaveta da dupla. */
  openSwap(inscriptionId: string): void {
    this.swapFromId.set(inscriptionId);
    this.swapToId.set(null);
    this.swapError.set(null);
  }

  protected closeSwap(): void {
    if (this.busy()) return;
    this.swapFromId.set(null);
  }

  protected async confirmSwap(): Promise<void> {
    const from = this.swapFromInsc();
    const toId = this.swapToId();
    if (!from || !toId || this.busy()) return;
    const toName = this.inscriptions().find((i) => i.id === toId)?.teamName ?? 'a outra dupla';
    this.busy.set(true);
    this.swapError.set(null);
    try {
      await swapQualifySides(from.id, toId);
      this.swapFromId.set(null);
      this.changed.emit(`${from.teamName} e ${toName} trocaram de lado.`);
    } catch (e) {
      this.swapError.set((e as Error).message || 'Não foi possível trocar as duplas.');
    } finally {
      this.busy.set(false);
    }
  }

  protected async openDistribution(): Promise<void> {
    const t = this.tournament();
    if (!t) return;
    this.distribution.set({ loading: true, moves: [], error: null });
    try {
      const preview = await distributeQualifyByLevel(t.id, this.categoryId());
      this.distribution.set({ loading: false, moves: preview.moves, error: null });
    } catch (e) {
      this.distribution.set({ loading: false, moves: [], error: (e as Error).message || 'Não foi possível calcular a distribuição.' });
    }
  }

  protected closeDistribution(): void {
    if (this.busy()) return;
    this.distribution.set(null);
  }

  protected async applyDistribution(): Promise<void> {
    const t = this.tournament();
    const d = this.distribution();
    if (!t || !d || d.moves.length === 0 || this.busy()) return;
    this.busy.set(true);
    try {
      await distributeQualifyByLevel(t.id, this.categoryId(), d.moves);
      this.distribution.set(null);
      const n = d.moves.length;
      this.changed.emit(`${n} ${n === 1 ? 'dupla mudou' : 'duplas mudaram'} de lado pela pontuação de nível.`);
    } catch (e) {
      this.distribution.set({ ...d, error: (e as Error).message || 'Não foi possível aplicar a distribuição.' });
    } finally {
      this.busy.set(false);
    }
  }
}
