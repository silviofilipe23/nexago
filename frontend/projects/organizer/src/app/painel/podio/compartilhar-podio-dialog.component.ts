import {
  ChangeDetectionStrategy,
  Component,
  computed,
  effect,
  input,
  linkedSignal,
  OnDestroy,
  output,
  signal,
  untracked,
} from '@angular/core';
import { isKingOfBeachCategory } from '../data/kob-category';
import { kobWords } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgIconComponent } from '../ui/icon.component';
import {
  PODIO_FORMATS,
  PODIO_LAYOUTS,
  loadPodioPhotos,
  renderPodioPng,
  type PodioFormat,
  type PodioLayout,
} from './podio-card';
import {
  buildPodioCard,
  matchLabelsByTeam,
  podioFileName,
  podiumOf,
  type PodioCard,
  type PodioTeamSource,
} from './podio';
import { kobGenderOf } from './kob-podio-view';
import { fetchCategory, fetchPodioSources, needsFreshKobCategory } from './podio-sources';

interface RenderedCard {
  /** Categoria da arte: trocar de categoria não pode mostrar a arte da anterior na prévia. */
  categoryId: string;
  layout: PodioLayout;
  format: PodioFormat;
  url: string;
  file: File;
}

/** Folha nativa com arquivo: celular, Safari e Chrome/Edge no Windows. No Chrome de Mac/Linux
 *  não existe, e aí sobra o download. */
function supportsFileShare(): boolean {
  try {
    return (
      typeof navigator !== 'undefined' &&
      typeof navigator.canShare === 'function' &&
      navigator.canShare({ files: [new File([new Blob()], 'podio.png', { type: 'image/png' })] })
    );
  } catch {
    return false;
  }
}

/** Categoria que o diálogo oferece. */
export interface PodioCategoryOption {
  id: string;
  name: string;
}

const FORMATS: readonly PodioFormat[] = ['stories', 'feed'];

/**
 * "Compartilhar pódio": as três artes (Pódio, Campeões, Classificação) nos dois formatos
 * (Stories 9:16 e Feed 4:5), geradas de uma vez, para o organizador escolher a que posta.
 *
 * Aberto da aba Chave, recebe só aquela categoria. Da visão geral do torneio, recebe todas: o
 * seletor lista cada uma, e as que ainda não têm a Final decidida aparecem desabilitadas. Mesmo envio do Stories das inscritas: no
 * celular a folha nativa (Instagram aparece como destino); no computador, baixar o PNG.
 *
 * As artes são geradas ao abrir, não no clique: o Safari só abre a folha nativa se o
 * `navigator.share` sair no mesmo gesto, sem esperar o desenho.
 */
@Component({
  selector: 'og-compartilhar-podio-dialog',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: {
    '(click)': 'closed.emit()',
    '(document:keydown.escape)': 'closed.emit()',
  },
  template: `
    <div
      class="og-podio"
      role="dialog"
      aria-modal="true"
      aria-labelledby="og-podio-title"
      (click)="$event.stopPropagation()"
    >
      <div class="og-podio-preview">
        <div class="og-podio-frame" [class.feed]="format() === 'feed'">
          @if (current(); as shown) {
            <img [src]="shown.url" [alt]="'Arte do pódio · ' + categoryName()" />
          } @else {
            <div class="og-podio-skeleton" aria-hidden="true"></div>
          }
        </div>
      </div>

      <div class="og-podio-side">
        <header class="og-podio-head">
          <div class="og-podio-head-text">
            <span class="og-podio-kicker">Compartilhar pódio</span>
            <h2 id="og-podio-title" class="og-podio-title">{{ categoryName() || 'Pódio' }}</h2>
            <p class="og-podio-sub">{{ tournament().name }}</p>
          </div>
          <button type="button" class="og-podio-close" aria-label="Fechar" (click)="closed.emit()">
            <og-icon name="close" [size]="16" />
          </button>
        </header>

        <div class="og-podio-body">
          @if (categories().length > 1) {
            <span class="og-podio-label">Categoria</span>
            <div class="og-podio-cats" role="radiogroup" aria-label="Categoria do pódio">
              @for (option of categoryOptions(); track option.id) {
                <button
                  type="button"
                  role="radio"
                  class="og-podio-chip"
                  [class.active]="option.id === categoryId()"
                  [attr.aria-checked]="option.id === categoryId()"
                  [disabled]="!option.ready"
                  [title]="option.ready ? option.name : option.name + ' · final pendente'"
                  (click)="selectCategory(option.id)"
                >
                  {{ option.name }}
                  @if (!option.ready) {
                    <span class="og-podio-chip-note">final pendente</span>
                  }
                </button>
              }
            </div>
          }

          @if (!podium()) {
            <p class="og-podio-empty">
              {{
                categories().length > 1
                  ? 'Nenhuma categoria tem a final decidida ainda. O pódio aparece aqui quando a final de uma categoria tiver um vencedor registrado.'
                  : 'O pódio aparece aqui quando a final desta categoria tiver um vencedor registrado.'
              }}
            </p>
          } @else {
            <span class="og-podio-label">Formato</span>
            <div class="og-podio-formats" role="radiogroup" aria-label="Formato da arte">
              @for (f of formats; track f) {
                <button
                  type="button"
                  role="radio"
                  class="og-podio-chip"
                  [class.active]="f === format()"
                  [attr.aria-checked]="f === format()"
                  (click)="format.set(f)"
                >
                  <span class="og-podio-format-shape" [class.feed]="f === 'feed'" aria-hidden="true"></span>
                  {{ formatLabel(f) }}
                </button>
              }
            </div>

            <span class="og-podio-label">Layout</span>
            <div class="og-podio-layouts" role="radiogroup" aria-label="Layout da arte">
              @for (option of layouts; track option.id) {
                <button
                  type="button"
                  role="radio"
                  class="og-podio-layout"
                  [class.active]="option.id === layout()"
                  [attr.aria-checked]="option.id === layout()"
                  (click)="layout.set(option.id)"
                >
                  <span class="og-podio-thumb" [class.feed]="format() === 'feed'">
                    @if (thumbOf(option.id); as url) {
                      <img [src]="url" alt="" />
                    }
                  </span>
                  <span class="og-podio-layout-name">{{ option.id === 'campeoes' && athleteTitle() ? athleteTitle() : option.label }}</span>
                  <span class="og-podio-layout-hint">{{ option.hint }}</span>
                </button>
              }
            </div>

            @if (placesSummary().length > 0) {
              <span class="og-podio-label">Na arte</span>
              <ol class="og-podio-places">
                @for (row of placesSummary(); track $index) {
                  <li>
                    <span class="og-podio-place-n" [attr.data-place]="row.place">{{ row.place }}º</span>
                    <span class="og-podio-place-name">{{ row.label }}</span>
                  </li>
                }
              </ol>
              @if (!hasThird()) {
                <p class="og-podio-note">Sem 3º lugar definido — a arte sai só com campeão e vice.</p>
              }
            }
          }

          @if (error(); as message) {
            <p class="og-podio-error" role="alert">{{ message }}</p>
          }
        </div>

        @if (podium()) {
          <footer class="og-podio-actions">
            @if (canShareFiles) {
              <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="locked()" (click)="share()">
                <og-icon name="share" [size]="14" />Compartilhar
              </button>
              <button type="button" class="og-mini-btn" [disabled]="locked()" (click)="download()">
                <og-icon name="download" [size]="14" />Baixar PNG
              </button>
            } @else {
              <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="locked()" (click)="download()">
                <og-icon name="download" [size]="14" />Baixar PNG
              </button>
            }
            <span class="og-podio-size">{{ formatCaption() }}</span>
          </footer>
        }
      </div>
    </div>
  `,
  styles: `
    :host {
      position: fixed;
      inset: 0;
      z-index: 60;
      display: grid;
      place-items: center;
      padding: 20px;
      background: rgba(7, 7, 8, 0.66);
      backdrop-filter: blur(4px);
    }
    .og-podio {
      width: min(920px, 100%);
      height: min(760px, calc(100dvh - 40px));
      display: grid;
      grid-template-columns: 420px minmax(0, 1fr);
      overflow: hidden;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      box-shadow: 0 40px 100px rgba(0, 0, 0, 0.5);
    }
    .og-podio-preview {
      display: grid;
      place-items: center;
      padding: 24px;
      min-height: 0;
      background: #0b0b0d;
      border-right: 1px solid var(--nx-line);
    }
    .og-podio-frame {
      height: min(100%, 632px);
      max-width: 100%;
      aspect-ratio: 9 / 16;
      overflow: hidden;
      border-radius: 16px;
      background: #050505;
    }
    .og-podio-frame.feed {
      height: auto;
      width: min(100%, 372px);
      aspect-ratio: 4 / 5;
    }
    .og-podio-frame img,
    .og-podio-skeleton {
      display: block;
      width: 100%;
      height: 100%;
    }
    .og-podio-skeleton {
      background: linear-gradient(180deg, var(--nx-surface-1), var(--nx-surface-0));
    }
    .og-podio-side {
      display: flex;
      flex-direction: column;
      min-width: 0;
      min-height: 0;
    }
    .og-podio-head {
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 16px;
      padding: 24px 28px 18px;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-podio-head-text {
      min-width: 0;
    }
    .og-podio-kicker,
    .og-podio-label {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 600;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-podio-title {
      margin: 6px 0 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 22px;
      line-height: 1.2;
    }
    .og-podio-sub {
      margin: 4px 0 0;
      font-size: 13px;
      color: var(--nx-text-dim);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-podio-close {
      flex: none;
      width: 32px;
      height: 32px;
      display: grid;
      place-items: center;
      border: 1px solid var(--nx-line);
      border-radius: 50%;
      background: none;
      color: var(--nx-text-dim);
      cursor: pointer;
    }
    .og-podio-body {
      flex: 1;
      min-height: 0;
      overflow-y: auto;
      padding: 20px 28px;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }
    .og-podio-layouts {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 10px;
      margin-bottom: 8px;
    }
    .og-podio-layout {
      display: flex;
      flex-direction: column;
      gap: 4px;
      padding: 8px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-0);
      color: inherit;
      text-align: left;
      cursor: pointer;
    }
    .og-podio-layout.active {
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 1px var(--nx-orange-500);
    }
    .og-podio-thumb {
      display: block;
      aspect-ratio: 9 / 16;
      border-radius: 8px;
      overflow: hidden;
      background: #050505;
      margin-bottom: 4px;
    }
    .og-podio-thumb.feed {
      aspect-ratio: 4 / 5;
    }
    .og-podio-thumb img {
      display: block;
      width: 100%;
      height: 100%;
    }
    .og-podio-layout-name {
      font-weight: 700;
      font-size: 13px;
    }
    .og-podio-layout-hint {
      font-size: 11px;
      line-height: 1.3;
      color: var(--nx-text-dim);
    }
    .og-podio-cats,
    .og-podio-formats {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin-bottom: 8px;
    }
    .og-podio-chip {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      min-height: 34px;
      padding: 6px 14px;
      border: 1px solid var(--nx-line);
      border-radius: 999px;
      background: var(--nx-surface-0);
      color: inherit;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      font-weight: 600;
      cursor: pointer;
    }
    .og-podio-chip.active {
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 1px var(--nx-orange-500);
    }
    .og-podio-chip:disabled {
      cursor: not-allowed;
      opacity: 0.5;
    }
    .og-podio-chip-note {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 500;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-podio-format-shape {
      width: 9px;
      height: 16px;
      border: 1.5px solid currentColor;
      border-radius: 2px;
    }
    .og-podio-format-shape.feed {
      width: 12px;
      height: 15px;
    }
    .og-podio-places {
      list-style: none;
      margin: 0 0 4px;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .og-podio-places li {
      display: flex;
      align-items: baseline;
      gap: 10px;
      font-size: 13px;
    }
    .og-podio-place-n {
      flex: none;
      width: 28px;
      font-family: var(--nx-font-mono);
      font-weight: 700;
    }
    .og-podio-place-n[data-place='1'] {
      color: #f4c543;
    }
    .og-podio-place-n[data-place='2'] {
      color: #c9ccd3;
    }
    .og-podio-place-n[data-place='3'] {
      color: #c8804a;
    }
    .og-podio-place-name {
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-podio-note,
    .og-podio-empty {
      margin: 0;
      font-size: 12.5px;
      line-height: 1.45;
      color: var(--nx-text-dim);
    }
    .og-podio-error {
      margin: 0;
      font-size: 12.5px;
      color: var(--nx-live);
    }
    .og-podio-actions {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 10px;
      padding: 16px 28px 22px;
      border-top: 1px solid var(--nx-line);
    }
    .og-podio-size {
      margin-left: auto;
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      color: var(--nx-text-dim);
    }
    @media (max-width: 760px) {
      :host {
        padding: 0;
      }
      .og-podio {
        width: 100%;
        height: 100dvh;
        border-radius: 0;
        grid-template-columns: 1fr;
        grid-template-rows: minmax(0, 46%) minmax(0, 1fr);
      }
      .og-podio-preview {
        padding: 14px;
        border-right: none;
        border-bottom: 1px solid var(--nx-line);
      }
      .og-podio-head,
      .og-podio-body,
      .og-podio-actions {
        padding-left: 18px;
        padding-right: 18px;
      }
    }
  `,
})
export class OgCompartilharPodioDialogComponent implements OnDestroy {
  readonly tournament = input.required<OrganizerTournament>();
  /** Categorias oferecidas — uma (aba Chave) ou todas (visão geral). */
  readonly categories = input.required<readonly PodioCategoryOption[]>();
  /** Categoria aberta de início; sem ela (ou sem pódio nela), a primeira que tem pódio. */
  readonly initialCategoryId = input<string | null>(null);
  readonly matches = input.required<readonly TournamentMatch[]>();
  readonly closed = output<void>();

  protected readonly layouts = PODIO_LAYOUTS;
  protected readonly formats = FORMATS;
  protected readonly canShareFiles = supportsFileShare();
  protected readonly layout = signal<PodioLayout>('podio');
  protected readonly format = signal<PodioFormat>('stories');

  protected readonly categoryOptions = computed(() =>
    this.categories().map((c) => ({ ...c, ready: podiumOf(this.matches(), c.id) != null })),
  );
  protected readonly categoryId = linkedSignal<string>(() => {
    const options = this.categoryOptions();
    const initial = options.find((c) => c.id === this.initialCategoryId());
    if (initial?.ready) return initial.id;
    return options.find((c) => c.ready)?.id ?? initial?.id ?? options[0]?.id ?? '';
  });
  protected readonly categoryName = computed(() => this.categories().find((c) => c.id === this.categoryId())?.name ?? '');
  protected readonly formatCaption = computed(() => PODIO_FORMATS[this.format()].caption);

  /** Categorias relidas: o torneio recebido pode ser de antes da final do Rei/Rainha. */
  private readonly freshCategories = signal<ReadonlyMap<string, OrganizerTournamentCategory>>(new Map());
  private readonly category = computed(
    () =>
      this.freshCategories().get(this.categoryId()) ??
      this.tournament().categories.find((c) => c.id === this.categoryId()) ??
      null,
  );
  /** "Rainha da Praia" quando o pódio é de atletas; `null` nas outras modalidades. */
  protected readonly athleteTitle = computed(() => {
    const category = this.category();
    return category && isKingOfBeachCategory(category) ? kobWords(kobGenderOf(category.gender)).fullTitle : null;
  });
  protected readonly podium = computed(() =>
    podiumOf(this.matches(), this.categoryId(), this.category()?.kobOps?.final ?? null),
  );
  private readonly sources = signal<ReadonlyMap<string, PodioTeamSource>>(new Map());
  protected readonly card = computed<PodioCard | null>(() => {
    const podium = this.podium();
    if (!podium) return null;
    return buildPodioCard(this.tournament(), this.categoryName(), podium, this.sources(), matchLabelsByTeam(this.matches()), {
      ...(this.athleteTitle() ? { championTitle: this.athleteTitle()!, emptyLabel: 'Atleta' } : {}),
    });
  });

  protected readonly renders = signal<readonly RenderedCard[]>([]);
  protected readonly rendering = signal(true);
  protected readonly busy = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly current = computed(
    () =>
      this.renders().find(
        (r) => r.categoryId === this.categoryId() && r.layout === this.layout() && r.format === this.format(),
      ) ?? null,
  );
  protected readonly locked = computed(() => this.rendering() || this.busy() || this.current() == null);
  protected readonly placesSummary = computed(() =>
    (this.card()?.places ?? []).flatMap((p) => p.teams.map((t) => ({ place: p.place, label: t.label }))),
  );
  protected readonly hasThird = computed(() => this.placesSummary().some((r) => r.place === 3));

  /** Descarta desenho/busca em voo quando os dados mudam ou o diálogo fecha. */
  private generation = 0;

  constructor() {
    effect(() => {
      const category = this.category();
      if (category && !untracked(this.freshCategories).has(category.id) && needsFreshKobCategory(this.matches(), category)) {
        void this.reloadCategory(category);
      }
    });
    effect(() => {
      const ids = this.podium()?.places.flatMap((p) => p.teamIds) ?? [];
      void this.loadSources(ids);
    });
    effect(() => {
      const card = this.card();
      if (card) void this.render(card, untracked(() => this.categoryId()), ++this.generation);
    });
  }

  ngOnDestroy(): void {
    this.generation++;
    for (const r of this.renders()) URL.revokeObjectURL(r.url);
  }

  protected thumbOf(layout: PodioLayout): string | null {
    return (
      this.renders().find((r) => r.categoryId === this.categoryId() && r.layout === layout && r.format === this.format())
        ?.url ?? null
    );
  }

  protected formatLabel(format: PodioFormat): string {
    return format === 'feed' ? 'Feed 4:5' : 'Stories 9:16';
  }

  protected selectCategory(id: string): void {
    if (id === this.categoryId()) return;
    this.error.set(null);
    this.categoryId.set(id);
  }

  /** Uma releitura por categoria: marca antes de buscar, para o efeito não repetir a leitura. */
  private async reloadCategory(category: OrganizerTournamentCategory): Promise<void> {
    this.freshCategories.update((current) => new Map([...current, [category.id, category]]));
    try {
      const fresh = await fetchCategory(this.tournament().id, category.id);
      if (fresh) this.freshCategories.update((current) => new Map([...current, [category.id, fresh]]));
    } catch {
      this.error.set('Não foi possível carregar o 3º lugar. Feche e abra de novo para tentar outra vez.');
    }
  }

  /** Soma ao mapa em vez de trocar: trocar de categoria e voltar não busca de novo, e uma
   *  resposta atrasada da categoria anterior não apaga a da atual. */
  private async loadSources(teamIds: readonly string[]): Promise<void> {
    const known = untracked(() => this.sources());
    const missing = teamIds.filter((id) => !known.has(id));
    if (missing.length === 0) return;
    try {
      const fetched = await fetchPodioSources(missing);
      this.sources.update((current) => new Map([...current, ...fetched]));
    } catch {
      // Sem os perfis a arte sai com os nomes que a partida gravou e sem fotos — ainda serve.
      this.error.set('Não foi possível carregar as fotos dos atletas. A arte sai com as iniciais.');
    }
  }

  private async render(card: PodioCard, categoryId: string, generation: number): Promise<void> {
    this.rendering.set(true);
    const out: RenderedCard[] = [];
    try {
      const photos = await loadPodioPhotos(card);
      for (const format of FORMATS) {
        for (const option of PODIO_LAYOUTS) {
          if (generation !== this.generation) break;
          const blob = await renderPodioPng(card, option.id, format, photos);
          if (!blob) throw new Error('canvas sem PNG');
          out.push({
            categoryId,
            layout: option.id,
            format,
            url: URL.createObjectURL(blob),
            file: new File([blob], podioFileName(card, option.id, format), { type: 'image/png' }),
          });
        }
      }
      if (generation !== this.generation) {
        for (const r of out) URL.revokeObjectURL(r.url);
        return;
      }
      const previous = this.renders();
      this.renders.set(out);
      for (const r of previous) URL.revokeObjectURL(r.url);
    } catch {
      for (const r of out) URL.revokeObjectURL(r.url);
      if (generation === this.generation) this.error.set('Não foi possível gerar a arte. Feche e abra de novo.');
    } finally {
      if (generation === this.generation) this.rendering.set(false);
    }
  }

  /** `navigator.share` sai antes de qualquer `await` — o Safari recusa a folha fora do gesto. */
  protected async share(): Promise<void> {
    const shown = this.current();
    if (!shown || this.locked()) return;
    this.error.set(null);
    this.busy.set(true);
    try {
      await navigator.share({ files: [shown.file] });
    } catch (error) {
      // Fechar a folha nativa sem escolher nada dispara AbortError — não é falha.
      if (!(error instanceof DOMException && error.name === 'AbortError')) {
        this.error.set('Não foi possível abrir o compartilhamento. Baixe o PNG e poste pelo app de fotos.');
      }
    } finally {
      this.busy.set(false);
    }
  }

  protected download(): void {
    const shown = this.current();
    if (!shown || this.locked()) return;
    const a = document.createElement('a');
    a.href = shown.url;
    a.download = shown.file.name;
    a.click();
  }
}
