import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { IconComponent } from '../../ui/icon.component';
import { RAFFLE_LIMITS, totalWinners } from '../data/raffle';
import { newPrize, type PrizeForm } from '../data/raffle-form';
import { RAFFLE_IMAGE_SPEC } from '../data/raffle-image';
import { RaffleThumbComponent } from './raffle-badges.component';

export interface PrizePhotoPick {
  key: string;
  file: File;
}

/**
 * Prêmios do sorteio: um item só ou vários (até 10), cada um com quantidade, apoiador e foto.
 * A foto sobe pelo pai (precisa do id do sorteio); aqui só se escolhe o arquivo.
 */
@Component({
  selector: 'bo-raffle-prizes-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [IconComponent, RaffleThumbComponent],
  template: `
    <div class="list">
      @for (p of prizes(); track p.key; let i = $index) {
        <div class="prize">
          <label class="photo" [class.disabled]="disabled() || uploadingKey() !== null" [attr.title]="photoHint()">
            <bo-raffle-thumb [url]="p.imageUrl" [size]="64" />
            @if (uploadingKey() === p.key) {
              <span class="progress">{{ uploadPercent() ?? 0 }}%</span>
            }
            <input
              type="file"
              accept="image/jpeg,image/png,image/webp"
              [attr.aria-label]="'Foto do prêmio ' + (i + 1)"
              [disabled]="disabled() || uploadingKey() !== null"
              (change)="onFile(p.key, $event)"
            />
          </label>
          <div class="fields">
            <div class="row">
              <input
                class="bo-input name"
                type="text"
                placeholder="Nome do item (ex.: Raquete Conqueror 11.0)"
                [attr.aria-label]="'Nome do prêmio ' + (i + 1)"
                [maxLength]="limits.prizeNameMax"
                [value]="p.name"
                [disabled]="disabled()"
                (input)="patch(p.key, { name: text($event) })"
              />
              <input
                class="bo-input qty"
                type="number"
                [min]="minQuantity(p)"
                [max]="limits.prizeQuantityMax"
                [attr.aria-label]="'Quantidade do prêmio ' + (i + 1)"
                [value]="p.quantity"
                [disabled]="disabled()"
                (input)="patch(p.key, { quantity: number($event) })"
              />
            </div>
            <input
              class="bo-input"
              type="text"
              placeholder="Apoiador (opcional)"
              [attr.aria-label]="'Apoiador do prêmio ' + (i + 1)"
              [maxLength]="limits.prizeNameMax"
              [value]="p.sponsorName"
              [disabled]="disabled()"
              (input)="patch(p.key, { sponsorName: text($event) })"
            />
            <div class="actions">
              @if (p.imageUrl && !disabled()) {
                <button type="button" class="link-btn" (click)="patch(p.key, { imageUrl: null })">Remover foto</button>
              }
              @if (canRemove()) {
                <button type="button" class="link-btn danger" (click)="remove(p.key)">
                  <bo-icon name="trash" [size]="12" /> Remover prêmio
                </button>
              }
            </div>
          </div>
        </div>
      }
    </div>

    @if (canAdd()) {
      <button type="button" class="bo-mini-btn add" (click)="add()">
        <bo-icon name="plus" [size]="13" /> Adicionar prêmio
      </button>
    }
    <p class="hint">
      {{ summary() }} · Foto opcional: {{ spec }}.
      @if (listLocked()) {
        Com o sorteio aberto não entra nem sai prêmio, e a quantidade só aumenta.
      }
    </p>
    @if (photoHint(); as hint) {
      <p class="hint">{{ hint }}</p>
    }
  `,
  styles: `
    :host { display: flex; flex-direction: column; }
    .list { display: flex; flex-direction: column; gap: 12px; }
    .prize { display: flex; gap: 14px; padding: 12px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); border: 1px solid var(--nx-line); }
    .photo { position: relative; cursor: pointer; align-self: flex-start; }
    .photo.disabled { cursor: default; opacity: 0.7; }
    .photo input { position: absolute; inset: 0; opacity: 0; cursor: inherit; width: 100%; }
    .photo:focus-within { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; border-radius: var(--nx-r-2); }
    .progress { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; background: rgba(0, 0, 0, 0.6); border-radius: var(--nx-r-2); font-family: var(--nx-font-mono); font-size: 11px; }
    .fields { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 8px; }
    .row { display: flex; gap: 8px; }
    .name { flex: 1; min-width: 0; }
    .qty { width: 84px; flex: none; font-family: var(--nx-font-mono); }
    .bo-input { background: var(--nx-surface-0); }
    .actions { display: flex; gap: 14px; flex-wrap: wrap; }
    .link-btn { display: inline-flex; align-items: center; gap: 4px; padding: 0; border: none; background: none; color: var(--nx-orange-400); font-family: var(--nx-font-display); font-weight: 600; font-size: 12px; cursor: pointer; }
    .link-btn.danger { color: var(--nx-text-dim); }
    .link-btn.danger:hover { color: var(--nx-live); }
    .add { align-self: flex-start; margin-top: 12px; }
    .hint { margin: 10px 0 0; font-size: 11.5px; line-height: 1.5; color: var(--nx-text-dim); }
  `,
})
export class RafflePrizesEditorComponent {
  readonly prizes = input.required<PrizeForm[]>();
  readonly disabled = input(false);
  /** Sorteio aberto: sem incluir/remover; quantidade mínima é a gravada. */
  readonly listLocked = input(false);
  readonly minQuantities = input<ReadonlyMap<string, number>>(new Map());
  readonly uploadingKey = input<string | null>(null);
  readonly uploadPercent = input<number | null>(null);
  /** Dica sobre a foto (ex.: o rascunho é salvo antes do primeiro envio). */
  readonly photoHint = input('');

  readonly prizesChange = output<PrizeForm[]>();
  readonly photoPicked = output<PrizePhotoPick>();

  protected readonly limits = RAFFLE_LIMITS;
  protected readonly spec = RAFFLE_IMAGE_SPEC;
  protected readonly canAdd = computed(
    () => !this.disabled() && !this.listLocked() && this.prizes().length < RAFFLE_LIMITS.prizesMax,
  );
  protected readonly canRemove = computed(() => !this.disabled() && !this.listLocked() && this.prizes().length > 1);
  protected readonly summary = computed(() => {
    const items = this.prizes().length;
    const winners = totalWinners(this.prizes());
    return `${items} ${items === 1 ? 'item' : 'itens'} · ${winners} ${winners === 1 ? 'ganhador' : 'ganhadores'}`;
  });

  protected minQuantity(p: PrizeForm): number {
    return (p.id && this.minQuantities().get(p.id)) || 1;
  }

  protected patch(key: string, change: Partial<PrizeForm>): void {
    this.prizesChange.emit(this.prizes().map((p) => (p.key === key ? { ...p, ...change } : p)));
  }

  protected add(): void {
    this.prizesChange.emit([...this.prizes(), newPrize(crypto.randomUUID())]);
  }

  protected remove(key: string): void {
    this.prizesChange.emit(this.prizes().filter((p) => p.key !== key));
  }

  protected onFile(key: string, event: Event): void {
    const el = event.target as HTMLInputElement;
    const file = el.files?.[0];
    el.value = '';
    if (file) this.photoPicked.emit({ key, file });
  }

  protected text(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }

  protected number(event: Event): number {
    const n = Number((event.target as HTMLInputElement).value);
    return Number.isFinite(n) ? n : 0;
  }
}
