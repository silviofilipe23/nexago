import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { ArenaTournament } from '../tournaments/tournament.model';
import { IconComponent, type PanelIconName } from '../ui/icon.component';
import type { ReviewRow } from './home.model';

interface Shortcut {
  icon: PanelIconName;
  label: string;
  routerLink: string;
}

const SHORTCUTS: readonly Shortcut[] = [
  { icon: 'calendar', label: 'Ver agenda', routerLink: '/painel/agenda' },
  { icon: 'star', label: 'Avaliações', routerLink: '/painel/avaliacoes' },
  { icon: 'tag', label: 'Nova promoção', routerLink: '/painel/promocoes/nova' },
  { icon: 'edit', label: 'Editar perfil', routerLink: '/painel/perfil' },
];

/** Coluna lateral do Início: torneios ativos, avaliações recentes e atalhos. Cada item é uma
 *  "caixa" mais clara dentro do card, como no layout de referência. */
@Component({
  selector: 'ar-home-side-cards',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, IconComponent],
  template: `
    <section class="card" aria-label="Torneios ativos">
      <div class="head">
        <h2>Torneios ativos</h2>
        <a routerLink="/painel/torneios" class="link">Ver todos</a>
      </div>
      @for (t of tournaments(); track t.id) {
        <div class="box row">
          <div class="round-icon accent"><ar-icon name="trophy" [size]="18" /></div>
          <div class="text">
            <span class="box-title">{{ t.name }}</span>
            <span class="box-sub">{{ t.sport }} · {{ t.dateLabel }}</span>
          </div>
          <div class="stats">
            <span class="stats-count">{{ t.enrolledCount }}/{{ t.capacity || '—' }}</span>
            <span class="stats-pct">{{ pctFull(t) }}% cheio</span>
          </div>
        </div>
      } @empty {
        <div class="box row">
          <div class="round-icon"><ar-icon name="trophy" [size]="18" /></div>
          <div class="text">
            <span class="box-title">Nenhum torneio ativo.</span>
            <span class="box-sub">Crie um evento para abrir inscrições na arena.</span>
          </div>
        </div>
      }
    </section>

    <section class="card" aria-label="Avaliações recentes">
      <div class="head">
        <h2>Avaliações recentes</h2>
        @if (reviewCount() > 0) {
          <span class="rating-pill">
            {{ averageLabel() }}
            <ar-icon name="star" [size]="11" [filled]="true" />
          </span>
        }
      </div>
      @for (rv of reviews(); track rv.id) {
        <article class="box review">
          <div class="review-head">
            <div class="review-who">
              <div class="avatar">{{ rv.initials }}</div>
              <div class="review-name-col">
                <span class="box-title">{{ rv.name }}</span>
                <span class="stars" [attr.aria-label]="rv.rating + ' de 5 estrelas'">
                  @for (i of starIndexes; track i) {
                    <ar-icon name="star" [size]="12" [filled]="i < rv.rating" [class.off]="i >= rv.rating" />
                  }
                </span>
              </div>
            </div>
            <span class="review-date">{{ rv.date }}</span>
          </div>
          <p class="review-text">{{ rv.text }}</p>
        </article>
      } @empty {
        <div class="box row">
          <div class="round-icon"><ar-icon name="star" [size]="18" /></div>
          <div class="text">
            <span class="box-title">Nenhuma avaliação ainda.</span>
            <span class="box-sub">As notas dos atletas depois de cada reserva aparecem aqui.</span>
          </div>
        </div>
      }
    </section>

    <section class="card" aria-label="Atalhos rápidos">
      <h2>Atalhos</h2>
      <div class="shortcuts">
        @for (s of shortcuts; track s.label) {
          <a [routerLink]="s.routerLink" class="shortcut">
            <ar-icon [name]="s.icon" [size]="16" />
            <span>{{ s.label }}</span>
          </a>
        }
      </div>
    </section>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: flex;
      flex-direction: column;
      gap: 16px;
      min-width: 0;
    }

    .card {
      display: flex;
      flex-direction: column;
      gap: 12px;
      padding: 16px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }

    .head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 16px;
      line-height: 22px;
      color: var(--nx-text);
    }

    .link {
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-orange-400);
      text-decoration: none;
    }

    .link:hover {
      text-decoration: underline;
    }

    .box {
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
    }

    .row {
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 16px;
    }

    .round-icon {
      flex: none;
      width: 40px;
      height: 40px;
      border-radius: 50%;
      background: var(--nx-surface-2);
      display: grid;
      place-items: center;
      color: var(--nx-text-dim);
    }

    .round-icon.accent {
      background: var(--nx-orange-tint);
      color: var(--nx-orange-500);
    }

    .text {
      flex: 1;
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }

    .box-title {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      line-height: 16px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .box-sub {
      font-size: 13px;
      line-height: 18px;
      color: var(--nx-text-dim);
    }

    .stats {
      flex: none;
      text-align: right;
      display: flex;
      flex-direction: column;
      gap: 2px;
    }

    .stats-count {
      font-family: var(--nx-font-mono);
      font-weight: 600;
      font-size: 13px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
    }

    .stats-pct {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      color: var(--nx-text-dim);
    }

    .rating-pill {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 4px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2);
      border: 1px solid var(--nx-orange-500);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-orange-400);
    }

    .rating-pill ar-icon {
      display: inline-flex;
      color: var(--nx-orange-500);
    }

    .review {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding: 12px;
    }

    .review-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    .review-who {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }

    .avatar {
      flex: none;
      width: 32px;
      height: 32px;
      border-radius: 50%;
      background: var(--nx-surface-2);
      border: 1px solid var(--nx-line);
      display: grid;
      place-items: center;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 11px;
      color: var(--nx-orange-400);
    }

    .review-name-col {
      display: flex;
      flex-direction: column;
      min-width: 0;
    }

    .stars {
      display: inline-flex;
      gap: 2px;
      color: var(--nx-orange-500);
    }

    .stars ar-icon {
      display: inline-flex;
    }

    .stars ar-icon.off {
      color: var(--nx-line-strong);
    }

    .review-date {
      flex: none;
      font-size: 13px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .review-text {
      margin: 0;
      font-size: 13px;
      line-height: 18px;
      color: var(--nx-text-mute);
      text-wrap: pretty;
    }

    .shortcuts {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 8px;
    }

    .shortcut {
      display: flex;
      align-items: center;
      gap: 8px;
      padding: 12px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
      color: var(--nx-orange-500);
      text-decoration: none;
      transition: background var(--nx-d-fast) ease-out;
    }

    .shortcut:hover {
      background: var(--nx-surface-2);
    }

    .shortcut ar-icon {
      display: inline-flex;
      flex: none;
    }

    .shortcut span {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      line-height: 16px;
      color: var(--nx-text);
    }

    @include ar.below(sm) {
      .review-head {
        flex-wrap: wrap;
      }

      .review-date {
        font-size: 12px;
      }
    }
  `,
})
export class HomeSideCardsComponent {
  readonly tournaments = input.required<ArenaTournament[]>();
  readonly reviews = input.required<ReviewRow[]>();
  readonly reviewCount = input.required<number>();
  readonly averageLabel = input.required<string>();

  protected readonly shortcuts = SHORTCUTS;
  protected readonly starIndexes = [0, 1, 2, 3, 4];

  protected pctFull(t: ArenaTournament): number {
    return t.capacity > 0 ? Math.round((t.enrolledCount / t.capacity) * 100) : 0;
  }
}
