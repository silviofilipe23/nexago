import { afterNextRender, afterRenderEffect, ChangeDetectionStrategy, Component, computed, ElementRef, inject, Injector, input, linkedSignal, output, signal, viewChild } from '@angular/core';
import { kobWords, type KobWordGender } from '../data/kob-words';
import { initialsOf } from '../data/mock-data';
import { normalizeSearch } from '../inscricoes/inscricoes.model';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgIconComponent } from '../ui/icon.component';
import { KobDialogFocusDirective } from './kob-dialog-focus.directive';
import { kobPartnerChoices, type KobPartnerChoice, type KobPlacement, type KobStageView } from './kob-fases';
import type { KobPhotos } from './kob-fases-cards.component';
import { nameIn, pick, type KobNames } from './kob-fases-format';
import { kobPlacementText } from './kob-fases-text';
import { KOB_BUTTON_STYLES, KOB_DIALOG_STYLES } from './kob-fases.styles';

export type KobPartners = readonly [string | null, string | null];

/** Folga para arredondamento de pixel no fim da rolagem. */
const SCROLL_END_TOLERANCE = 4;

/** Quem joga a final com cada finalista. O 1º escolhe antes; trocar a escolha dele limpa a do 2º. */
@Component({
  selector: 'og-kob-final-dialog',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent, OgIconComponent, KobDialogFocusDirective],
  host: { '(document:keydown.escape)': 'close()', '(window:resize)': 'measureOptions()' },
  template: `
    <div class="dialog" ogKobDialogFocus role="dialog" aria-modal="true" aria-labelledby="kob-final-title">
      <div class="top">
        <div>
          <h2 id="kob-final-title">{{ title() }}</h2>
          <p>Vale qualquer atleta da categoria, inclusive quem parou na classificatória.</p>
        </div>
        <button type="button" class="close" aria-label="Fechar" [disabled]="busy()" (click)="close()"><og-icon name="close" [size]="18" /></button>
      </div>

      <div class="cards">
        @for (card of cards(); track card.id; let i = $index) {
          @if (i === 1) { <span class="x" aria-hidden="true">×</span> }
          <section class="finalist" [class.current]="card.isCurrent" [attr.data-finalist]="card.id">
            <div class="finalist-head"><span>{{ card.origin }}</span><strong>{{ card.status }}</strong></div>
            <div class="person">
              <og-avatar [initials]="initialsOf(card.name)" [photoUrl]="photos().get(card.id) ?? null" [size]="44" />
              <span class="name">{{ card.name }}</span>
            </div>
            @if (card.partnerId; as partnerId) {
              <div class="person partner">
                <og-avatar [initials]="initialsOf(name(partnerId))" [photoUrl]="photos().get(partnerId) ?? null" [size]="34" />
                <span class="who"><span class="name">{{ name(partnerId) }}</span><span class="note">{{ word('Parceira', 'Parceiro') }} · {{ placing(partnerId) }}</span></span>
                @if (!card.isCurrent) {
                  <button type="button" class="swap" [disabled]="busy()" [attr.aria-label]="'Trocar ' + words().partner + ' de ' + card.name" (click)="choose(i)">Trocar</button>
                }
              </div>
            } @else {
              <div class="person partner empty"><span class="hole" aria-hidden="true"></span><span class="note">{{ card.isCurrent ? word('Escolha a parceira na lista', 'Escolha o parceiro na lista') : 'Escolhe depois' }}</span></div>
            }
          </section>
        }
      </div>

      <div class="pick-head">
        <h3 id="kob-final-pick">Quem joga com {{ name(finalists()[chooser()]) }}?</h3>
        <label class="search">
          <og-icon name="search" [size]="16" />
          <input type="search" placeholder="Buscar por nome" aria-label="Buscar atleta por nome" [value]="query()" (input)="onSearch($event)" />
        </label>
      </div>
      @if (loading()) {
        <p class="state" role="status">Carregando atletas da categoria…</p>
      } @else if (failed()) {
        <div class="state" role="alert"><p>Não foi possível carregar os atletas da categoria.</p><button type="button" class="btn" (click)="retry.emit()">Tentar de novo</button></div>
      } @else {
        <div class="options-area" [class.more]="hasMore()">
          <ul #optionsList class="options" aria-labelledby="kob-final-pick" (scroll)="measureOptions()">
            @for (option of options(); track option.id) {
              <li>
                <button
                  type="button"
                  class="option"
                  [attr.data-option]="option.id"
                  [class.selected]="option.id === partners()[chooser()]"
                  [attr.aria-pressed]="option.id === partners()[chooser()]"
                  [attr.aria-disabled]="option.blocked !== null || busy()"
                  (click)="select(option)"
                >
                  <og-avatar [initials]="initialsOf(name(option.id))" [photoUrl]="photos().get(option.id) ?? null" [size]="34" />
                  <span class="who"><span class="name">{{ name(option.id) }}</span><span class="note">{{ optionNote(option) }}</span></span>
                  @if (option.id === partners()[chooser()]) { <og-icon name="check" [size]="18" /> }
                </button>
              </li>
            } @empty {
              <li class="state"><p>{{ word('Nenhuma atleta', 'Nenhum atleta') }} desta categoria com esse nome.</p></li>
            }
          </ul>
        </div>
      }

      @if (error(); as message) {
        <p class="error" role="alert"><og-icon name="alert" [size]="16" />{{ message }}</p>
      }
      <div class="foot">
        <p aria-live="polite" data-summary>{{ summary() }}</p>
        <div class="actions">
          <button type="button" class="btn" [disabled]="busy()" (click)="close()">Voltar</button>
          <button type="button" class="btn primary" data-confirm [attr.aria-disabled]="!ready() || busy()" (click)="confirm()">
            <og-icon name="check" [size]="16" />{{ busy() ? 'Montando…' : 'Confirmar final' }}
          </button>
        </div>
      </div>
    </div>
  `,
  styles: [
    KOB_DIALOG_STYLES,
    KOB_BUTTON_STYLES,
    `
      .dialog { max-width: 820px; }
      h2 { font-size: 21px; margin-bottom: 4px; }
      .cards { display: flex; flex-wrap: wrap; align-items: stretch; gap: 12px; margin-top: 18px; }
      .x { align-self: center; font-size: 20px; color: var(--nx-text-dim); }
      .finalist { flex: 1 1 280px; min-width: 0; box-sizing: border-box; padding: 14px 16px; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); background: var(--nx-surface-1); }
      .finalist.current { border-color: var(--nx-orange-500); }
      .finalist-head { display: flex; flex-wrap: wrap; justify-content: space-between; gap: 4px 10px; margin-bottom: 10px; font-size: 12.5px; color: var(--nx-text-mute); }
      .finalist-head strong { font-weight: 600; }
      .current .finalist-head strong { color: var(--nx-orange-500); }
      .person { display: flex; align-items: center; gap: 12px; min-width: 0; }
      .partner { min-height: 44px; margin-top: 12px; padding-top: 12px; border-top: 1px solid var(--nx-line); }
      .who { flex: 1; min-width: 0; text-align: left; }
      .name { display: block; overflow-wrap: anywhere; font-family: var(--nx-font-display); font-weight: 600; font-size: 14px; color: var(--nx-text); }
      .note { display: block; font-size: 12.5px; line-height: 1.4; color: var(--nx-text-mute); }
      .hole { flex: none; width: 34px; height: 34px; box-sizing: border-box; border: 1px dashed var(--nx-text-dim); border-radius: 50%; }
      .swap { flex: none; min-height: 40px; padding: 0 12px; border: 0; border-radius: var(--nx-r-2); background: transparent; color: var(--nx-orange-500); font-family: var(--nx-font-display); font-weight: 600; font-size: 13px; cursor: pointer; }
      .pick-head { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px 16px; margin-top: 20px; }
      .search { flex: 0 1 280px; display: flex; align-items: center; gap: 8px; height: 44px; box-sizing: border-box; padding: 0 12px; border: 1px solid var(--nx-line-strong); border-radius: var(--nx-r-2); background: var(--nx-surface-1); color: var(--nx-text-mute); }
      .search:focus-within { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
      .search input { flex: 1; min-width: 0; height: 100%; border: 0; outline: 0; background: transparent; color: var(--nx-text); font: inherit; font-size: 14px; }
      .options { display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 300px), 1fr)); gap: 6px; max-height: min(320px, 40vh); padding: 3px; overflow-y: auto; scrollbar-width: thin; scrollbar-color: var(--nx-line-strong) transparent; }
      .options-area { position: relative; margin-top: 12px; }
      /* Há mais gente embaixo: a última linha some aos poucos, em vez de parecer cortada. */
      .options-area::after { content: ''; position: absolute; inset: auto 0 0; height: 56px; background: linear-gradient(to bottom, transparent, var(--nx-surface-0)); opacity: 0; pointer-events: none; transition: opacity var(--nx-d-fast) var(--nx-ease-out); }
      .options-area.more::after { opacity: 1; }
      .option { display: flex; align-items: center; gap: 11px; width: 100%; min-height: 54px; box-sizing: border-box; padding: 7px 12px; border: 1px solid var(--nx-line); border-radius: var(--nx-r-3); background: var(--nx-surface-1); color: var(--nx-text); font-family: inherit; cursor: pointer; }
      .option:hover:not([aria-disabled='true']) { background: var(--nx-surface-2); }
      .option.selected { border-color: var(--nx-orange-500); background: var(--nx-orange-tint); }
      .option.selected > og-icon { color: var(--nx-orange-500); }
      .option[aria-disabled='true'] { cursor: default; }
      .option[aria-disabled='true'] og-avatar { opacity: 0.45; }
      .option[aria-disabled='true'] .name { color: var(--nx-text-dim); }
      .state { display: grid; justify-items: start; gap: 10px; padding: 18px 4px; }
      @media (max-width: 660px) { .x { display: none; } .search { flex: 1 1 100%; } }
    `,
  ],
})
export class KobFinalDialogComponent {
  readonly finalists = input.required<readonly [string, string]>();
  readonly initialPartners = input<KobPartners>([null, null]);
  /** Atletas com inscrição confirmada na categoria. */
  readonly athleteIds = input.required<readonly string[]>();
  readonly placements = input.required<ReadonlyMap<string, KobPlacement>>();
  /** A fase de onde saíram os finalistas e quantos grupos ela teve. */
  readonly decisive = input.required<Pick<KobStageView, 'stage' | 'groupCount'>>();
  readonly hasGroups = input(true);
  readonly names = input.required<KobNames>();
  readonly photos = input.required<KobPhotos>();
  readonly gender = input<KobWordGender>(null);
  /** ", às 16:00 na Quadra 1" */
  readonly schedule = input('');
  readonly isSwap = input(false);
  readonly loading = input(false);
  readonly failed = input(false);
  readonly busy = input(false);
  readonly error = input<string | null>(null);

  readonly confirmed = output<[string, string]>();
  readonly closed = output<void>();
  readonly retry = output<void>();

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
  private readonly injector = inject(Injector);
  private readonly optionsList = viewChild<ElementRef<HTMLElement>>('optionsList');
  protected readonly hasMore = signal(false);
  protected readonly initialsOf = initialsOf;
  protected readonly query = signal('');
  protected readonly partners = linkedSignal<KobPartners>(() => this.initialPartners());
  protected readonly chooser = linkedSignal<0 | 1>(() => (this.initialPartners()[0] && !this.initialPartners()[1] ? 1 : 0));

  protected readonly words = computed(() => kobWords(this.gender()));
  protected readonly title = computed(() => (this.isSwap() ? 'Trocar duplas da final' : 'Montar a final'));
  protected readonly ready = computed(() => this.partners().every((id) => id !== null));

  protected readonly cards = computed(() =>
    this.finalists().map((id, index) => {
      const isCurrent = this.chooser() === index;
      const partnerId = this.partners()[index] ?? null;
      const origin = this.origin(id, index);
      return { id, name: this.name(id), partnerId, isCurrent, origin, status: partnerId ? 'Já escolheu' : isCurrent ? 'Escolhendo agora' : 'Escolhe depois' };
    }),
  );

  protected readonly options = computed(() => {
    const query = normalizeSearch(this.query());
    return kobPartnerChoices({
      categoryTeamIds: this.athleteIds(),
      finalists: this.finalists(),
      chooser: this.chooser(),
      firstPartner: this.partners()[0],
      placements: this.placements(),
    }).filter((option) => normalizeSearch(this.name(option.id)).includes(query));
  });

  protected readonly summary = computed(() => {
    const [first, second] = this.finalists();
    const [firstPartner, secondPartner] = this.partners();
    const missing = this.word('Falta a parceira de', 'Falta o parceiro de');
    if (!firstPartner) return `${missing} ${this.name(first)}, que escolhe primeiro.`;
    if (!secondPartner) return `${missing} ${this.name(second)}.`;
    return `${this.name(first)} / ${this.name(firstPartner)} × ${this.name(second)} / ${this.name(secondPartner)}${this.schedule()}.`;
  });

  constructor() {
    // A lista muda com a busca e com a vez de quem escolhe: remede depois de cada desenho dela.
    afterRenderEffect(() => {
      this.options();
      this.loading();
      this.failed();
      this.measureOptions();
    });
  }

  /** Sobra lista para baixo do que está à vista? */
  protected measureOptions(): void {
    const list = this.optionsList()?.nativeElement;
    this.hasMore.set(list ? list.scrollHeight - list.clientHeight - list.scrollTop > SCROLL_END_TOLERANCE : false);
  }

  /** No grupo único a ordem confirmada manda; entre grupos, cada uma mostra o lugar no seu. */
  private origin(id: string, index: number): string {
    const { stage, groupCount } = this.decisive();
    const placement = groupCount > 1 ? this.placements().get(id) : { stage, groupId: '', place: index + 1 };
    return kobPlacementText(placement, this.gender(), groupCount > 1);
  }

  protected word(female: string, male: string): string {
    return pick(this.gender(), female, male);
  }

  protected name(id: string): string {
    return nameIn(this.names(), id);
  }

  protected placing(id: string): string {
    return kobPlacementText(this.placements().get(id), this.gender(), this.hasGroups());
  }

  protected optionNote(option: KobPartnerChoice): string {
    if (option.blocked === 'other_finalist') return this.word('É a outra finalista', 'É o outro finalista');
    if (option.blocked === 'other_partner') return `Já é ${this.word('a parceira', 'o parceiro')} de ${this.name(this.finalists()[0])}`;
    return this.placing(option.id);
  }

  protected onSearch(event: Event): void {
    this.query.set((event.target as HTMLInputElement).value);
  }

  protected choose(index: number): void {
    this.chooser.set(index === 0 ? 0 : 1);
    this.query.set('');
    // O "Trocar" some ao ser clicado; o foco segue para a lista, em quem está escolhido agora.
    afterNextRender(() => this.focusChoice(), { injector: this.injector });
  }

  private focusChoice(): void {
    const find = (selector: string) => this.host.querySelector<HTMLElement>(selector);
    (find('.option.selected') ?? find(".option:not([aria-disabled='true'])") ?? find('input[type="search"]'))?.focus();
  }

  protected select(option: KobPartnerChoice): void {
    if (option.blocked || this.busy()) return;
    this.query.set('');
    if (this.chooser() === 1) {
      this.partners.set([this.partners()[0], option.id]);
      return;
    }
    if (option.id !== this.partners()[0]) this.partners.set([option.id, null]);
    this.chooser.set(1);
  }

  protected confirm(): void {
    const [first, second] = this.partners();
    if (first && second && !this.busy()) this.confirmed.emit([first, second]);
  }

  protected close(): void {
    if (!this.busy()) this.closed.emit();
  }
}
