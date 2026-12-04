import { ChangeDetectionStrategy, Component, computed, input, output, signal } from '@angular/core';
import type { PrizeRequirement, PrizeRequirementType } from '../data/prize-draw.model';
import { REQUIREMENT_TYPE_LABEL, requirementDetail, requirementLabel } from '../data/prize-draw-selectors';
import {
  MAX_PRIZE_REQUIREMENTS,
  MAX_REQUIREMENT_TEXT_LENGTH,
  addRequirement,
  moveRequirement,
  newRequirementId,
  removeRequirement,
  requirementError,
  updateRequirement,
} from '../data/prize-requirements';

const TYPES: readonly PrizeRequirementType[] = ['follow', 'post_tag', 'comment', 'custom'];

/**
 * Requisitos do apoiador (A2): lista ordenada com adicionar por tipo, editar, reordenar e
 * remover; máx. 5. Componente "burro": recebe a lista e emite a nova — a validação vem de
 * `prize-requirements.ts`.
 */
@Component({
  selector: 'og-brinde-requirements-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ol class="re-list">
      @for (req of requirements(); track req.id; let i = $index; let last = $last) {
        <li class="re-item" [class.invalid]="errorOf(req)">
          <span class="re-num">{{ i + 1 }}</span>
          @if (editingId() === req.id && !locked()) {
            <div class="re-form">
              <span class="re-type">{{ typeLabel[req.type] }}</span>
              @if (req.type === 'follow' || req.type === 'post_tag' || req.type === 'comment') {
                <input
                  class="og-input-el"
                  [placeholder]="req.type === 'comment' ? '@perfil (opcional)' : '@perfil do apoiador'"
                  aria-label="Perfil do Instagram"
                  [value]="req.handle ?? ''"
                  (input)="patch(req.id, { handle: $any($event.target).value })"
                />
              }
              @if (req.type === 'comment') {
                <input
                  class="og-input-el"
                  placeholder="https://www.instagram.com/p/…"
                  aria-label="Link do post"
                  [value]="req.url ?? ''"
                  (input)="patch(req.id, { url: $any($event.target).value })"
                />
              }
              <textarea
                class="og-textarea-el"
                rows="2"
                [attr.maxlength]="maxText"
                [placeholder]="req.type === 'custom' ? 'Ex.: retirar o voucher no estande do apoiador' : 'Observação (opcional)'"
                aria-label="Texto do requisito"
                [value]="req.text ?? ''"
                (input)="patch(req.id, { text: $any($event.target).value })"
              ></textarea>
              @if (errorOf(req); as err) {
                <span class="re-error">{{ err }}</span>
              }
              <button type="button" class="og-mini-btn re-done" (click)="editingId.set(null)">Pronto</button>
            </div>
          } @else {
            <div class="re-text">
              <b>{{ labelOf(req) }}</b>
              @if (detailOf(req); as detail) {
                <span>{{ detail }}</span>
              }
              @if (errorOf(req); as err) {
                <span class="re-error">{{ err }}</span>
              }
            </div>
            @if (!locked()) {
              <div class="re-actions">
                <button type="button" class="og-ghost-btn" [disabled]="i === 0" aria-label="Subir" (click)="move(req.id, -1)">↑</button>
                <button type="button" class="og-ghost-btn" [disabled]="last" aria-label="Descer" (click)="move(req.id, 1)">↓</button>
                <button type="button" class="og-ghost-btn" (click)="editingId.set(req.id)">Editar</button>
                <button type="button" class="og-ghost-btn re-remove" (click)="remove(req.id)">Remover</button>
              </div>
            }
          }
        </li>
      } @empty {
        <li class="re-empty">Sem requisitos: basta entrar na lista pelo app.</li>
      }
    </ol>
    @if (!locked()) {
      @if (canAdd()) {
        <div class="re-add">
          <span>Adicionar:</span>
          @for (t of types; track t) {
            <button type="button" class="og-chip" (click)="add(t)">{{ typeLabel[t] }}</button>
          }
        </div>
      } @else {
        <p class="re-hint">Limite de {{ max }} requisitos por brinde.</p>
      }
    }
  `,
  styles: `
    .re-list {
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .re-item {
      display: flex;
      gap: 12px;
      align-items: flex-start;
      padding: 12px;
      border-radius: var(--nx-r-3);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
    }
    .re-item.invalid {
      border-color: rgb(255 59 48 / 45%);
    }
    .re-num {
      flex: none;
      width: 24px;
      height: 24px;
      border-radius: 50%;
      display: grid;
      place-items: center;
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 700;
    }
    .re-text,
    .re-form {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 6px;
      font-size: 13px;
    }
    .re-text span {
      color: var(--nx-text-mute);
      font-size: 12px;
      overflow-wrap: anywhere;
    }
    .re-type {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-mute);
    }
    .re-form .og-input-el {
      height: 38px;
    }
    .re-done {
      align-self: flex-end;
    }
    .re-actions {
      display: flex;
      flex-wrap: wrap;
      justify-content: flex-end;
      gap: 2px;
    }
    .re-actions .og-ghost-btn {
      height: 28px;
      padding: 0 8px;
    }
    .re-remove:hover {
      color: var(--nx-live);
    }
    .re-text .re-error,
    .re-error {
      color: var(--nx-live);
      font-size: 12px;
    }
    .re-empty,
    .re-hint {
      margin: 0;
      font-size: 12.5px;
      color: var(--nx-text-dim);
    }
    .re-add {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 6px;
      margin-top: 10px;
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
  `,
})
export class BrindeRequirementsEditorComponent {
  readonly requirements = input.required<readonly PrizeRequirement[]>();
  /** Brinde já sorteado: requisitos não mudam mais (regra do servidor). */
  readonly locked = input(false);
  readonly changed = output<readonly PrizeRequirement[]>();

  protected readonly types = TYPES;
  protected readonly typeLabel = REQUIREMENT_TYPE_LABEL;
  protected readonly max = MAX_PRIZE_REQUIREMENTS;
  protected readonly maxText = MAX_REQUIREMENT_TEXT_LENGTH;
  protected readonly editingId = signal<string | null>(null);
  protected readonly canAdd = computed(() => this.requirements().length < MAX_PRIZE_REQUIREMENTS);

  protected add(type: PrizeRequirementType): void {
    const id = newRequirementId();
    this.changed.emit(addRequirement(this.requirements(), type, id));
    this.editingId.set(id);
  }

  protected patch(id: string, patch: Partial<Omit<PrizeRequirement, 'id'>>): void {
    this.changed.emit(updateRequirement(this.requirements(), id, patch));
  }

  protected move(id: string, delta: -1 | 1): void {
    this.changed.emit(moveRequirement(this.requirements(), id, delta));
  }

  protected remove(id: string): void {
    if (this.editingId() === id) this.editingId.set(null);
    this.changed.emit(removeRequirement(this.requirements(), id));
  }

  protected labelOf(req: PrizeRequirement): string {
    return requirementLabel(req);
  }

  protected detailOf(req: PrizeRequirement): string | null {
    return requirementDetail(req);
  }

  protected errorOf(req: PrizeRequirement): string | null {
    return requirementError(req);
  }
}
