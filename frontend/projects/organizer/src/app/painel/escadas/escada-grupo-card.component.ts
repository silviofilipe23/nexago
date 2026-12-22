import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { initialsOf } from '../data/mock-data';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPillComponent } from '../ui/pill.component';
import { formatDateTime, gameScoreText, groupSituation, scheduleLine, type LadderGroup, type ReminderState } from './escada-rodada.model';

/** Card de um grupo no painel da rodada: situação, os atletas na ordem da lista (com quem marca
 *  o jogo em destaque) e, no rodapé, a data ou o placar. Clicar nos atletas abre a tela do
 *  grupo; o rodapé fica fora do link porque pode ter o botão que cobra a data. */
@Component({
  selector: 'og-escada-grupo-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgAvatarComponent, OgIconComponent, OgPillComponent],
  template: `
    @let g = group();
    <article class="og-gc">
      <a class="og-gc-link" [routerLink]="link()">
        <div class="og-gc-head">
          <span class="og-gc-title">Grupo {{ g.index }}</span>
          <span class="og-gc-count">{{ g.athletes.length }} atletas</span>
          <og-pill class="og-gc-status" [tone]="situation().tone">{{ situation().label }}</og-pill>
        </div>

        <ol class="og-gc-list">
          @for (a of g.athletes; track a.uid; let i = $index) {
            <li [class.wo]="isWalkover(a.uid)">
              <span class="og-gc-pos">{{ i + 1 }}</span>
              <og-avatar
                class="og-gc-avatar"
                [class.marks]="a.uid === g.responsibleId"
                [size]="32"
                [initials]="initials(a.name)"
                [photoUrl]="a.photoUrl"
              />
              <span class="og-gc-name">{{ a.name }}</span>
              @if (isWalkover(a.uid)) {
                <og-pill tone="red">W.O.</og-pill>
              }
              @if (a.uid === g.responsibleId) {
                <og-pill title="Responsável por marcar o jogo">Marca</og-pill>
              }
              @if (a.category) {
                <span class="og-tag" [attr.aria-label]="'Categoria ' + a.category">{{ a.category }}</span>
              }
            </li>
          }
        </ol>
      </a>

      <div class="og-gc-foot">
        <div class="og-gc-info">
          @if (schedule(); as line) {
            <span class="og-gc-line"><og-icon name="clock" [size]="14" />{{ line }}</span>
          }
          @if (scores().length > 0) {
            <span class="og-gc-scores">
              @for (s of scores(); track $index) {
                <span>{{ s }}</span>
              }
            </span>
          }
          @if (cooldown(); as c) {
            <span class="og-gc-sent">Lembrete enviado {{ when(c.sentAtMs) }}. O limite é de um a cada 24 horas.</span>
          }
        </div>
        @if (reminder().kind === 'available') {
          <button
            type="button"
            class="og-mini-btn og-gc-action"
            [disabled]="reminding()"
            [attr.aria-label]="'Cobrar a data do Grupo ' + g.index"
            (click)="remind.emit()"
          >
            {{ reminding() ? 'Enviando…' : 'Cobrar data' }}
          </button>
        } @else {
          <a class="og-gc-open" [routerLink]="link()" [attr.aria-label]="'Abrir o Grupo ' + g.index">Abrir grupo<og-icon name="chevron" [size]="14" /></a>
        }
      </div>
    </article>
  `,
  styles: `
    :host {
      display: block;
      min-width: 0;
    }
    .og-gc {
      height: 100%;
      display: flex;
      flex-direction: column;
      overflow: hidden;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
      transition: border-color var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-gc:hover {
      border-color: var(--nx-line-strong);
    }
    .og-gc-link {
      flex: 1;
      display: flex;
      flex-direction: column;
      color: inherit;
      text-decoration: none;
    }
    .og-gc-link:focus-visible,
    .og-gc-open:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: -2px;
    }
    .og-gc-head {
      display: flex;
      align-items: center;
      flex-wrap: wrap;
      gap: 4px 10px;
      padding: 16px 20px;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-gc-title {
      font-family: var(--nx-font-display);
      font-size: 16px;
      font-weight: 700;
      letter-spacing: -0.01em;
      color: var(--nx-text);
    }
    .og-gc-count {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-dim);
    }
    .og-gc-status {
      margin-left: auto;
    }
    .og-gc-list {
      flex: 1;
      margin: 0;
      padding: 0;
      list-style: none;
    }
    .og-gc-list li {
      display: flex;
      align-items: center;
      gap: 10px;
      min-height: 52px;
      padding: 0 20px;
    }
    .og-gc-list li + li {
      border-top: 1px solid var(--nx-line);
    }
    .og-gc-pos {
      flex: none;
      width: 14px;
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-gc-avatar {
      background: var(--nx-surface-2);
      border-color: var(--nx-line-strong);
      color: var(--nx-text-mute);
    }
    .og-gc-avatar.marks {
      background: var(--nx-orange-tint);
      border-color: var(--nx-orange-500);
      color: var(--nx-orange-500);
    }
    .og-gc-name {
      flex: 1;
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      font-family: var(--nx-font-ui);
      font-size: 14px;
      color: var(--nx-text);
    }
    .og-gc-list li.wo .og-gc-name {
      text-decoration: line-through;
      color: var(--nx-text-dim);
    }
    .og-gc-foot {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      min-height: 48px;
      padding: 10px 20px;
      border-top: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
    }
    .og-gc-info {
      display: grid;
      gap: 4px;
      min-width: 0;
      font-size: 12.5px;
      line-height: 1.4;
    }
    .og-gc-line {
      display: flex;
      align-items: center;
      gap: 7px;
      font-family: var(--nx-font-ui);
      color: var(--nx-text-mute);
    }
    .og-gc-line og-icon {
      flex: none;
      display: inline-flex;
      color: var(--nx-orange-500);
    }
    .og-gc-scores {
      display: flex;
      flex-wrap: wrap;
      gap: 2px 14px;
      font-family: var(--nx-font-mono);
      color: var(--nx-text);
    }
    .og-gc-sent {
      font-family: var(--nx-font-ui);
      color: var(--nx-text-dim);
    }
    .og-gc-action {
      flex: none;
    }
    .og-gc-open {
      flex: none;
      min-height: 32px;
      text-decoration: none;
      display: inline-flex;
      align-items: center;
      gap: 4px;
      font-family: var(--nx-font-display);
      font-size: 12.5px;
      font-weight: 600;
      color: var(--nx-text-mute);
    }
    .og-gc-open og-icon {
      display: inline-flex;
    }
    .og-gc-open:hover {
      color: var(--nx-orange-500);
    }
  `,
})
export class EscadaGrupoCardComponent {
  readonly ladderId = input.required<string>();
  readonly group = input.required<LadderGroup>();
  /** Se dá para cobrar a data de quem marca o jogo (`reminderState`). */
  readonly reminder = input<ReminderState>({ kind: 'none' });
  readonly reminding = input(false);
  readonly remind = output<void>();

  protected readonly link = computed(() => ['/painel/escadas', this.ladderId(), 'grupos', this.group().id]);
  protected readonly cooldown = computed(() => {
    const r = this.reminder();
    return r.kind === 'cooldown' ? r : null;
  });

  protected readonly situation = computed(() => groupSituation(this.group()));
  protected readonly schedule = computed(() => scheduleLine(this.group()));
  protected readonly scores = computed(() => {
    const g = this.group();
    return g.resultStatus === 'none' ? [] : g.games.map(gameScoreText);
  });

  protected isWalkover(uid: string): boolean {
    return uid in this.group().walkovers;
  }

  protected when(ms: number): string {
    return formatDateTime(ms);
  }

  protected initials(name: string): string {
    return initialsOf(name);
  }
}
