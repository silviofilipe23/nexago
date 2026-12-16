import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { AvatarComponent } from '../ui/avatar.component';
import { DrawerComponent } from '../ui/drawer.component';
import { PillComponent, type PillTone } from '../ui/pill.component';
import type { ClientBookingStatus, RankedClient } from './ranked-client.model';
import { formatBRL } from './ranking-format';

const BOOKING_STATUS_LABEL: Record<ClientBookingStatus, string> = {
  concluida: 'Concluída',
  no_show: 'No-show',
  cancelada: 'Cancelada',
  confirmada: 'Confirmada',
};

const BOOKING_STATUS_TONE: Record<ClientBookingStatus, PillTone> = {
  concluida: 'green',
  no_show: 'yellow',
  cancelada: 'red',
  confirmada: 'orange',
};

/** Gaveta do cliente no Ranking: números na arena e histórico de agendamentos. */
@Component({
  selector: 'ar-ranking-client-drawer',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [DrawerComponent, PillComponent, AvatarComponent],
  template: `
    @let c = client();
    <ar-drawer (close)="close.emit()" [ariaLabel]="'Cliente ' + c.name">
      <div class="drawer-head">
        <ar-avatar class="drawer-avatar" [name]="c.name" [photoUrl]="c.photoUrl" [size]="52" zoomable personRole="Cliente" [meta]="'Cliente desde ' + c.memberSinceLabel" />
        <div class="drawer-identity">
          <div class="drawer-name">{{ c.name }}</div>
          <div class="drawer-meta">Cliente desde {{ c.memberSinceLabel }} · {{ arenaName() }}</div>
        </div>
        <button type="button" class="drawer-close" (click)="close.emit()" aria-label="Fechar">×</button>
      </div>

      <div class="drawer-stats">
        <div class="stat">
          <div class="stat-label">Jogos concluídos</div>
          <div class="stat-value">{{ c.games }}</div>
        </div>
        <div class="stat">
          <div class="stat-label">Gasto total</div>
          <div class="stat-value">{{ formatBRL(c.spend) }}</div>
        </div>
        <div class="stat">
          <div class="stat-label">Comparecimento</div>
          <div class="stat-value">{{ c.attendance != null ? c.attendance + '%' : '—' }}</div>
        </div>
      </div>

      <div class="drawer-kicker">Histórico de agendamentos nesta arena</div>
      <div class="history-list">
        @for (h of c.history; track h.dateLabel + h.court + h.time) {
          <div class="history-row">
            <div class="history-date">{{ h.dateLabel }}</div>
            <div class="history-body">
              <div class="history-court">{{ h.court }}</div>
              <div class="history-time">{{ h.time }}</div>
            </div>
            <ar-pill [tone]="statusTone[h.status]">{{ statusLabel[h.status] }}</ar-pill>
            <div class="history-price">{{ h.price != null ? formatBRL(h.price) : '—' }}</div>
          </div>
        }
      </div>
    </ar-drawer>
  `,
  styles: `
    @use 'breakpoints' as ar;

    .drawer-head {
      display: flex;
      align-items: flex-start;
      gap: 14px;
      position: relative;
    }

    .drawer-head {
      @include ar.touch {
        --ranking-close: 40px;
      }
    }

    .drawer-identity {
      flex: 1;
      min-width: 0;
      padding-right: var(--ranking-close, 28px);
    }

    .drawer-name {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 18px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .drawer-meta {
      font-size: 12.5px;
      color: var(--nx-text-dim);
      margin-top: 4px;
    }

    .drawer-close {
      position: absolute;
      top: 0;
      right: 0;
      width: var(--ranking-close, 28px);
      height: var(--ranking-close, 28px);
      border-radius: 8px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text-mute);
      cursor: pointer;
      font-size: 16px;
      line-height: 1;
      display: grid;
      place-items: center;
    }

    .drawer-close:hover {
      color: var(--nx-text);
    }

    .drawer-stats {
      display: flex;
      margin-top: 20px;
      padding: 16px 0;
      border-top: 1px solid var(--nx-line);
      border-bottom: 1px solid var(--nx-line);
    }

    .stat {
      flex: 1;
      min-width: 0;
      overflow-wrap: anywhere;
    }

    .stat-label {
      font-family: var(--nx-font-mono);
      font-size: 8.5px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);

      @include ar.below(sm) {
        font-size: 10px;
        letter-spacing: 0.06em;
      }
    }

    .stat-value {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 19px;
      color: var(--nx-text);
      margin-top: 6px;
    }

    .drawer-kicker {
      font-family: var(--nx-font-mono);
      font-size: 9px;
      font-weight: 600;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      margin: 22px 0 4px;
    }

    .history-list {
      display: flex;
      flex-direction: column;
    }

    .history-row {
      display: grid;
      grid-template-columns: 40px minmax(0, 1fr) auto auto;
      gap: 12px;
      align-items: center;
      padding: 12px 0;
      border-bottom: 1px solid var(--nx-line);
    }

    .history-row:last-child {
      border-bottom: none;
    }

    .history-date {
      font-family: var(--nx-font-mono);
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }

    .history-court {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .history-time {
      font-size: 11px;
      color: var(--nx-text-dim);
      margin-top: 1px;
    }

    .history-price {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 12.5px;
      color: var(--nx-text);
      text-align: right;
    }
  `,
})
export class RankingClientDrawerComponent {
  readonly client = input.required<RankedClient>();
  readonly arenaName = input('');
  readonly close = output<void>();

  protected readonly formatBRL = formatBRL;
  protected readonly statusLabel = BOOKING_STATUS_LABEL;
  protected readonly statusTone = BOOKING_STATUS_TONE;
}
