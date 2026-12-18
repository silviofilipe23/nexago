import { ChangeDetectionStrategy, Component, effect, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { listMyLadders } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { LADDER_STATUS_LABEL, formatDayKey, ladderSportLabel, type LadderStatus, type LadderSummary } from './escada.model';

const STATUS_ORDER: Record<LadderStatus, number> = { running: 0, draft: 1, closed: 2, cancelled: 3 };

/** Rankings Escada do organizador. Fica fora de "Meus eventos" porque aquela lista é de
 *  torneios e ligas (outra coleção, outro card); lá há um atalho para cá. */
@Component({
  selector: 'og-escadas-list',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgPillComponent],
  template: `
    <og-page-header title="Rankings Escada" subtitle="Lista única, grupos de 4 e sobe e desce a cada rodada">
      <a class="og-mini-btn og-mini-btn-primary" routerLink="/painel/nova-escada"><og-icon name="plus" [size]="14" />Criar ranking</a>
    </og-page-header>

    <div class="og-content">
      <og-card pad="0">
        <div class="og-table-head">
          <span style="flex:1">Ranking</span>
          <span style="width:120px">Esporte</span>
          <span style="width:150px">Situação</span>
          <span style="width:170px">Rodada</span>
        </div>
        <div class="og-table-body">
          @if (loading()) {
            @for (i of [1, 2, 3]; track i) {
              <div class="og-row"><div class="og-skeleton-line" style="width:100%"></div></div>
            }
          } @else if (error(); as msg) {
            <p class="og-empty">{{ msg }}</p>
          } @else {
            @for (l of ladders(); track l.id) {
              <a class="og-row og-escadas-row" [routerLink]="['/painel/escadas', l.id]">
                <span style="flex:1" class="og-escadas-name">{{ l.name }}</span>
                <span style="width:120px" class="og-escadas-meta">{{ sportLabel(l.sport) }}</span>
                <span style="width:150px"><og-pill [tone]="l.status === 'running' ? 'green' : l.status === 'draft' ? 'yellow' : 'dim'">{{ statusLabel[l.status] }}</og-pill></span>
                <span style="width:170px" class="og-escadas-meta">{{ roundLabel(l) }}</span>
              </a>
            } @empty {
              <p class="og-empty">
                Você ainda não tem Ranking Escada.
                <a routerLink="/painel/nova-escada">Criar o primeiro</a>
              </p>
            }
          }
        </div>
      </og-card>
    </div>
  `,
  styles: `
    .og-escadas-row {
      color: inherit;
      text-decoration: none;
      cursor: pointer;
    }
    .og-escadas-row:hover .og-escadas-name {
      color: var(--nx-orange-500);
    }
    .og-escadas-name {
      font-family: var(--nx-font-ui);
      font-size: 14px;
      font-weight: 600;
      color: var(--nx-text);
    }
    .og-escadas-meta {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
  `,
})
export class EscadasListComponent {
  private readonly auth = inject(AuthService);

  protected readonly statusLabel = LADDER_STATUS_LABEL;
  protected readonly ladders = signal<LadderSummary[]>([]);
  protected readonly loading = signal(true);
  protected readonly error = signal<string | null>(null);

  constructor() {
    effect(() => {
      const uid = this.auth.user()?.uid;
      if (!uid) return;
      void this.load(uid);
    });
  }

  protected sportLabel(code: string): string {
    return ladderSportLabel(code);
  }

  protected roundLabel(l: LadderSummary): string {
    return l.currentRound > 0 ? `Rodada ${l.currentRound}` : `Começa ${formatDayKey(l.firstRoundStartsOn)}`;
  }

  private async load(uid: string): Promise<void> {
    this.loading.set(true);
    this.error.set(null);
    try {
      const list = await listMyLadders(uid);
      this.ladders.set(
        [...list].sort((a, b) => STATUS_ORDER[a.status] - STATUS_ORDER[b.status] || a.name.localeCompare(b.name, 'pt-BR')),
      );
    } catch (e) {
      this.error.set(friendlyLadderError(e, 'Não foi possível carregar seus rankings.'));
    } finally {
      this.loading.set(false);
    }
  }
}
