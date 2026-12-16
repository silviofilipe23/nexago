import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { AvatarComponent } from '../ui/avatar.component';
import { IconComponent } from '../ui/icon.component';
import type { RankedClient } from './ranked-client.model';
import { formatBRL } from './ranking-format';

interface PodiumSlot {
  rank: 1 | 2 | 3;
  client: RankedClient;
}

const PLACE_LABEL: Record<PodiumSlot['rank'], string> = { 1: 'Líder', 2: '2º lugar', 3: '3º lugar' };

/** Pódio "Top 3 clientes" do Ranking: 2º, 1º (em destaque) e 3º lado a lado, alinhados pela
 *  base. Abaixo de 720px empilha com o líder em cima. Clicar num card abre o cliente. */
@Component({
  selector: 'ar-ranking-podium',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [AvatarComponent, IconComponent],
  template: `
    <section class="card" aria-label="Pódio dos 3 melhores clientes">
      <div class="head">
        <div class="titles">
          <span class="kicker">Destaques da arena</span>
          <h2>Top 3 clientes</h2>
        </div>
        <span class="count">{{ total() }} {{ total() === 1 ? 'cliente rankeado' : 'clientes rankeados' }}</span>
      </div>

      <div class="podium" [style.--podium-cols]="slots().length">
        @for (slot of slots(); track slot.client.id) {
          <button type="button" class="place" [class]="'place-' + slot.rank" (click)="select.emit(slot.client.id)">
            <span class="place-head">
              <span class="rank-badge">
                @if (slot.rank === 1) {
                  <ar-icon name="trophy" [size]="13" [strokeWidth]="2" />
                }
                #{{ slot.rank }}
              </span>
              <span class="place-label">{{ placeLabel[slot.rank] }}</span>
            </span>
            <ar-avatar class="avatar" [name]="slot.client.name" [photoUrl]="slot.client.photoUrl" [size]="slot.rank === 1 ? 64 : 56" />
            <span class="identity">
              <span class="name">{{ slot.client.name }}</span>
              <span class="games">{{ slot.client.games }} {{ slot.client.games === 1 ? 'jogo realizado' : 'jogos realizados' }}</span>
            </span>
            <span class="spend-row">
              <span class="spend-label">Gasto total</span>
              <span class="spend">{{ formatBRL(slot.client.spend) }}</span>
            </span>
          </button>
        }
      </div>
    </section>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: block;
    }

    .card {
      display: flex;
      flex-direction: column;
      gap: 16px;
      padding: 24px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }

    .head {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .titles {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }

    .kicker,
    .count,
    .place-label,
    .spend-label {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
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
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-variant-numeric: tabular-nums;
    }

    .podium {
      display: grid;
      grid-template-columns: repeat(var(--podium-cols, 3), minmax(0, 1fr));
      gap: 16px;
      align-items: end;
      padding-top: 8px;
    }

    .place {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 12px;
      padding: 16px;
      text-align: center;
      font: inherit;
      color: inherit;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      cursor: pointer;
      transition:
        border-color var(--nx-d-fast) var(--nx-ease-out),
        transform var(--nx-d-fast) var(--nx-ease-out);
    }

    .place:hover {
      border-color: var(--nx-line-strong);
    }

    .place:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .place-1 {
      padding: 24px;
      background: var(--nx-surface-2);
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 4px rgba(255, 106, 26, 0.08);
    }

    .place-1:hover {
      border-color: var(--nx-orange-400);
    }

    .place-head {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    .rank-badge {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 3px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 700;
      line-height: 14px;
      color: var(--nx-text);
    }

    .place-1 .rank-badge {
      padding: 3px 10px;
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .rank-badge ar-icon {
      display: inline-flex;
    }

    .place-1 .place-label {
      color: var(--nx-orange-400);
    }

    .avatar {
      border: 1px solid var(--nx-line);
    }

    .place-1 .avatar {
      border: 2px solid var(--nx-orange-500);
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .identity {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
      max-width: 100%;
    }

    .name {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .place-1 .name {
      font-weight: 700;
      font-size: 22px;
      line-height: 28px;
    }

    .games {
      font-size: 13px;
      line-height: 18px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .spend-row {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
    }

    .spend {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-win);
      white-space: nowrap;
    }

    .place-1 .spend {
      font-weight: 700;
      font-size: 22px;
      line-height: 28px;
    }

    @include ar.below(sm) {
      .card {
        padding: 16px;
      }

      .podium {
        grid-template-columns: 1fr;
        gap: 10px;
      }

      .place-1 {
        order: -1;
        padding: 16px;
      }
    }
  `,
})
export class RankingPodiumComponent {
  /** Os três primeiros do ranking, em ordem (1º, 2º, 3º); pode vir com menos. */
  readonly top = input.required<readonly RankedClient[]>();
  readonly total = input(0);
  readonly select = output<string>();

  protected readonly formatBRL = formatBRL;
  protected readonly placeLabel = PLACE_LABEL;

  /** Ordem visual do pódio: 2º à esquerda, líder no meio, 3º à direita. */
  protected readonly slots = computed<PodiumSlot[]>(() => {
    const [first, second, third] = this.top();
    const slots: PodiumSlot[] = [];
    if (second) slots.push({ rank: 2, client: second });
    if (first) slots.push({ rank: 1, client: first });
    if (third) slots.push({ rank: 3, client: third });
    return slots;
  });
}
