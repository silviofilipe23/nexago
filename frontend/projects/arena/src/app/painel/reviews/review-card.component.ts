import { ChangeDetectionStrategy, Component, ElementRef, computed, effect, input, output, viewChild } from '@angular/core';
import { AvatarComponent } from '../ui/avatar.component';
import { IconComponent } from '../ui/icon.component';
import { formatRating, formatRelativeDate, ratingTone, reviewToneOf, splitReviewBody, type ArenaReview } from './arena-review.model';

const STARS = [1, 2, 3, 4, 5] as const;
export const REPLY_MAX = 300;

/** Uma avaliação na lista da tela Avaliações: autor e status, estrelas + nota, comentário,
 *  opções marcadas pelo atleta como chips, resposta do gestor e o formulário de resposta.
 *  Só apresentação — o rascunho e o envio são da página (`PanelReviewsComponent`). */
@Component({
  selector: 'ar-review-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [AvatarComponent, IconComponent],
  template: `
    <article class="card">
      <div class="head">
        <div class="author">
          <ar-avatar [name]="athleteName()" [photoUrl]="photoUrl()" [size]="44" zoomable [meta]="dateLabel()" />
          <div class="who">
            <div class="name-row">
              <h3 class="name">{{ athleteName() }}</h3>
              <span class="status" [class.replied]="!!review().reply">{{ review().reply ? 'Respondida' : 'Aguardando resposta' }}</span>
            </div>
            <p class="date">{{ dateLabel() }}</p>
          </div>
        </div>

        <div class="score">
          <div class="stars" [attr.aria-label]="'Nota ' + review().rating + ' de 5'" role="img">
            @for (s of stars; track s) {
              <ar-icon name="star" [size]="16" [filled]="s <= review().rating" [class.off]="s > review().rating" />
            }
          </div>
          <span class="score-pill" [class]="'tone-' + tone()">{{ ratingLabel() }} ★</span>
          @if (!review().reply && !editing()) {
            <button type="button" class="btn btn-primary" [disabled]="readOnly()" (click)="startReply.emit(false)">
              <ar-icon name="reply" [size]="15" [strokeWidth]="2" />
              Responder
            </button>
          }
        </div>
      </div>

      @if (body().text; as text) {
        <p class="comment">{{ text }}</p>
      }

      @if (body().tags.length > 0) {
        <div class="tags-block">
          <span class="kicker">{{ praise() ? 'Destaques positivos' : 'Pontos a melhorar' }}</span>
          <div class="tags">
            @for (t of body().tags; track t) {
              <span class="tag">
                <ar-icon [name]="praise() ? 'check-circle' : 'alert-triangle'" [size]="14" [class]="praise() ? 'tone-green' : 'tone-yellow'" />
                {{ t }}
              </span>
            }
          </div>
        </div>
      }

      @if (editing()) {
        <form class="reply-form" (submit)="$event.preventDefault(); send.emit()">
          <label class="kicker" [for]="'reply-' + review().id">{{ review().reply ? 'Editar resposta' : 'Responder a ' + athleteName() }}</label>
          <textarea
            #replyInput
            [id]="'reply-' + review().id"
            rows="3"
            [attr.maxlength]="replyMax"
            placeholder="Agradeça o feedback e reforce o convite para os próximos jogos na arena… (5–300 caracteres)"
            [value]="draft()"
            (input)="draftChange.emit($any($event.target).value)"
          ></textarea>
          <div class="form-foot">
            <span class="counter">{{ draft().trim().length }}/{{ replyMax }}</span>
            <div class="form-actions">
              <button type="button" class="btn btn-ghost" [disabled]="sending()" (click)="cancel.emit()">Cancelar</button>
              <button type="submit" class="btn btn-primary" [disabled]="!canSend()">{{ sending() ? 'Enviando…' : 'Enviar resposta' }}</button>
            </div>
          </div>
          @if (error(); as err) {
            <div class="error-banner" role="alert">{{ err }}</div>
          }
        </form>
      } @else if (review().reply; as reply) {
        <div class="reply-box">
          <div class="reply-head">
            <span class="kicker tone-orange">Sua resposta</span>
            <button type="button" class="link-btn" [disabled]="readOnly()" (click)="startReply.emit(true)">
              <ar-icon name="edit" [size]="13" />
              Editar
            </button>
          </div>
          <p class="reply-text">{{ reply.message }}</p>
        </div>
      }
    </article>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: block;
    }

    .card {
      display: flex;
      flex-direction: column;
      gap: 16px;
      padding: 24px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }

    .head {
      display: flex;
      flex-wrap: wrap;
      align-items: flex-start;
      justify-content: space-between;
      gap: 16px;
    }

    .author {
      display: flex;
      align-items: center;
      gap: 12px;
      min-width: 0;
    }

    .who {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }

    .name-row {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
    }

    .name {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 16px;
      line-height: 22px;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .status {
      padding: 3px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      color: var(--nx-text-mute);
      white-space: nowrap;
    }

    .status.replied {
      background: rgba(43, 209, 126, 0.12);
      border-color: rgba(43, 209, 126, 0.3);
      color: var(--nx-win);
    }

    .date {
      margin: 0;
      font-size: 13px;
      line-height: 18px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .score {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 12px;
    }

    .stars {
      display: flex;
      gap: 2px;
      color: var(--nx-orange-500);
    }

    .stars ar-icon {
      display: inline-flex;
    }

    .stars .off {
      color: var(--nx-line-strong);
    }

    .score-pill {
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 600;
      line-height: 16px;
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
      border: 1px solid transparent;
    }

    .score-pill.tone-green {
      background: rgba(43, 209, 126, 0.12);
      border-color: rgba(43, 209, 126, 0.3);
      color: var(--nx-win);
    }

    .score-pill.tone-yellow {
      background: rgba(244, 197, 67, 0.12);
      border-color: rgba(244, 197, 67, 0.3);
      color: var(--nx-pending);
    }

    .score-pill.tone-red {
      background: rgba(255, 59, 48, 0.12);
      border-color: rgba(255, 59, 48, 0.3);
      color: var(--nx-live);
    }

    .btn {
      height: 36px;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      padding: 0 16px;
      border-radius: var(--nx-r-3);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12.5px;
      cursor: pointer;
      transition: background var(--nx-d-fast) var(--nx-ease-out);

      @include ar.touch {
        height: 44px;
      }
    }

    .btn:focus-visible,
    .link-btn:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .btn:disabled {
      opacity: 0.5;
      cursor: default;
    }

    .btn-primary {
      border: none;
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .btn-primary:hover:not(:disabled) {
      background: var(--nx-orange-400);
    }

    .btn-ghost {
      background: var(--nx-surface-2);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
    }

    .btn-ghost:hover:not(:disabled) {
      border-color: var(--nx-line-strong);
    }

    .comment {
      margin: 0;
      font-size: 14px;
      line-height: 1.55;
      color: var(--nx-text-mute);
      white-space: pre-line;
      overflow-wrap: anywhere;
    }

    .kicker {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    .kicker.tone-orange {
      color: var(--nx-orange-500);
    }

    .tags-block {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
    }

    .tags {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }

    .tag {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      font-size: 12px;
      font-weight: 600;
      line-height: 16px;
      color: var(--nx-text);
    }

    .tag ar-icon {
      display: inline-flex;
    }

    .tone-green {
      color: var(--nx-win);
    }

    .tone-yellow {
      color: var(--nx-pending);
    }

    .reply-box,
    .reply-form {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding: 16px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
    }

    .reply-form {
      gap: 12px;
    }

    .reply-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    .link-btn {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 4px 6px;
      border: none;
      border-radius: var(--nx-r-2);
      background: transparent;
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text-mute);
      cursor: pointer;

      @include ar.touch {
        min-height: 40px;
        padding: 0 10px;
      }
    }

    .link-btn:hover:not(:disabled) {
      color: var(--nx-text);
    }

    .link-btn:disabled {
      opacity: 0.5;
      cursor: default;
    }

    .reply-text {
      margin: 0;
      font-size: 14px;
      line-height: 1.5;
      color: var(--nx-text);
      white-space: pre-line;
      overflow-wrap: anywhere;
    }

    textarea {
      width: 100%;
      box-sizing: border-box;
      padding: 10px 12px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 14px;
      line-height: 20px;
      resize: vertical;
    }

    textarea::placeholder {
      color: var(--nx-text-dim);
    }

    textarea:focus {
      outline: none;
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 1px var(--nx-orange-500);
    }

    .form-foot {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    .counter {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .form-actions {
      display: flex;
      gap: 8px;
      margin-left: auto;
    }

    .error-banner {
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-live);
      background: rgba(255, 59, 48, 0.08);
      color: var(--nx-live);
      padding: 8px 12px;
      font-size: 12.5px;
    }

    @include ar.below(sm) {
      .card {
        padding: 16px;
        gap: 12px;
      }

      .score {
        width: 100%;
      }

      .score .btn {
        margin-left: auto;
      }
    }
  `,
})
export class ReviewCardComponent {
  readonly review = input.required<ArenaReview>();
  readonly athleteName = input.required<string>();
  readonly photoUrl = input<string | null>(null);
  readonly readOnly = input(false);
  readonly editing = input(false);
  readonly draft = input('');
  readonly sending = input(false);
  readonly error = input<string | null>(null);

  /** `true` quando é edição de uma resposta já enviada. */
  readonly startReply = output<boolean>();
  readonly cancel = output<void>();
  readonly draftChange = output<string>();
  readonly send = output<void>();

  private readonly replyInput = viewChild<ElementRef<HTMLTextAreaElement>>('replyInput');

  protected readonly stars = STARS;
  protected readonly replyMax = REPLY_MAX;

  protected readonly body = computed(() => splitReviewBody(this.review()));
  protected readonly praise = computed(() => reviewToneOf(this.review().rating) === 'praise');
  protected readonly tone = computed(() => ratingTone(this.review().rating));
  protected readonly ratingLabel = computed(() => formatRating(this.review().rating));
  protected readonly dateLabel = computed(() => formatRelativeDate(this.review().createdAt));
  protected readonly canSend = computed(() => {
    const len = this.draft().trim().length;
    return len >= 5 && len <= REPLY_MAX && !this.sending();
  });

  constructor() {
    // Abriu o formulário: cursor já no campo, como no "Responder" do app.
    effect(() => this.replyInput()?.nativeElement.focus());
  }
}
