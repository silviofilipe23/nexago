import { kobStageTitle } from '@nexago/king-of-beach';
import { afterNextRender, ChangeDetectionStrategy, Component, computed, ElementRef, inject, Injector, input, linkedSignal, output } from '@angular/core';
import type { KobWordGender } from '../data/kob-words';
import { initialsOf } from '../data/mock-data';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgIconComponent } from '../ui/icon.component';
import { applyKobTieOrder, kobTieOrders, type KobStageView } from './kob-fases';
import { joinNames, nameIn, type KobNames } from './kob-fases-format';
import type { KobPhotos } from './kob-fases-cards.component';
import { kobImpossibleOrderText, kobTieView, type KobCutTarget } from './kob-corte-text';
import { kobMisplacedAthlete, type KobCut } from './kob-cut-order';
import { KobDialogFocusDirective } from './kob-dialog-focus.directive';
import { KOB_BUTTON_STYLES, KOB_DIALOG_STYLES } from './kob-fases.styles';

const hasSameAthletes = (a: readonly string[], b: readonly string[]): boolean => a.length === b.length && a.every((id) => b.includes(id));

function isSameCut(cut: KobCut, proposed: readonly string[], ties: readonly string[][]): boolean {
  return cut.proposed.join() === proposed.join() && cut.ties.length === ties.length && cut.ties.every((tie, i) => hasSameAthletes(tie, ties[i]!));
}

/** O empate que atravessa a linha de corte: o organizador ordena só quem está empatado e vê na
 *  hora quem entra. Devolve a lista inteira de quem passa, na ordem escolhida. */
@Component({
  selector: 'og-kob-corte-dialog',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, OgIconComponent, KobDialogFocusDirective],
  host: { '(document:keydown.escape)': 'close()' },
  template: `
    <div class="dialog" ogKobDialogFocus role="dialog" aria-modal="true" aria-labelledby="kob-corte-title">
      <div class="top">
        <h2 id="kob-corte-title">{{ ties().length === 1 ? views()[0]!.title : 'Confirme a ordem dos empates' }}</h2>
        <button type="button" class="close" aria-label="Fechar" [disabled]="busy()" (click)="close()"><og-icon name="close" [size]="18" /></button>
      </div>
      @for (tie of views(); track $index; let tieIndex = $index) {
        <section class="tie">
          @if (ties().length > 1) { <h3>{{ tie.title }}</h3> }
          <p class="lead">{{ tie.description }}</p>
          <p>{{ tie.hint }}</p>
          <ol>
            @for (row of tie.rows; track row.id; let i = $index; let first = $first; let last = $last) {
              <li [attr.data-athlete]="row.id">
                <div class="row">
                  <span class="position">{{ row.position }}</span>
                  <og-avatar [initials]="initialsOf(row.name)" [photoUrl]="photos().get(row.id) ?? null" [size]="34" />
                  <span class="who">
                    <span class="name">{{ row.name }}</span>
                    <span class="fate" [class.in]="row.isIn">
                      <og-icon [name]="row.isIn ? 'check' : 'close'" [size]="12" />{{ row.fate }}
                    </span>
                  </span>
                  <button type="button" data-move="up" [attr.aria-label]="'Subir ' + row.name" [attr.aria-disabled]="first || busy()" (click)="move(tieIndex, i, -1)">
                    <og-icon name="chevronUp" [size]="18" />
                  </button>
                  <button type="button" data-move="down" [attr.aria-label]="'Descer ' + row.name" [attr.aria-disabled]="last || busy()" (click)="move(tieIndex, i, 1)">
                    <og-icon name="chevronDown" [size]="18" />
                  </button>
                </div>
                @if (i + 1 === tie.cutAfter && !last) {
                  <div class="cut"><i aria-hidden="true"></i>linha de corte<i aria-hidden="true"></i></div>
                }
              </li>
            }
          </ol>
        </section>
      }
      <p class="tip">A lista começa pela ordem de semeadura. Se preferir, decida por sorteio na quadra e registre aqui.</p>
      <div role="status">
        @if (impossible(); as reason) {
          <p class="impossible" id="kob-corte-impossible"><og-icon name="alert" [size]="16" />{{ reason }}</p>
        }
      </div>
      @if (error(); as message) {
        <p class="error" role="alert"><og-icon name="alert" [size]="16" />{{ message }}</p>
      }
      <div class="foot">
        <p aria-live="polite" data-summary>{{ summary() }}</p>
        <div class="actions">
          <button type="button" class="btn" [disabled]="busy()" (click)="close()">Voltar</button>
          <button type="button" class="btn primary" data-confirm [attr.aria-disabled]="busy() || impossible() ? true : null" [attr.aria-describedby]="impossible() ? 'kob-corte-impossible' : null" (click)="confirm()">
            <og-icon name="check" [size]="16" />{{ busy() ? 'Gerando…' : target() === 'final' ? 'Confirmar ordem' : 'Confirmar ordem e gerar' }}
          </button>
        </div>
      </div>
    </div>
  `,
  styles: [
    KOB_DIALOG_STYLES,
    KOB_BUTTON_STYLES,
    `
      .tie { margin-top: 10px; }
      .tie + .tie { margin-top: 22px; }
      .lead { margin-bottom: 6px; color: var(--nx-text); }
      .tie ol { display: grid; gap: 6px; margin-top: 16px; }
      .row { display: flex; align-items: center; gap: 11px; min-height: 60px; box-sizing: border-box; padding: 7px 8px 7px 14px; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); background: var(--nx-surface-1); }
      .position { flex: none; width: 26px; font-family: var(--nx-font-display); font-weight: 600; font-size: 16px; }
      .who { flex: 1; min-width: 0; }
      .name { display: block; overflow-wrap: anywhere; font-family: var(--nx-font-display); font-weight: 600; font-size: 14px; }
      .fate { display: flex; align-items: center; gap: 5px; font-size: 12.5px; font-weight: 500; color: var(--nx-text-mute); }
      .fate.in { color: var(--nx-win); }
      .row button { flex: none; display: grid; place-items: center; width: 44px; height: 44px; border: 1px solid var(--nx-line-strong); border-radius: var(--nx-r-2); background: var(--nx-surface-0); color: var(--nx-text); cursor: pointer; }
      .row button[aria-disabled='true'] { opacity: 0.35; cursor: default; }
      .cut { display: flex; align-items: center; gap: 10px; height: 30px; margin-top: 6px; font-family: var(--nx-font-mono); font-size: 11px; font-weight: 600; letter-spacing: 0.04em; color: var(--nx-text-mute); }
      .cut i { flex: 1; border-top: 1px dashed var(--nx-text-dim); }
      .impossible { display: flex; align-items: flex-start; gap: 8px; margin-top: 12px; color: var(--nx-text); }
      .impossible og-icon { color: var(--nx-pending); }
      .tip { margin-top: 12px; font-size: 12.5px; }
    `,
  ],
})
export class KobCorteDialogComponent {
  /** A fase que terminou empatada. */
  readonly source = input.required<KobStageView>();
  readonly target = input.required<KobCutTarget>();
  readonly ties = input.required<readonly string[][]>();
  /** Quem passa segundo a tabela, em ordem: a lista que a confirmação devolve reordenada. */
  readonly proposed = input.required<readonly string[]>();
  /** Quem passa na ordem que o organizador já tinha montado; `null` = começa pela proposta. */
  readonly current = input<readonly string[] | null>(null);
  readonly names = input.required<KobNames>();
  readonly photos = input.required<KobPhotos>();
  readonly gender = input<KobWordGender>(null);
  readonly busy = input(false);
  readonly error = input<string | null>(null);

  readonly confirmed = output<string[]>();
  readonly closed = output<void>();

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
  private readonly injector = inject(Injector);
  protected readonly initialsOf = initialsOf;

  /** A ordem montada sobrevive a uma recusa: só recomeça o empate que mudou de atletas. */
  private readonly orders = linkedSignal<{ start: string[][] }, string[][]>({
    source: () => ({ start: kobTieOrders(this.current() ?? this.proposed(), this.ties()) }),
    computation: ({ start }, previous) => start.map((order) => previous?.value.find((kept) => hasSameAthletes(kept, order)) ?? order),
  });
  protected readonly result = computed(() => applyKobTieOrder(this.proposed(), this.orders()));
  protected readonly views = computed(() =>
    this.orders().map((order) =>
      kobTieView({ source: this.source(), order, proposed: this.proposed(), target: this.target(), gender: this.gender(), names: this.names() }),
    ),
  );
  /** Por que o servidor recusaria esta ordem. Sem as mesmas tabelas que ele, quem julga é ele. */
  protected readonly impossible = computed(() => {
    const { cut } = this.source();
    if (!isSameCut(cut, this.proposed(), this.ties())) return null;
    const id = kobMisplacedAthlete(this.result(), this.proposed(), cut.tables);
    if (!id) return null;
    const position = (this.orders().find((order) => order.includes(id)) ?? this.result()).indexOf(id) + 1;
    return kobImpossibleOrderText(nameIn(this.names(), id), position, this.gender());
  });
  protected readonly summary = computed(() => {
    const names = joinNames(this.result().map((id) => nameIn(this.names(), id)));
    const target = this.target();
    return `${target === 'final' ? 'Final' : kobStageTitle(target)} com ${names}.`;
  });

  protected move(tieIndex: number, index: number, step: -1 | 1): void {
    const order = this.orders()[tieIndex]!;
    const target = index + step;
    if (this.busy() || target < 0 || target >= order.length) return;
    const moved = order[index]!;
    const next = order.map((id, i) => (i === index ? order[target]! : i === target ? moved : id));
    this.orders.update((orders) => orders.map((current, i) => (i === tieIndex ? next : current)));
    // Mover a linha no DOM derruba o foco; ele volta para o mesmo botão da mesma pessoa.
    const selector = `[data-athlete="${CSS.escape(moved)}"] [data-move="${step < 0 ? 'up' : 'down'}"]`;
    afterNextRender(() => this.host.querySelector<HTMLElement>(selector)?.focus(), { injector: this.injector });
  }

  protected confirm(): void {
    if (!this.busy() && !this.impossible()) this.confirmed.emit(this.result());
  }

  protected close(): void {
    if (!this.busy()) this.closed.emit();
  }
}
