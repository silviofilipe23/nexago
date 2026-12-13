import { ChangeDetectionStrategy, Component, computed, input, linkedSignal, output, signal } from '@angular/core';
import { athleteSportLabel, levelDisplayLabel } from '@nexago/levels';
import { CheckboxComponent, type CheckboxToggle } from '../../ui/checkbox.component';
import { IconComponent } from '../../ui/icon.component';
import {
  filterPicker,
  selectAll,
  toggleParticipant,
  unselectAll,
  type PickerAthlete,
} from '../data/raffle-participants';
import { RaffleAvatarComponent } from './raffle-badges.component';

/** Quantas linhas aparecem de cada vez (a base ativa passa de mil atletas). */
export const PICKER_PAGE = 150;

/**
 * Lista de atletas do sorteio `selected`: busca, filtro "só marcados", marcar/desmarcar os visíveis
 * e uma linha por atleta com checkbox. Só apresenta: quem chama carrega a base e guarda a escolha.
 */
@Component({
  selector: 'bo-raffle-athlete-picker',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [CheckboxComponent, IconComponent, RaffleAvatarComponent],
  template: `
    @if (error(); as message) {
      <div class="bo-alert" role="alert">
        <bo-icon name="alert" [size]="16" />
        <span>{{ message }}</span>
        <button type="button" class="bo-mini-btn push" (click)="retry.emit()">Tentar de novo</button>
      </div>
    }
    <div class="bar">
      <label class="search">
        <bo-icon name="search" [size]="14" />
        <input
          class="bo-input"
          type="search"
          placeholder="Buscar por nome, apelido ou e-mail"
          aria-label="Buscar atleta"
          [value]="term()"
          (input)="term.set(text($event))"
        />
      </label>
      <div class="seg" role="group" aria-label="Mostrar">
        <button type="button" [class.on]="!onlySelected()" [attr.aria-pressed]="!onlySelected()" (click)="onlySelected.set(false)">
          Todos <span class="n">{{ athletes().length }}</span>
        </button>
        <button type="button" [class.on]="onlySelected()" [attr.aria-pressed]="onlySelected()" (click)="onlySelected.set(true)">
          Escolhidos <span class="n">{{ selected().length }}</span>
        </button>
      </div>
    </div>

    <div class="actions">
      <span class="count" aria-live="polite">{{ countLine() }}</span>
      @if (!readonly()) {
        <button type="button" class="bo-mini-btn" [disabled]="visibleUnselected() === 0" (click)="markVisible()">
          {{ term().trim() ? 'Marcar os encontrados' : 'Marcar todos' }} ({{ visibleUnselected() }})
        </button>
        <button type="button" class="bo-mini-btn" [disabled]="visibleSelected() === 0" (click)="unmarkVisible()">
          {{ term().trim() ? 'Desmarcar os encontrados' : 'Desmarcar todos' }} ({{ visibleSelected() }})
        </button>
      }
    </div>

    @if (loading()) {
      <div class="loading" aria-hidden="true">
        @for (i of skeleton; track i) {
          <span class="sk"></span>
        }
      </div>
    } @else if (filtered().length === 0) {
      <p class="none">{{ emptyText() }}</p>
    } @else {
      <ul class="list" aria-label="Atletas">
        @for (a of shown(); track a.uid) {
          <li>
            <label class="row" [class.on]="isSelected(a.uid)" [class.disabled]="readonly()">
              <bo-checkbox
                [checked]="isSelected(a.uid)"
                [disabled]="readonly()"
                [ariaLabel]="'Escolher ' + a.name"
                (checkedChange)="toggle(a.uid, $event)"
              />
              <bo-raffle-avatar [name]="a.name" [photoUrl]="a.photoUrl" />
              <span class="who">
                <span class="name">{{ a.name }}</span>
                @if (a.detail) {
                  <span class="detail">{{ a.detail }}</span>
                }
              </span>
              @if (a.outsideBase) {
                <span class="tag warn" title="Não está mais entre os atletas ativos">fora da base ativa</span>
              } @else if (sportLine(a); as line) {
                <span class="tag">{{ line }}</span>
              }
            </label>
          </li>
        }
      </ul>
      @if (filtered().length > shown().length) {
        <button type="button" class="bo-mini-btn more" (click)="limit.set(limit() + page)">
          Mostrar mais ({{ filtered().length - shown().length }})
        </button>
      }
    }
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 12px; }
    .bar { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
    .search { position: relative; flex: 1 1 260px; display: flex; align-items: center; }
    .search bo-icon { position: absolute; left: 12px; color: var(--nx-text-dim); pointer-events: none; }
    .search .bo-input { width: 100%; padding-left: 34px; }
    .seg { display: inline-flex; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); overflow: hidden; }
    .seg button { display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; border: 0; background: transparent; color: var(--nx-text-mute); font: inherit; font-size: 12.5px; cursor: pointer; }
    .seg button + button { border-left: 1px solid var(--nx-line); }
    .seg button.on { background: var(--nx-surface-2); color: var(--nx-text); }
    .seg button:focus-visible { outline: 2px solid var(--nx-orange-500); outline-offset: -2px; }
    .n { font-family: var(--nx-font-mono); font-size: 11px; color: var(--nx-text-dim); }
    .actions { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
    .count { margin-right: auto; font-size: 12.5px; color: var(--nx-text-mute); }
    .list { list-style: none; margin: 0; padding: 0; max-height: 460px; overflow-y: auto; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); }
    .list li + li { border-top: 1px solid var(--nx-line); }
    .row { display: flex; align-items: center; gap: 12px; padding: 9px 12px; cursor: pointer; }
    .row:hover { background: var(--nx-surface-1); }
    .row.on { background: color-mix(in srgb, var(--nx-orange-500) 7%, transparent); }
    .row.disabled { cursor: default; }
    .who { display: flex; flex-direction: column; gap: 1px; min-width: 0; flex: 1; }
    .name { font-size: 13px; color: var(--nx-text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
    .detail { font-size: 11.5px; color: var(--nx-text-dim); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
    .tag { flex: none; font-family: var(--nx-font-mono); font-size: 10px; letter-spacing: 0.06em; text-transform: uppercase; color: var(--nx-text-dim); }
    .tag.warn { color: var(--nx-pending); }
    @media (max-width: 640px) { .tag { display: none; } }
    .none { margin: 0; padding: 18px 0; font-size: 12.5px; color: var(--nx-text-dim); text-align: center; }
    .more { align-self: center; }
    .loading { display: flex; flex-direction: column; gap: 8px; }
    .sk { height: 44px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); opacity: 0.6; }
    .push { margin-left: auto; flex: none; }
  `,
})
export class RaffleAthletePickerComponent {
  readonly athletes = input.required<readonly PickerAthlete[]>();
  readonly selected = input.required<readonly string[]>();
  readonly loading = input(false);
  readonly error = input('');
  readonly readonly = input(false);
  readonly selectedChange = output<string[]>();
  readonly retry = output<void>();

  protected readonly page = PICKER_PAGE;
  protected readonly skeleton = [0, 1, 2, 3, 4];
  protected readonly term = signal('');
  protected readonly onlySelected = signal(false);

  private readonly selectedSet = computed(() => new Set(this.selected()));
  protected readonly filtered = computed(() =>
    filterPicker(this.athletes(), this.term(), this.selectedSet(), this.onlySelected()),
  );
  /** Volta para a primeira página quando a busca ou o filtro mudam. */
  protected readonly limit = linkedSignal({
    source: () => [this.term(), this.onlySelected()] as const,
    computation: () => PICKER_PAGE,
  });
  protected readonly shown = computed(() => this.filtered().slice(0, this.limit()));
  protected readonly visibleSelected = computed(() => {
    const set = this.selectedSet();
    return this.filtered().filter((a) => set.has(a.uid)).length;
  });
  protected readonly visibleUnselected = computed(() => this.filtered().length - this.visibleSelected());
  protected readonly countLine = computed(() => {
    const n = this.selected().length;
    if (n === 0) return 'Nenhum atleta escolhido.';
    return `${n.toLocaleString('pt-BR')} ${n === 1 ? 'atleta escolhido' : 'atletas escolhidos'}.`;
  });
  protected readonly emptyText = computed(() => {
    if (this.onlySelected() && this.selected().length === 0) return 'Nenhum atleta escolhido ainda.';
    if (this.term().trim()) return 'Nenhum atleta encontrado com essa busca.';
    return 'Nenhum atleta ativo na base.';
  });

  protected isSelected(uid: string): boolean {
    return this.selectedSet().has(uid);
  }

  protected toggle(uid: string, event: CheckboxToggle): void {
    if (this.readonly()) return;
    this.selectedChange.emit(toggleParticipant(this.selected(), uid, event.checked));
  }

  protected markVisible(): void {
    this.selectedChange.emit(selectAll(this.selected(), this.filtered().map((a) => a.uid)));
  }

  protected unmarkVisible(): void {
    this.selectedChange.emit(unselectAll(this.selected(), this.filtered().map((a) => a.uid)));
  }

  protected sportLine(a: PickerAthlete): string {
    const sport = a.sportCode ? athleteSportLabel(a.sportCode) : '';
    const level = a.level ? levelDisplayLabel(a.level) : '';
    return [sport, level].filter(Boolean).join(' · ');
  }

  protected text(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }
}
