import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { NgTemplateOutlet } from '@angular/common';
import { RouterLink } from '@angular/router';
import type { KobGameRow } from './kob-fases-text';

/** Jogos do rodízio, um por linha. Quem já tem elenco leva ao placar; vaga só informa. */
@Component({
  selector: 'og-kob-jogos-lista',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgTemplateOutlet, RouterLink],
  template: `
    <ol>
      @for (game of games(); track game.id) {
        <li>
          @if (game.canScore) {
            <a class="row" [routerLink]="scoreLink(game.id)">
              <ng-container [ngTemplateOutlet]="body" [ngTemplateOutletContext]="{ $implicit: game }" />
              <span class="sr">. Abrir placar</span>
            </a>
          } @else {
            <div class="row"><ng-container [ngTemplateOutlet]="body" [ngTemplateOutletContext]="{ $implicit: game }" /></div>
          }
        </li>
      }
    </ol>
    <ng-template #body let-game>
      <span class="round">{{ game.round }}</span>
      <span class="sides">
        <span class="names">
          <span [class.won]="game.winner === 'A'" [class.lost]="game.winner === 'B'">{{ game.sideA }}</span>
          <span class="x"> × </span>
          <span [class.won]="game.winner === 'B'" [class.lost]="game.winner === 'A'">{{ game.sideB }}</span>
        </span>
        @if (game.detail) {
          <span class="detail">{{ game.detail }}</span>
        }
      </span>
      @if (game.isLive) {
        <span class="live"><i aria-hidden="true"></i>Ao vivo</span>
      }
      @if (game.score) {
        <span class="score">{{ game.score }}</span>
      } @else if (game.when) {
        <span class="when">{{ game.when }}</span>
      }
    </ng-template>
  `,
  styles: `
    :host { display: block; min-width: 0; font-family: var(--nx-font-ui); }
    ol { margin: 0; padding: 0; list-style: none; }
    li + li { border-top: 1px solid var(--nx-line); }
    .row { position: relative; display: flex; flex-wrap: wrap; align-items: center; gap: 4px 12px; min-height: 48px; box-sizing: border-box; padding: 7px 20px; color: var(--nx-text); text-decoration: none; }
    a.row:hover { background: var(--nx-surface-1); }
    a.row:focus-visible { outline-offset: -2px; }
    .round { flex: none; width: 66px; font-size: 12px; color: var(--nx-text-dim); }
    .sides { flex: 1 1 180px; min-width: 0; }
    .names { display: block; overflow-wrap: anywhere; font-size: 13.5px; font-weight: 500; line-height: 1.4; }
    .won { font-weight: 600; }
    .lost { color: var(--nx-text-mute); }
    .x { color: var(--nx-text-dim); }
    .detail { display: block; font-size: 12px; line-height: 1.4; color: var(--nx-text-dim); }
    .score { font-family: var(--nx-font-mono); font-weight: 600; font-size: 14px; font-variant-numeric: tabular-nums; }
    .when { font-size: 12.5px; color: var(--nx-text-mute); font-variant-numeric: tabular-nums; }
    .live { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; font-weight: 600; color: var(--nx-live); }
    .live i { width: 7px; height: 7px; border-radius: 50%; background: var(--nx-live); }
    .sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
    @media (max-width: 560px) { .round { width: 100%; } }
  `,
})
export class KobJogosListaComponent {
  readonly games = input.required<readonly KobGameRow[]>();
  /** Caminho da categoria: `/painel/eventos/:id/categorias/:catId`. */
  readonly categoryLink = input.required<readonly string[]>();

  protected scoreLink(matchId: string): string[] {
    return [...this.categoryLink(), 'placar', matchId];
  }
}
