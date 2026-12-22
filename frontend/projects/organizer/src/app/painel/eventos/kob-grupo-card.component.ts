import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import type { KobGroup } from '@nexago/king-of-beach';
import { isKobGroupSize, kobGroupGames } from '../data/kob-generation';
import { OgAvatarComponent } from '../ui/avatar.component';

/** Atleta com inscrição paga, na ordem de semeadura. */
export interface KobSeededAthlete {
  teamId: string;
  name: string;
  initials: string;
  photoUrl: string | null;
  seed: number;
}

/** Um grupo da montagem: os atletas (tocar escolhe quem vai mudar de grupo) e, com alguém de
 *  outro grupo escolhido, o botão que traz para cá. */
@Component({
  selector: 'og-kob-grupo-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent],
  template: `
    <article class="og-kgc" [class.wrong]="!isValid()" [attr.aria-label]="'Grupo ' + group().id">
      <header>
        <h3>Grupo {{ group().id }}</h3>
        <span class="og-kgc-count">{{ countLabel() }}</span>
      </header>
      <ul>
        @for (a of athletes(); track a.teamId) {
          <li>
            <button
              type="button"
              class="og-kgc-athlete"
              [class.selected]="a.teamId === selectedId()"
              [attr.data-athlete]="a.teamId"
              [attr.aria-pressed]="a.teamId === selectedId()"
              [attr.aria-label]="a.name + ', posição ' + a.seed + ' na semeadura'"
              [disabled]="disabled()"
              (click)="picked.emit(a.teamId)"
            >
              <span class="og-kgc-seed">{{ a.seed }}</span>
              <og-avatar [initials]="a.initials" [photoUrl]="a.photoUrl" [size]="28" />
              <span class="og-kgc-name">{{ a.name }}</span>
            </button>
          </li>
        }
      </ul>
      @if (dropName(); as name) {
        <div class="og-kgc-drop">
          <button type="button" [disabled]="disabled()" [attr.aria-label]="'Mover ' + name + ' para o Grupo ' + group().id" (click)="dropped.emit()">
            Mover {{ name }} para cá
          </button>
        </div>
      }
    </article>
  `,
  styles: `
    :host {
      display: block;
      min-width: 0;
    }
    .og-kgc {
      overflow: hidden;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
    }
    .og-kgc.wrong {
      border-color: var(--nx-live);
    }
    header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      padding: 14px 16px;
    }
    h3 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 15px;
      font-weight: 700;
      line-height: 1.3;
      letter-spacing: -0.01em;
    }
    .og-kgc-count {
      font-size: 12.5px;
      font-weight: 500;
      color: var(--nx-text-mute);
    }
    /* Vermelho puro em texto pequeno fica abaixo de AA: clareia sobre a superfície. */
    .wrong .og-kgc-count {
      color: color-mix(in srgb, var(--nx-live) 78%, var(--nx-text));
    }
    ul {
      display: grid;
      gap: 4px;
      margin: 0;
      padding: 0 8px 8px;
      list-style: none;
    }
    li {
      min-width: 0;
    }
    .og-kgc-athlete {
      display: flex;
      align-items: center;
      gap: 9px;
      width: 100%;
      min-height: 46px;
      padding: 0 10px;
      border: 1px solid transparent;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      color: var(--nx-text);
      text-align: left;
      cursor: pointer;
    }
    .og-kgc-athlete:hover:not(:disabled) {
      background: var(--nx-surface-2);
    }
    .og-kgc-athlete.selected {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    button:focus-visible {
      outline-offset: -2px;
    }
    .og-kgc-seed {
      flex: none;
      width: 20px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 700;
      color: var(--nx-text-mute);
    }
    og-avatar {
      flex: none;
    }
    .og-kgc-name {
      flex: 1;
      min-width: 0;
      overflow: hidden;
      font-family: var(--nx-font-ui);
      font-size: 13.5px;
      font-weight: 500;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-kgc-drop {
      padding: 0 8px 8px;
    }
    .og-kgc-drop button {
      width: 100%;
      min-height: 44px;
      padding: 6px 12px;
      border: 1px dashed var(--nx-orange-500);
      border-radius: var(--nx-r-2);
      background: var(--nx-orange-tint);
      color: var(--nx-orange-400);
      font-family: var(--nx-font-display);
      font-size: 13px;
      font-weight: 600;
      cursor: pointer;
    }
  `,
})
export class KobGrupoCardComponent {
  readonly group = input.required<KobGroup>();
  readonly athletes = input.required<readonly KobSeededAthlete[]>();
  readonly selectedId = input<string | null>(null);
  /** Primeiro nome de quem está escolhido em OUTRO grupo; `null` esconde o botão. */
  readonly dropName = input<string | null>(null);
  readonly disabled = input(false);

  readonly picked = output<string>();
  readonly dropped = output<void>();

  private readonly size = computed(() => this.group().teamIds.length);
  protected readonly isValid = computed(() => isKobGroupSize(this.size()));
  protected readonly countLabel = computed(() => {
    const size = this.size();
    const athletes = `${size} ${size === 1 ? 'atleta' : 'atletas'}`;
    return this.isValid() ? `${athletes} · ${kobGroupGames(size)} jogos` : `${athletes} · fora de 4 a 8`;
  });
}
