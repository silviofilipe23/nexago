import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { initialsOf } from '../data/mock-data';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgIconComponent } from '../ui/icon.component';
import type { KobBestPlaceCard, KobDriftRow, KobQualifiedRow } from './kob-fases-text';
import { KOB_BUTTON_STYLES, KOB_CARD_STYLES } from './kob-fases.styles';

export type KobPhotos = ReadonlyMap<string, string | null>;

/** A vaga que sobra depois das diretas, comparada por jogo entre os grupos. */
@Component({
  selector: 'og-kob-vaga-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, OgIconComponent],
  template: `
    <section class="card" [attr.aria-label]="card().title">
      <div class="intro">
        <h3>{{ card().title }}</h3>
        <p class="sub">{{ card().description }}</p>
      </div>
      <ol>
        @for (row of card().rows; track row.id) {
          <li class="person">
            <og-avatar [initials]="initialsOf(row.name)" [photoUrl]="photos().get(row.id) ?? null" [size]="34" />
            <span class="person-text">
              <span class="person-name">{{ row.name }}</span>
              <span class="person-note" [class.win]="row.isIn">
                @if (row.isIn) { <og-icon name="check" [size]="13" /> }
                {{ row.note }}
              </span>
            </span>
            <span class="person-stats"><strong>{{ row.percent }}</strong><span>{{ row.detail }}</span></span>
          </li>
        } @empty {
          <li class="person"><span class="sub">Nenhum jogo encerrado para comparar ainda.</span></li>
        }
      </ol>
      <p class="sub foot">Muda a cada placar encerrado. Jogo ao vivo ainda não conta.</p>
    </section>
  `,
  styles: [KOB_CARD_STYLES, `.intro { display: grid; gap: 4px; padding: 16px 20px 14px; } .foot { padding: 12px 20px; border-top: 1px solid var(--nx-line); }`],
})
export class KobVagaCardComponent {
  readonly card = input.required<KobBestPlaceCard>();
  readonly photos = input.required<KobPhotos>();
  protected readonly initialsOf = initialsOf;
}

/** Quem passa e por quê, na ordem em que entram na segunda fase. */
@Component({
  selector: 'og-kob-classificados-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, OgIconComponent],
  template: `
    <section class="card" aria-label="Quem passa e por quê">
      <div class="intro">
        <h2>Quem passa e por quê</h2>
        <p class="sub">{{ lead() }}</p>
      </div>
      <ol>
        @for (row of rows(); track row.id) {
          <li class="person">
            <span class="position">{{ row.position }}</span>
            <og-avatar [initials]="initialsOf(row.name)" [photoUrl]="photos().get(row.id) ?? null" [size]="36" />
            <span class="person-text">
              <span class="person-name">{{ row.name }}</span>
              <span class="person-note">{{ row.reason }}</span>
            </span>
            @if (row.needsOrder) {
              <span class="pill warn"><og-icon name="alert" [size]="12" />Confirmar ordem</span>
            }
            <span class="person-stats"><strong>{{ row.percent }}</strong><span>{{ row.detail }}</span></span>
          </li>
        }
      </ol>
    </section>
  `,
  styles: [
    KOB_CARD_STYLES,
    `.intro { display: grid; gap: 4px; padding: 18px 20px 14px; } .position { flex: none; width: 22px; font-family: var(--nx-font-mono); font-weight: 600; font-size: 18px; color: var(--nx-text-mute); }`,
  ],
})
export class KobClassificadosCardComponent {
  readonly rows = input.required<readonly KobQualifiedRow[]>();
  readonly lead = input.required<string>();
  readonly photos = input.required<KobPhotos>();
  protected readonly initialsOf = initialsOf;
}

/** A tabela mudou depois que a fase seguinte foi montada: quem entraria, quem sairia. */
@Component({
  selector: 'og-kob-mudanca-alerta',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, OgIconComponent],
  template: `
    <section class="card alert" role="status" [attr.data-warning]="warning()">
      <div class="title"><og-icon name="alert" [size]="20" /><h2>{{ title() }}</h2></div>
      @if (added().length > 0 || removed().length > 0) {
        <div class="sides">
          @for (side of sides(); track side.label) {
            <div class="side">
              <p class="side-label" [class.out]="side.isOut"><og-icon [name]="side.isOut ? 'close' : 'plus'" [size]="13" />{{ side.label }}</p>
              <ul>
                @for (row of side.rows; track row.id) {
                  <li>
                    <og-avatar [initials]="initialsOf(row.name)" [photoUrl]="photos().get(row.id) ?? null" [size]="36" />
                    <span class="person-text"><span class="person-name">{{ row.name }}</span><span class="person-note">{{ row.where }}</span></span>
                    <span class="person-stats"><strong>{{ row.percent }}</strong><span>{{ row.balance }}</span></span>
                  </li>
                }
              </ul>
            </div>
          }
        </div>
      } @else {
        <p class="sub same">Passam as mesmas pessoas, em outra ordem. Isso muda quem joga com quem.</p>
      }
      <div class="foot">
        <p class="sub">{{ text() }}</p>
        @if (actionLabel(); as label) {
          <button type="button" class="btn primary" [attr.aria-disabled]="busyLabel() !== null ? true : null" (click)="busyLabel() === null && act.emit()">{{ busyLabel() ?? label }}</button>
        }
      </div>
    </section>
  `,
  styles: [
    KOB_CARD_STYLES,
    KOB_BUTTON_STYLES,
    `
      .alert { padding: 22px; border-color: color-mix(in srgb, var(--nx-orange-500) 50%, transparent); }
      .title { display: flex; align-items: flex-start; gap: 10px; }
      .title og-icon { margin-top: 1px; color: var(--nx-orange-500); }
      .sides { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 280px), 1fr)); gap: 12px; margin-top: 16px; }
      .side { min-width: 0; padding: 14px 16px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); }
      .side-label { display: flex; align-items: center; gap: 6px; margin: 0 0 8px; font-family: var(--nx-font-display); font-weight: 600; font-size: 13px; color: var(--nx-win); }
      .side-label.out { color: var(--nx-live); }
      .side li { display: flex; align-items: center; gap: 12px; min-height: 48px; font-family: var(--nx-font-ui); }
      .same { margin-top: 10px; }
      .foot { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px 20px; margin-top: 16px; }
      .foot .sub { flex: 1 1 300px; }
    `,
  ],
})
export class KobMudancaAlertaComponent {
  readonly warning = input.required<'kob-stage2-drift' | 'kob-final-drift'>();
  readonly title = input.required<string>();
  readonly text = input.required<string>();
  readonly added = input.required<readonly KobDriftRow[]>();
  readonly removed = input.required<readonly KobDriftRow[]>();
  readonly photos = input.required<KobPhotos>();
  /** `null` = só informa: a fase seguinte já começou. */
  readonly actionLabel = input<string | null>(null);
  readonly busyLabel = input<string | null>(null);
  readonly act = output<void>();
  protected readonly initialsOf = initialsOf;

  protected sides(): { label: string; isOut: boolean; rows: readonly KobDriftRow[] }[] {
    return [
      { label: 'Entraria', isOut: false, rows: this.added() },
      { label: 'Sairia', isOut: true, rows: this.removed() },
    ];
  }
}

export interface KobFinalSide {
  players: { id: string; name: string; role: string }[];
  /** Pontos do lado, set a set. */
  scores: number[];
  won: boolean;
}

/** A final montada: cada finalista com quem escolheu, e o placar quando houver. */
@Component({
  selector: 'og-kob-final-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, RouterLink],
  template: `
    <section class="card" aria-label="Final">
      <div class="top">
        <h2>Final</h2>
        <span class="meta">{{ meta() }}</span>
        @if (isLive()) {
          <span class="pill live"><span class="dot" aria-hidden="true"></span>Ao vivo</span>
        }
        @if (scoreLink(); as link) {
          <a class="btn score-link" [routerLink]="link">{{ isDone() ? 'Placar' : 'Lançar placar' }}</a>
        }
      </div>
      <div class="match">
        @for (side of sides(); track $index; let first = $first) {
          @if (!first) { <span class="x" aria-hidden="true">×</span> }
          <div class="side" [class.lost]="isDone() && !side.won">
            <div class="players">
              @for (player of side.players; track player.id) {
                <div class="player">
                  <og-avatar [initials]="initialsOf(player.name)" [photoUrl]="photos().get(player.id) ?? null" [size]="42" />
                  <span class="person-text"><span class="person-name" [title]="player.name">{{ player.name }}</span><span class="person-note">{{ player.role }}</span></span>
                </div>
              }
            </div>
            <div class="result">
              @if (side.scores.length > 0) {
                <span class="score" [class.many]="side.scores.length > 1">{{ side.scores.join(' ') }}</span>
              }
              @if (side.won) { <span class="won">{{ isWalkover() ? 'Venceu por W.O.' : 'Venceu' }}</span> }
            </div>
          </div>
        }
      </div>
    </section>
  `,
  styles: [
    KOB_CARD_STYLES,
    KOB_BUTTON_STYLES,
    `
      .card { container-type: inline-size; padding: 24px 28px; border-radius: var(--nx-r-5); }
      .top { display: flex; flex-wrap: wrap; align-items: baseline; gap: 6px 12px; }
      .score-link { margin-left: auto; align-self: center; }
      .match { display: flex; flex-wrap: wrap; align-items: center; gap: 16px 24px; margin-top: 18px; }
      .side { flex: 1 1 300px; display: flex; align-items: center; justify-content: space-between; gap: 14px; min-width: 0; }
      .players { display: grid; gap: 10px; min-width: 0; }
      .player { display: flex; align-items: center; gap: 12px; min-width: 0; font-family: var(--nx-font-ui); }
      .x { font-size: 22px; color: var(--nx-text-dim); }
      .result { flex: none; text-align: right; }
      .score { display: block; font-family: var(--nx-font-mono); font-weight: 600; font-size: 60px; line-height: 1; letter-spacing: -0.04em; color: var(--nx-text); font-variant-numeric: tabular-nums; }
      .score.many { font-size: 30px; }
      .player .person-name { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; }
      .won { font-family: var(--nx-font-ui); font-size: 13px; font-weight: 600; color: var(--nx-win); }
      .lost .person-name, .lost .score { color: var(--nx-text-mute); }
      @container (max-width: 860px) { .match { column-gap: 18px; } .score { font-size: 44px; } }
      @media (max-width: 560px) { .card { padding: 18px; } .x { display: none; } .score { font-size: 40px; } }
    `,
  ],
})
export class KobFinalCardComponent {
  readonly sides = input.required<readonly KobFinalSide[]>();
  readonly meta = input.required<string>();
  readonly isLive = input(false);
  readonly isDone = input(false);
  readonly isWalkover = input(false);
  readonly photos = input.required<KobPhotos>();
  /** Rota do placar da final; `null` = sem atalho. */
  readonly scoreLink = input<readonly string[] | null>(null);
  protected readonly initialsOf = initialsOf;
}
