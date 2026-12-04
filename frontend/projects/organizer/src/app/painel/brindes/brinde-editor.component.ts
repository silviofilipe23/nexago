import { ChangeDetectionStrategy, Component, computed, input, linkedSignal, output, signal, untracked } from '@angular/core';
import { deletePrizeDrawPrize, upsertPrizeDrawPrize } from '../data/organizer-ops.service';
import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import type { Prize, PrizeEligibility, PrizeRequirement, PrizeStatus } from '../data/prize-draw.model';
import { uploadPrizeImage, validatePrizeImageFile } from '../data/prize-draws-repository';
import {
  MAX_PRIZE_NAME_LENGTH,
  MAX_PRIZE_QUANTITY,
  draftFromPrize,
  emptyPrizeDraft,
  prizeDraftError,
  prizeIsLocked,
  prizePayload,
  type PrizeDraft,
} from '../data/prize-requirements';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { BrindeRequirementsEditorComponent } from './brinde-requirements-editor.component';

/**
 * Gaveta "Novo brinde" / edição (A2). Grava pela callable `upsertPrizeDrawPrize`; com
 * awards, o servidor só aceita nome, foto, apoiador e aumentar unidades — a gaveta trava o
 * resto para o organizador não descobrir isso pelo erro.
 *
 * "Lista abre / fecha" do protótipo não existe no contrato: a lista abre ao publicar e fecha
 * quando o sorteio é encerrado, e a gaveta só diz isso.
 */
@Component({
  selector: 'og-brinde-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [BrindeRequirementsEditorComponent, OgConfirmDialogComponent, OgIconComponent],
  host: { '(document:keydown.escape)': 'close()' },
  template: `
    <div class="be-backdrop" (click)="close()"></div>
    <aside class="be" role="dialog" aria-modal="true" [attr.aria-label]="title()">
      <header class="be-head">
        <div>
          <h2>{{ title() }}</h2>
          <span class="be-status">{{ prize()?.status === 'published' ? 'Publicado' : 'Rascunho' }}</span>
        </div>
        <button type="button" class="og-ghost-btn" aria-label="Fechar" (click)="close()">
          <og-icon name="close" [size]="16" />
        </button>
      </header>

      <div class="be-body">
        @if (locked()) {
          <p class="be-note">Este brinde já teve sorteio: dá para mudar nome, foto, apoiador e aumentar as unidades.</p>
        }
        <label class="be-field">
          <span class="og-field-label">Nome do brinde</span>
          <input
            class="og-input-el"
            [attr.maxlength]="maxName"
            placeholder="Ex.: Kit viseira + munhequeira"
            [value]="draft().name"
            (input)="set({ name: $any($event.target).value })"
          />
        </label>
        <div class="be-grid">
          <label class="be-field">
            <span class="og-field-label">Unidades</span>
            <input
              class="og-input-el"
              type="number"
              min="1"
              [attr.max]="maxQuantity"
              [value]="draft().quantity"
              (input)="set({ quantity: toInt($any($event.target).value) })"
            />
          </label>
          <label class="be-field">
            <span class="og-field-label">Apoiador (opcional)</span>
            <input
              class="og-input-el"
              maxlength="60"
              placeholder="Nome do apoiador"
              [value]="draft().sponsorName"
              (input)="set({ sponsorName: $any($event.target).value })"
            />
          </label>
        </div>

        <div class="be-field">
          <span class="og-field-label">Foto</span>
          <div class="be-photo">
            @if (draft().imageUrl; as img) {
              <img [src]="img" alt="Foto do brinde" />
            } @else {
              <div class="be-photo-ph"><og-icon name="trophy" [size]="22" /></div>
            }
            <label class="og-mini-btn" [class.be-disabled]="uploading()">
              <input type="file" accept="image/*" hidden [disabled]="uploading()" (change)="onFile($event)" />
              {{ uploading() ? 'Enviando…' : draft().imageUrl ? 'Trocar' : 'Enviar' }}
            </label>
            @if (draft().imageUrl && !uploading()) {
              <button type="button" class="og-ghost-btn" (click)="set({ imageUrl: null })">Remover</button>
            }
          </div>
        </div>

        <div class="be-field">
          <span class="og-field-label">Quem pode participar</span>
          <div class="be-options" role="radiogroup">
            @for (opt of eligibilityOptions; track opt.value) {
              <button
                type="button"
                role="radio"
                class="be-option"
                [class.selected]="draft().eligibility === opt.value"
                [attr.aria-checked]="draft().eligibility === opt.value"
                [disabled]="locked()"
                (click)="set({ eligibility: opt.value })"
              >
                <b>{{ opt.title }}</b>
                <span>{{ opt.desc }}</span>
              </button>
            }
          </div>
        </div>

        <div class="be-field">
          <div class="be-req-head">
            <span class="og-field-label">Requisitos do apoiador</span>
            <span class="be-hint">O atleta declara · você confere na entrega</span>
          </div>
          <og-brinde-requirements-editor
            [requirements]="draft().requirements"
            [locked]="locked()"
            (changed)="setRequirements($event)"
          />
        </div>

        <p class="be-hint">A lista abre ao publicar o brinde e fecha quando você encerra o sorteio.</p>

        @if (error(); as msg) {
          <p class="be-error" role="alert">{{ msg }}</p>
        }
      </div>

      <footer class="be-foot">
        @if (canDelete()) {
          <button type="button" class="og-ghost-btn be-delete" [disabled]="busy()" (click)="confirmingDelete.set(true)">
            Excluir
          </button>
        }
        <span class="be-spacer"></span>
        @if (prize()?.status !== 'published') {
          <button type="button" class="og-mini-btn" [disabled]="busy() || uploading()" (click)="save('draft')">
            Salvar rascunho
          </button>
        }
        <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="busy() || uploading()" (click)="save('published')">
          {{ busy() ? 'Salvando…' : prize()?.status === 'published' ? 'Salvar alterações' : 'Publicar brinde' }}
        </button>
      </footer>
    </aside>

    @if (confirmingDelete()) {
      <og-confirm-dialog
        title="Excluir brinde?"
        [message]="'“' + (prize()?.name ?? '') + '” sai da lista e quem entrou nele deixa de concorrer.'"
        confirmLabel="Excluir"
        [destructive]="true"
        [busy]="busy()"
        [error]="deleteError()"
        (confirmed)="remove()"
        (cancelled)="confirmingDelete.set(false)"
      />
    }
  `,
  styles: `
    :host {
      position: fixed;
      inset: 0;
      z-index: 50;
    }
    .be-backdrop {
      position: absolute;
      inset: 0;
      background: rgb(7 7 8 / 60%);
    }
    .be {
      position: absolute;
      top: 0;
      right: 0;
      bottom: 0;
      width: min(540px, 100vw);
      display: flex;
      flex-direction: column;
      background: var(--nx-surface-0);
      border-left: 1px solid var(--nx-line);
      box-shadow: -24px 0 64px rgb(0 0 0 / 45%);
    }
    .be-head,
    .be-foot {
      display: flex;
      align-items: center;
      gap: 10px;
      padding: 18px 22px;
      border-bottom: 1px solid var(--nx-line);
    }
    .be-foot {
      border-bottom: none;
      border-top: 1px solid var(--nx-line);
    }
    .be-head > div {
      flex: 1;
      display: flex;
      align-items: center;
      gap: 10px;
    }
    .be-head h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 18px;
    }
    .be-status {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .be-body {
      flex: 1;
      overflow-y: auto;
      padding: 20px 22px;
      display: flex;
      flex-direction: column;
      gap: 18px;
    }
    .be-field {
      display: flex;
      flex-direction: column;
      gap: 8px;
      min-width: 0;
    }
    .be-grid {
      display: grid;
      grid-template-columns: 120px 1fr;
      gap: 14px;
    }
    .be-photo {
      display: flex;
      align-items: center;
      gap: 12px;
    }
    .be-photo img,
    .be-photo-ph {
      width: 72px;
      height: 54px;
      border-radius: 10px;
      object-fit: cover;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      display: grid;
      place-items: center;
      color: var(--nx-text-dim);
    }
    .be-disabled {
      opacity: 0.5;
      pointer-events: none;
    }
    .be-options {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 8px;
    }
    .be-option {
      display: flex;
      flex-direction: column;
      gap: 4px;
      padding: 12px;
      text-align: left;
      border-radius: var(--nx-r-3);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      cursor: pointer;
    }
    .be-option span {
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .be-option.selected {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    .be-option:disabled {
      cursor: not-allowed;
      opacity: 0.6;
    }
    .be-req-head {
      display: flex;
      justify-content: space-between;
      gap: 8px;
      flex-wrap: wrap;
    }
    .be-hint,
    .be-note {
      margin: 0;
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .be-note {
      padding: 10px 12px;
      border-radius: 10px;
      background: rgb(244 197 67 / 10%);
      color: var(--nx-pending);
    }
    .be-error {
      margin: 0;
      font-size: 13px;
      color: var(--nx-live);
    }
    .be-spacer {
      flex: 1;
    }
    .be-delete:hover {
      color: var(--nx-live);
    }
    @media (max-width: 520px) {
      .be-grid,
      .be-options {
        grid-template-columns: 1fr;
      }
    }
  `,
})
export class BrindeEditorComponent {
  readonly tournamentId = input.required<string>();
  /** `null` = novo brinde. */
  readonly prize = input<Prize | null>(null);
  readonly closed = output<void>();
  readonly saved = output<string>();

  protected readonly maxName = MAX_PRIZE_NAME_LENGTH;
  protected readonly maxQuantity = MAX_PRIZE_QUANTITY;
  protected readonly eligibilityOptions: ReadonlyArray<{ value: PrizeEligibility; title: string; desc: string }> = [
    { value: 'registered', title: 'Só inscritos no torneio', desc: 'Inscrição paga em qualquer categoria.' },
    { value: 'all', title: 'Todos os atletas', desc: 'Qualquer conta nexaGO, inscrita ou não.' },
  ];

  /** Reinicia só quando muda o BRINDE (id), não a cada snapshot do doc ao vivo — senão o
   *  que o organizador digita sumiria quando um atleta entra na lista. */
  protected readonly draft = linkedSignal<string | null, PrizeDraft>({
    source: () => this.prize()?.id ?? null,
    computation: () => {
      const prize = untracked(() => this.prize());
      return prize ? draftFromPrize(prize) : emptyPrizeDraft();
    },
  });
  protected readonly locked = computed(() => prizeIsLocked(this.prize()));
  protected readonly canDelete = computed(() => !!this.prize() && !this.locked());
  protected readonly title = computed(() => (this.prize() ? 'Editar brinde' : 'Novo brinde'));

  protected readonly busy = signal(false);
  protected readonly uploading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly confirmingDelete = signal(false);
  protected readonly deleteError = signal<string | null>(null);

  protected set(patch: Partial<PrizeDraft>): void {
    this.draft.update((d) => ({ ...d, ...patch }));
    this.error.set(null);
  }

  protected setRequirements(requirements: readonly PrizeRequirement[]): void {
    this.set({ requirements });
  }

  protected toInt(value: string): number {
    const n = Number.parseInt(value, 10);
    return Number.isFinite(n) ? n : 0;
  }

  protected close(): void {
    if (this.busy() || this.confirmingDelete()) return;
    this.closed.emit();
  }

  protected async onFile(event: Event): Promise<void> {
    const inputEl = event.target as HTMLInputElement;
    const file = inputEl.files?.[0];
    inputEl.value = '';
    if (!file) return;
    const invalid = validatePrizeImageFile(file);
    if (invalid) {
      this.error.set(invalid);
      return;
    }
    this.uploading.set(true);
    this.error.set(null);
    try {
      const url = await uploadPrizeImage(this.tournamentId(), file);
      this.set({ imageUrl: url });
    } catch {
      this.error.set('Não foi possível enviar a foto. Tente de novo.');
    } finally {
      this.uploading.set(false);
    }
  }

  protected async save(status: PrizeStatus): Promise<void> {
    if (this.busy()) return;
    const invalid = prizeDraftError(this.draft(), this.prize());
    if (invalid) {
      this.error.set(invalid);
      return;
    }
    this.busy.set(true);
    this.error.set(null);
    try {
      await upsertPrizeDrawPrize(this.tournamentId(), prizePayload(this.draft(), status));
      this.saved.emit(status === 'published' ? 'Brinde publicado: a lista está aberta no app.' : 'Rascunho salvo.');
    } catch (e) {
      this.error.set(friendlyPrizeDrawError(e, 'Não foi possível salvar o brinde. Tente de novo.'));
    } finally {
      this.busy.set(false);
    }
  }

  protected async remove(): Promise<void> {
    const prize = this.prize();
    if (!prize || this.busy()) return;
    this.busy.set(true);
    this.deleteError.set(null);
    try {
      await deletePrizeDrawPrize(this.tournamentId(), prize.id);
      this.confirmingDelete.set(false);
      this.saved.emit('Brinde excluído.');
    } catch (e) {
      this.deleteError.set(friendlyPrizeDrawError(e, 'Não foi possível excluir o brinde.'));
    } finally {
      this.busy.set(false);
    }
  }
}
