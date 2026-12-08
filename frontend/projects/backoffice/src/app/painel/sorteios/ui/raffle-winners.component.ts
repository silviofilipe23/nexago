import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { PillComponent, type PillTone } from '../../ui/pill.component';
import {
  WINNER_STATUS_LABELS,
  formatDateTime,
  padLucky,
  type Raffle,
  type RaffleEntry,
  type RaffleWinner,
  type WinnerStatus,
} from '../data/raffle';
import { winnersByPrize } from '../data/raffle-console';
import { RaffleAvatarComponent, RaffleThumbComponent } from './raffle-badges.component';

const WINNER_TONES: Record<WinnerStatus, PillTone> = { pending: 'yellow', delivered: 'green', disqualified: 'red' };

/** Ganhadores por prêmio (com a foto do prêmio) e suplentes; entregar e desclassificar sobem ao pai. */
@Component({
  selector: 'bo-raffle-winners',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PillComponent, RaffleAvatarComponent, RaffleThumbComponent],
  template: `
    @for (group of groups(); track group.prize.id) {
      <div class="prize">
        <div class="prize-head">
          <bo-raffle-thumb [url]="group.prize.imageUrl" [size]="40" />
          <div class="prize-text">
            <span class="prize-name">{{ group.prize.name }}</span>
            <span class="muted">
              {{ group.prize.quantity }} un.
              @if (group.prize.sponsorName) {
                · apoio {{ group.prize.sponsorName }}
              }
            </span>
          </div>
        </div>
        @for (w of group.winners; track w.slot) {
          <div class="winner" [class.out]="w.status === 'disqualified'">
            <bo-raffle-avatar [name]="w.publicName" [photoUrl]="w.photoUrl" />
            <div class="who">
              <span class="name">
                {{ contact(w)?.displayName ?? w.publicName }}
                <span class="lucky">· {{ lucky(w.luckyNumber) }}</span>
              </span>
              <span class="muted">{{ meta(w) }}</span>
              @if (w.reason) {
                <span class="reason">Motivo: {{ w.reason }}</span>
              }
            </div>
            @if (w.status === 'pending') {
              <div class="actions">
                <button type="button" class="bo-mini-btn" [disabled]="busy()" (click)="disqualify.emit(w)">Desclassificar</button>
                <button type="button" class="bo-mini-btn bo-mini-btn-primary" [disabled]="busy()" (click)="deliver.emit(w)">Entregue</button>
              </div>
            } @else {
              <bo-pill [tone]="tones[w.status]">{{ labels[w.status] }}</bo-pill>
            }
          </div>
        } @empty {
          <p class="muted none">Nenhum ganhador para este prêmio.</p>
        }
      </div>
    }

    @if (raffle().alternatesList.length > 0) {
      <div class="kicker">Suplentes, na ordem</div>
      @for (a of raffle().alternatesList; track a.uid; let i = $index) {
        <div class="alt" [class.used]="a.promoted">
          <bo-raffle-avatar [name]="a.publicName" [photoUrl]="a.photoUrl" />
          <span class="name">
            {{ contacts().get(a.uid)?.displayName ?? a.publicName }}
            <span class="lucky">· {{ lucky(a.luckyNumber) }}</span>
          </span>
          <span class="muted">{{ a.promoted ? 'promovido' : i + 1 + 'º suplente' }}</span>
        </div>
      }
    }
    <p class="muted foot">Desclassificar pede o motivo, fica no registro público e chama o próximo suplente, que recebe push.</p>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 12px; }
    .prize { display: flex; flex-direction: column; gap: 8px; padding: 12px; border-radius: var(--nx-r-3); border: 1px solid var(--nx-line); }
    .prize-head { display: flex; align-items: center; gap: 12px; }
    .prize-text { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
    .prize-name { font-family: var(--nx-font-display); font-weight: 700; font-size: 14px; }
    .winner, .alt { display: flex; align-items: center; gap: 12px; padding: 10px; border-radius: var(--nx-r-2); background: var(--nx-surface-1); }
    .winner.out, .alt.used { opacity: 0.6; }
    .who { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
    .name { flex: 1; font-family: var(--nx-font-display); font-weight: 600; font-size: 13.5px; color: var(--nx-text); }
    .lucky { font-family: var(--nx-font-mono); font-weight: 400; font-size: 12px; color: var(--nx-text-dim); }
    .muted { font-size: 12px; color: var(--nx-text-dim); }
    .reason { font-size: 12px; color: #ff9b94; }
    .actions { display: flex; gap: 6px; flex-wrap: wrap; justify-content: flex-end; }
    .none, .foot { margin: 0; }
    .kicker { margin-top: 6px; font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
  `,
})
export class RaffleWinnersComponent {
  readonly raffle = input.required<Raffle>();
  /** Entradas de ganhadores e suplentes (nome completo e Instagram para a entrega). */
  readonly contacts = input<ReadonlyMap<string, RaffleEntry>>(new Map());
  readonly busy = input(false);

  readonly deliver = output<RaffleWinner>();
  readonly disqualify = output<RaffleWinner>();

  protected readonly groups = computed(() => winnersByPrize(this.raffle()));
  protected readonly labels = WINNER_STATUS_LABELS;
  protected readonly tones = WINNER_TONES;

  protected contact(w: RaffleWinner): RaffleEntry | undefined {
    return this.contacts().get(w.uid);
  }

  protected lucky(n: number): string {
    return padLucky(n);
  }

  protected meta(w: RaffleWinner): string {
    const parts = [`${w.tickets} ${w.tickets === 1 ? 'chance' : 'chances'}`];
    const ig = this.contact(w)?.instagramHandle;
    if (ig) parts.push(ig);
    if (w.fromAlternate) parts.push('veio da suplência');
    if (w.resolvedAtMs !== null) parts.push(formatDateTime(w.resolvedAtMs));
    return parts.join(' · ');
  }
}
