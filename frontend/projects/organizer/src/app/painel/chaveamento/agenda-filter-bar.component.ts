import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../ui/icon.component';

export interface AgendaCategoryOption {
  id: string;
  name: string;
  tone: string;
  /** Partidas da categoria ainda sem horário. */
  pending: number;
}

/** Recorte da tela de agendamento: categoria, fase, busca por equipe/atleta e a
 *  equipe em foco. Só apresenta e emite — o estado mora na tela. */
@Component({
  selector: 'og-agenda-filter-bar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    @if (categories().length > 1) {
      <div class="chips" role="group" aria-label="Filtrar por categoria">
        <button type="button" class="og-chip" [class.active]="categoryId() === null" (click)="categoryChange.emit(null)">Todas</button>
        @for (c of categories(); track c.id) {
          <button type="button" class="og-chip" [class.active]="categoryId() === c.id" (click)="categoryChange.emit(c.id)">
            <i class="dot" [style.background]="c.tone"></i>
            {{ c.name }}
            @if (c.pending > 0) {
              <span class="conta" [attr.aria-label]="c.pending + ' sem horário'">{{ c.pending }}</span>
            }
          </button>
        }
      </div>
    }

    <div class="linha">
      <label class="busca">
        <og-icon name="search" [size]="14" />
        <input
          type="search"
          [placeholder]="'Buscar ' + searchTargets() + ' ou nº do jogo'"
          [attr.aria-label]="'Buscar ' + searchTargets() + ' ou número do jogo'"
          [value]="query()"
          (input)="queryChange.emit($any($event.target).value)"
        />
      </label>

      @if (rounds().length > 1) {
        <select class="fase" aria-label="Filtrar por fase" [value]="round() ?? ''" (change)="roundChange.emit($any($event.target).value || null)">
          <option value="">Todas as fases</option>
          @for (r of rounds(); track r) {
            <option [value]="r" [selected]="round() === r">{{ r }}</option>
          }
        </select>
      }

      @if (teamLabel(); as team) {
        <button type="button" class="foco" [attr.aria-label]="'Tirar o foco de ' + team" (click)="teamCleared.emit()">
          <span class="foco-nome">Jogos de {{ team }}</span>
          <og-icon name="close" [size]="12" />
        </button>
      }

      @if (active()) {
        <button type="button" class="og-ghost-btn limpar" (click)="cleared.emit()">Limpar filtros</button>
      }

      <span class="resumo">{{ summary() }}</span>
    </div>
  `,
  styles: `
    :host {
      display: flex;
      flex-direction: column;
      gap: 8px;
      flex: none;
    }
    .chips {
      display: flex;
      gap: 8px;
      /* Torneio com muitas categorias: rola de lado em vez de empilhar e comer a grade. */
      overflow-x: auto;
      scrollbar-width: none;
      padding-bottom: 1px;
    }
    .chips .og-chip {
      flex: none;
      gap: 7px;
    }
    .dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      flex: none;
    }
    .og-chip.active .dot {
      box-shadow: 0 0 0 1.5px var(--nx-text-on-orange);
    }
    .conta {
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      font-weight: 700;
      padding: 1px 6px;
      border-radius: 999px;
      background: var(--nx-surface-2);
      color: var(--nx-text-mute);
    }
    .og-chip.active .conta {
      background: rgba(10, 10, 10, 0.16);
      color: var(--nx-text-on-orange);
    }
    .linha {
      display: flex;
      align-items: center;
      flex-wrap: wrap;
      gap: 8px;
    }
    .busca {
      display: flex;
      align-items: center;
      gap: 8px;
      width: 280px;
      max-width: 100%;
      height: 36px;
      padding: 0 11px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      color: var(--nx-text-dim);
    }
    .busca:focus-within {
      border-color: var(--nx-line-strong);
    }
    .busca input {
      flex: 1;
      min-width: 0;
      border: none;
      outline: none;
      background: transparent;
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
    }
    .fase {
      height: 36px;
      max-width: 200px;
      padding: 0 10px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
      cursor: pointer;
    }
    .foco {
      display: inline-flex;
      align-items: center;
      gap: 7px;
      max-width: 260px;
      height: 32px;
      padding: 0 11px;
      border-radius: var(--nx-r-pill);
      border: 1px solid var(--nx-orange-500);
      background: var(--nx-orange-tint);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      cursor: pointer;
    }
    .foco-nome {
      min-width: 0;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .resumo {
      margin-left: auto;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }
    @media (max-width: 1023.98px) {
      .busca {
        flex: 1 1 220px;
        width: auto;
        height: 44px;
      }
      .fase {
        height: 44px;
      }
      .resumo {
        margin-left: 0;
        width: 100%;
      }
    }
  `,
})
export class OgAgendaFilterBarComponent {
  /** Vazio ou com uma só: a faixa de categorias não aparece. */
  readonly categories = input<readonly AgendaCategoryOption[]>([]);
  readonly categoryId = input<string | null>(null);
  readonly rounds = input<readonly string[]>([]);
  readonly round = input<string | null>(null);
  readonly query = input('');
  /** Quem dá pra buscar: categoria sem equipe inscrita (Rei/Rainha da Praia) só tem atleta. */
  readonly searchTargets = input('equipe, atleta');
  /** Nome da equipe em foco; nulo sem foco. */
  readonly teamLabel = input<string | null>(null);
  /** Há filtro além da categoria — mostra o "Limpar filtros". */
  readonly active = input(false);
  /** "18 de 42 partidas com horário". */
  readonly summary = input('');

  readonly categoryChange = output<string | null>();
  readonly roundChange = output<string | null>();
  readonly queryChange = output<string>();
  readonly teamCleared = output<void>();
  readonly cleared = output<void>();
}
