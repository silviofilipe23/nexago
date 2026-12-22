import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { OgIconComponent } from '../ui/icon.component';
import type { KobTableRowView, KobTableView } from './kob-fases';
import { percentText, plural, signedText } from './kob-fases-format';
import type { KobGameRow, KobNote } from './kob-fases-text';
import { KOB_CARD_STYLES } from './kob-fases.styles';
import { KobJogosListaComponent } from './kob-jogos-lista.component';

const COLUMNS = [
  { label: '#', title: 'Posição', css: 'col-place' },
  { label: 'Atleta', title: 'Atleta', css: 'col-name' },
  { label: 'J', title: 'Jogos', css: 'col-count' },
  { label: 'V', title: 'Vitórias', css: 'col-count' },
  { label: 'D', title: 'Derrotas', css: 'col-count' },
  { label: 'Pts', title: 'Pontos de classificação', css: 'col-points' },
  { label: 'PM', title: 'Pontos marcados', css: 'col-scored' },
  { label: 'PS', title: 'Pontos sofridos', css: 'col-conceded' },
  { label: 'Saldo', title: 'Saldo de pontos', css: 'col-balance' },
  { label: 'Aprov.', title: 'Aproveitamento', css: 'col-percent' },
] as const;

/** Tabela individual de um grupo, com a linha de corte no lugar, e os jogos dele. */
@Component({
  selector: 'og-kob-grupo-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, KobJogosListaComponent],
  template: `
    <section class="card" [attr.aria-label]="title()">
      <div class="head">
        <div class="head-text">
          <h3>{{ title() }}</h3>
          <span class="meta">{{ meta() }}</span>
        </div>
        <span class="pill" [class.win]="status().tone === 'win'" [class.live]="status().tone === 'live'" [class.warn]="status().tone === 'warn'">
          @switch (status().tone) {
            @case ('live') { <span class="dot" aria-hidden="true"></span> }
            @case ('win') { <og-icon name="check" [size]="12" /> }
            @case ('warn') { <og-icon name="alert" [size]="12" /> }
          }
          {{ status().label }}
        </span>
      </div>
      <div class="body" [class.wide]="wide()">
        <div class="scroll" tabindex="0" role="region" [attr.aria-label]="'Tabela, ' + title()">
          <table>
            <thead>
              <tr>
                @for (column of columns; track column.label) {
                  <th scope="col" [class]="column.css" [title]="column.title"><span aria-hidden="true">{{ column.label }}</span><span class="sr">{{ column.title }}</span></th>
                }
              </tr>
            </thead>
            <tbody>
              @for (row of table().rows; track row.teamId) {
                <tr [class.in]="row.qualifying && !row.tied" [attr.data-athlete]="row.teamId">
                  <td><span class="place">{{ row.place }}</span></td>
                  <th scope="row">
                    <span class="name" [title]="row.name">{{ row.name }}</span>
                    @if (notes().get(row.teamId); as note) {
                      <span class="note" [class.win]="note.tone === 'win'" [class.warn]="note.tone === 'warn'">
                        @if (note.tone === 'win') { <og-icon name="check" [size]="12" /> }
                        @if (note.tone === 'warn') { <og-icon name="alert" [size]="12" /> }
                        {{ note.text }}
                      </span>
                    }
                  </th>
                  <td>{{ row.played }}</td>
                  <td class="strong">{{ row.wins }}</td>
                  <td>{{ row.losses }}</td>
                  <td class="strong">{{ row.points }}</td>
                  <td class="col-scored">{{ row.scored }}</td>
                  <td class="col-conceded">{{ row.conceded }}</td>
                  <td class="col-balance" [class.strong]="row.balance >= 0">{{ signed(row.balance) }}</td>
                  <td class="strong col-percent">{{ percent(row) }}</td>
                </tr>
                @if (table().cutAfter === row.place) {
                  <tr class="cut"><td colspan="7"><span><i aria-hidden="true"></i>{{ cutLabel() }}<i aria-hidden="true"></i></span></td></tr>
                }
              }
            </tbody>
          </table>
        </div>
        <div class="games">
          <p class="band">Jogos por rodada</p>
          <og-kob-jogos-lista [games]="games()" [categoryLink]="categoryLink()" />
        </div>
      </div>
    </section>
  `,
  styles: [
    KOB_CARD_STYLES,
    `
      .body.wide { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 480px), 1fr)); align-items: start; }
      .scroll { position: relative; container-type: inline-size; overflow-x: auto; min-width: 0; }
      .scroll:focus-visible { outline-offset: -2px; }
      .games { min-width: 0; }
      /* Largura fixa nas colunas de número: elas ficam sempre à vista e no prumo, e quem cede é o nome. */
      table { width: 100%; min-width: 300px; table-layout: fixed; border-collapse: collapse; font-size: 13px; }
      .col-place { width: 56px; }
      .col-count { width: 26px; }
      .col-points, .col-scored, .col-conceded { width: 38px; }
      .col-balance { width: 54px; }
      .col-percent { width: 76px; }
      thead th { padding: 10px 6px; text-align: right; font-family: var(--nx-font-mono); font-size: 11px; font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase; color: var(--nx-text-dim); border-bottom: 1px solid var(--nx-line); }
      thead th:nth-child(-n + 2) { text-align: left; }
      th, td { box-sizing: border-box; }
      tr > :first-child { padding-left: 20px; }
      tr > :last-child { padding-right: 20px; }
      tbody td { padding: 9px 6px; text-align: right; font-family: var(--nx-font-mono); font-weight: 500; font-variant-numeric: tabular-nums; color: var(--nx-text-mute); }
      tbody td:first-child { text-align: left; }
      tbody td.strong { font-weight: 600; color: var(--nx-text); }
      tbody th { padding: 9px 6px; text-align: left; font-family: var(--nx-font-display); font-weight: 600; font-size: 13.5px; color: var(--nx-text); }
      .name { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
      tbody tr + tr:not(.cut) > * { border-top: 1px solid var(--nx-line); }
      tbody tr.cut + tr:not(.cut) > * { border-top: 0; }
      tr.in { background: color-mix(in srgb, var(--nx-win) 5%, transparent); }
      .place { display: grid; place-items: center; width: 24px; height: 24px; border-radius: 7px; background: var(--nx-surface-1); color: var(--nx-text-mute); font-weight: 600; font-size: 12px; }
      tr.in .place { background: color-mix(in srgb, var(--nx-win) 18%, transparent); color: var(--nx-win); }
      .note { display: flex; align-items: center; gap: 5px; margin-top: 2px; font-family: var(--nx-font-ui); font-size: 11.5px; font-weight: 500; color: var(--nx-text-dim); }
      .note.win { color: var(--nx-win); }
      .note.warn { color: var(--nx-pending); }
      tr.cut td { padding: 0 20px; }
      /* A célula cobre só as colunas que nunca somem; o traço vai até a borda da tabela. */
      tr.cut span { display: flex; width: calc(100cqw - 40px); min-width: 260px; align-items: center; gap: 10px; height: 26px; font-size: 11px; font-weight: 600; letter-spacing: 0.04em; white-space: nowrap; }
      tr.cut i { flex: 1; border-top: 1px dashed var(--nx-text-dim); }
      /* Não cabe tudo: sai primeiro o que menos decide a posição, e a coluna sai inteira. */
      @container (max-width: 540px) { .col-conceded { display: none; } }
      @container (max-width: 510px) { .col-scored { display: none; } }
      @container (max-width: 430px) { .col-percent { display: none; } tr > .col-balance { width: 68px; padding-right: 20px; } }
      .band { margin: 0; padding: 9px 20px; background: var(--nx-surface-1); border-top: 1px solid var(--nx-line); border-bottom: 1px solid var(--nx-line); font-family: var(--nx-font-mono); font-size: 11px; font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase; color: var(--nx-text-dim); }
      .sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
    `,
  ],
})
export class KobGrupoCardComponent {
  readonly title = input.required<string>();
  readonly table = input.required<KobTableView>();
  readonly notes = input.required<ReadonlyMap<string, KobNote>>();
  readonly games = input.required<readonly KobGameRow[]>();
  readonly categoryLink = input.required<readonly string[]>();
  readonly cutLabel = input('linha de corte');
  /** Tabela e jogos lado a lado quando a fase é um grupo só. */
  readonly wide = input(false);

  protected readonly columns = COLUMNS;
  protected readonly percent = (row: KobTableRowView): string => percentText(row);
  protected readonly signed = (value: number): string => signedText(value);

  protected readonly meta = computed(() => {
    const [athletes, games] = [this.table().rows.length, this.games().length];
    return `${athletes} atletas · ${games} ${plural(games, 'jogo', 'jogos')}`;
  });

  protected readonly status = computed<{ label: string; tone: 'win' | 'live' | 'warn' | 'idle' }>(() => {
    const games = this.games();
    if (games.some((game) => game.isLive)) return { label: 'Ao vivo', tone: 'live' };
    if (this.table().rows.some((row) => row.tied)) return { label: 'Empate para confirmar', tone: 'warn' };
    if (this.table().complete) return { label: 'Encerrado', tone: 'win' };
    const left = games.filter((game) => game.winner === null).length;
    if (left === games.length) return { label: 'Nenhum jogo começou', tone: 'idle' };
    return { label: `${plural(left, 'Falta', 'Faltam')} ${left} ${plural(left, 'jogo', 'jogos')}`, tone: 'idle' };
  });
}
