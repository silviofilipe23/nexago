import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { IconComponent } from '../ui/icon.component';
import type { ReservationRow, ReservationStatus } from './home.model';

const STATUS_LABEL: Record<ReservationStatus, string> = {
  confirmada: 'Confirmada',
  pendente: 'Pendente',
  checkin: 'Check-in',
  aula: 'Aula',
};

/** Card "Reservas de hoje": cabeçalho com contador e link pra agenda, uma linha por horário. */
@Component({
  selector: 'ar-home-reservations-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, IconComponent],
  template: `
    <section class="card" aria-label="Reservas de hoje">
      <div class="head">
        <div class="title-row">
          <h2>Reservas de hoje</h2>
          <span class="count">{{ count() }}</span>
        </div>
        <a routerLink="/painel/agenda" class="link">Ver agenda</a>
      </div>

      @if (rows().length) {
        <ul class="list">
          @for (r of rows(); track r.id) {
            <li class="row">
              <div class="row-main">
                <span class="time">{{ r.time }}</span>
                <div class="text">
                  <span class="title">{{ r.court }} · {{ r.client }}</span>
                  <span class="sport">{{ r.sport }}</span>
                </div>
              </div>
              <span class="status" [class]="'tone-' + r.status">{{ statusLabel[r.status] }}</span>
            </li>
          }
        </ul>
      } @else {
        <div class="empty">
          <div class="empty-icon"><ar-icon name="calendar" [size]="18" /></div>
          <div class="empty-text">
            <span class="empty-title">Nenhuma reserva pra hoje.</span>
            <span class="empty-sub">Os horários reservados do dia aparecem aqui.</span>
          </div>
        </div>
      }
    </section>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: block;
      min-width: 0;
    }

    .card {
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      overflow: hidden;
    }

    .head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 16px 24px;
      border-bottom: 1px solid var(--nx-line);
    }

    .title-row {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }

    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      color: var(--nx-text);
    }

    .count {
      padding: 4px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-mute);
    }

    .link {
      flex: none;
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-orange-400);
      text-decoration: none;
    }

    .link:hover {
      text-decoration: underline;
    }

    .list {
      list-style: none;
      margin: 0;
      padding: 0;
    }

    .row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 16px 24px;
      transition: background var(--nx-d-fast) ease-out;
    }

    .row + .row {
      border-top: 1px solid var(--nx-line);
    }

    .row:hover {
      background: var(--nx-surface-1);
    }

    .row-main {
      display: flex;
      align-items: center;
      gap: 16px;
      min-width: 0;
    }

    .time {
      flex: none;
      padding: 4px 12px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-size: 14px;
      font-weight: 500;
      line-height: 20px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
    }

    .text {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }

    .title {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 16px;
      line-height: 22px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .sport {
      font-size: 13px;
      line-height: 18px;
      color: var(--nx-text-dim);
    }

    .status {
      flex: none;
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line-strong);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      white-space: nowrap;
      color: var(--nx-text-mute);
    }

    .status.tone-pendente {
      border-color: var(--nx-orange-500);
      color: var(--nx-orange-400);
    }

    .status.tone-confirmada {
      border-color: rgba(43, 209, 126, 0.55);
      color: var(--nx-win);
    }

    .status.tone-checkin {
      border-color: rgba(91, 155, 255, 0.55);
      color: #5b9bff;
    }

    .empty {
      display: flex;
      align-items: center;
      gap: 12px;
      margin: 16px 24px;
      padding: 16px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
    }

    .empty-icon {
      flex: none;
      width: 40px;
      height: 40px;
      border-radius: 50%;
      background: var(--nx-surface-0);
      display: grid;
      place-items: center;
      color: var(--nx-text-dim);
    }

    .empty-text {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }

    .empty-title {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      color: var(--nx-text);
    }

    .empty-sub {
      font-size: 13px;
      color: var(--nx-text-dim);
    }

    @include ar.below(sm) {
      .head,
      .row {
        padding-left: 16px;
        padding-right: 16px;
      }

      .empty {
        margin: 12px 16px;
      }

      .row-main {
        gap: 10px;
      }

      .time {
        padding: 4px 8px;
        font-size: 13px;
      }

      .title {
        font-size: 14px;
        line-height: 20px;
      }

      .status {
        padding: 3px 8px;
        letter-spacing: 0.06em;
      }
    }
  `,
})
export class HomeReservationsCardComponent {
  readonly rows = input.required<ReservationRow[]>();
  /** Aluguéis do dia (sem aula) — pode ser menor que o número de linhas. */
  readonly count = input.required<number>();

  protected readonly statusLabel = STATUS_LABEL;
}
