import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { padLucky, type RaffleEntry } from '../data/raffle';
import { RaffleAvatarComponent } from './raffle-badges.component';

/** Participantes por número da sorte, em páginas (o pai carrega a próxima). */
@Component({
  selector: 'bo-raffle-entries-table',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RaffleAvatarComponent],
  template: `
    @if (entries().length === 0 && !loading()) {
      <p class="none">Ninguém entrou ainda.</p>
    } @else {
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th scope="col">Nº</th>
              <th scope="col">Atleta</th>
              <th scope="col" class="num">Chances</th>
              <th scope="col" class="num">Indicações</th>
              <th scope="col">Instagram</th>
            </tr>
          </thead>
          <tbody>
            @for (e of entries(); track e.uid) {
              <tr>
                <td class="mono">{{ lucky(e.luckyNumber) }}</td>
                <td>
                  <div class="who">
                    <bo-raffle-avatar [name]="e.displayName" [photoUrl]="e.photoUrl" />
                    <span>{{ e.displayName }}</span>
                  </div>
                </td>
                <td class="num">{{ e.tickets }}</td>
                <td class="num">{{ e.referralCount }}</td>
                <td class="mono dim">{{ e.instagramHandle ?? '—' }}</td>
              </tr>
            }
          </tbody>
        </table>
      </div>
    }
    <div class="foot">
      <span>{{ entries().length }} de {{ total() }} carregados</span>
      @if (hasMore()) {
        <button type="button" class="bo-mini-btn" [disabled]="loading()" (click)="loadMore.emit()">
          {{ loading() ? 'Carregando…' : 'Carregar mais' }}
        </button>
      }
    </div>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 10px; }
    .table-wrap { overflow-x: auto; margin: 0 -16px; }
    table { width: 100%; min-width: 560px; border-collapse: collapse; }
    th { text-align: left; padding: 8px 10px; font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    th:first-child, td:first-child { padding-left: 16px; }
    th:last-child, td:last-child { padding-right: 16px; }
    td { padding: 8px 10px; border-top: 1px solid var(--nx-line); font-size: 13px; vertical-align: middle; }
    .who { display: flex; align-items: center; gap: 10px; }
    .num { text-align: right; font-family: var(--nx-font-mono); }
    .mono { font-family: var(--nx-font-mono); }
    .dim { color: var(--nx-text-mute); }
    .none { margin: 0; font-size: 12.5px; color: var(--nx-text-dim); }
    .foot { display: flex; align-items: center; justify-content: space-between; gap: 10px; font-size: 12px; color: var(--nx-text-dim); }
  `,
})
export class RaffleEntriesTableComponent {
  readonly entries = input.required<RaffleEntry[]>();
  readonly total = input(0);
  readonly hasMore = input(false);
  readonly loading = input(false);
  readonly loadMore = output<void>();

  protected lucky(n: number): string {
    return padLucky(n);
  }
}
