import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { IconComponent } from '../../ui/icon.component';
import {
  ENTRY_MODES,
  ENTRY_MODE_DESCRIPTIONS,
  ENTRY_MODE_LABELS,
  EVERYONE_NOTICE,
  SELECTED_NOTICE,
  type EntryMode,
} from '../data/raffle';

/**
 * Modalidade de participação: inscrição (padrão), todo mundo ou atletas escolhidos. Só muda no
 * rascunho; depois de publicado fica só leitura, com o aviso.
 */
@Component({
  selector: 'bo-raffle-entry-mode-picker',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [IconComponent],
  template: `
    <div class="options" role="radiogroup" aria-label="Modalidade de participação">
      @for (m of modes; track m) {
        <label class="option" [class.on]="mode() === m" [class.disabled]="readonly()">
          <input
            type="radio"
            name="raffle-entry-mode"
            [value]="m"
            [checked]="mode() === m"
            [disabled]="readonly()"
            (change)="modeChange.emit(m)"
          />
          <span class="text">
            <span class="title">{{ labels[m] }}</span>
            <span class="desc">{{ descriptions[m] }}</span>
          </span>
        </label>
      }
    </div>
    @if (mode() === 'everyone') {
      <p class="notice"><bo-icon name="users" [size]="14" /><span>{{ everyoneNotice }}</span></p>
    } @else if (mode() === 'selected') {
      <p class="notice"><bo-icon name="check" [size]="14" /><span>{{ selectedNotice }}</span></p>
    }
    @if (strippedNote(); as note) {
      <p class="warn" role="status"><bo-icon name="alert" [size]="14" /><span>{{ note }}</span></p>
    }
    @if (readonly()) {
      <p class="lock"><bo-icon name="lock" [size]="13" /><span>A modalidade só muda enquanto o sorteio é rascunho.</span></p>
    }
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 10px; }
    .options { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; }
    @media (max-width: 860px) { .options { grid-template-columns: minmax(0, 1fr); } }
    .option { display: flex; align-items: flex-start; gap: 10px; padding: 12px; border-radius: var(--nx-r-3); border: 1px solid var(--nx-line); cursor: pointer; }
    .option.on { border-color: var(--nx-orange-500); background: var(--nx-surface-1); }
    .option.disabled { cursor: default; }
    .option.disabled:not(.on) { opacity: 0.55; }
    .option input { margin-top: 2px; accent-color: var(--nx-orange-500); }
    .option:focus-within { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
    .text { display: flex; flex-direction: column; gap: 3px; min-width: 0; }
    .title { font-family: var(--nx-font-display); font-weight: 700; font-size: 13.5px; color: var(--nx-text); }
    .desc { font-size: 12px; line-height: 1.45; color: var(--nx-text-dim); }
    .notice, .warn, .lock { display: flex; align-items: flex-start; gap: 8px; margin: 0; font-size: 12.5px; line-height: 1.5; }
    .notice { color: var(--nx-text-mute); }
    .warn { color: var(--nx-pending); }
    .lock { font-size: 11.5px; color: var(--nx-text-dim); }
    bo-icon { flex: none; margin-top: 2px; }
  `,
})
export class RaffleEntryModePickerComponent {
  readonly mode = input.required<EntryMode>();
  /** Publicado: a modalidade não muda mais. */
  readonly readonly = input(false);
  /** O que sai do payload ao salvar sem inscrição (vazio = nada). */
  readonly strippedNote = input('');
  readonly modeChange = output<EntryMode>();

  protected readonly modes = ENTRY_MODES;
  protected readonly labels = ENTRY_MODE_LABELS;
  protected readonly descriptions = ENTRY_MODE_DESCRIPTIONS;
  protected readonly everyoneNotice = EVERYONE_NOTICE;
  protected readonly selectedNotice = SELECTED_NOTICE;
}
