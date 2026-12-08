import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import type { RafflePrize } from './raffle.model';

/**
 * Os prêmios do sorteio, cada um com foto, nome, quantidade e apoiador. Um prêmio só vira um cartão
 * largo; vários viram a galeria. Sem foto, o cartão mostra um presente no lugar.
 */
@Component({
  selector: 'app-raffle-prizes',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ul class="rp-grid" [class.rp-grid--single]="single()" aria-label="Prêmios">
      @for (prize of prizes(); track prize.id) {
        <li class="rp-item">
          <div class="rp-photo">
            @if (prize.imageUrl; as src) {
              <img [src]="src" [alt]="prize.name" loading="lazy" />
            } @else {
              <svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="8" width="18" height="4" rx="1" /><path d="M12 8v13M19 12v7a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-7" /><path d="M7.5 8a2.5 2.5 0 0 1 0-5C11 3 12 8 12 8s1-5 4.5-5a2.5 2.5 0 0 1 0 5" /></svg>
            }
            @if (prize.quantity > 1) {
              <span class="rp-qty">×{{ prize.quantity }}</span>
            }
          </div>
          <div class="rp-text">
            <span class="rp-name">{{ prize.name }}</span>
            <span class="rp-meta">
              {{ prize.quantity === 1 ? '1 ganhador' : prize.quantity + ' ganhadores' }}
              @if (prize.sponsorName; as sponsor) {
                · {{ sponsor }}
              }
            </span>
          </div>
        </li>
      }
    </ul>
  `,
  styles: `
    :host {
      display: block;
    }
    .rp-grid {
      list-style: none;
      margin: 0;
      padding: 0;
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(160px, 1fr));
      gap: 12px;
    }
    .rp-grid--single {
      grid-template-columns: minmax(0, 360px);
    }
    .rp-item {
      display: flex;
      flex-direction: column;
      border-radius: var(--nx-r-3);
      overflow: hidden;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
    }
    .rp-photo {
      position: relative;
      aspect-ratio: 1 / 1;
      display: grid;
      place-items: center;
      background: var(--nx-surface-1);
      color: var(--nx-orange-500);
    }
    .rp-photo img {
      width: 100%;
      height: 100%;
      object-fit: cover;
    }
    .rp-qty {
      position: absolute;
      top: 8px;
      right: 8px;
      padding: 3px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 12px;
    }
    .rp-text {
      display: flex;
      flex-direction: column;
      gap: 3px;
      padding: 10px 12px 12px;
    }
    .rp-name {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 14px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }
    .rp-meta {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
  `,
})
export class RafflePrizesComponent {
  readonly prizes = input.required<readonly RafflePrize[]>();
  protected readonly single = computed(() => this.prizes().length === 1);
}
