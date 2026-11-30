import {
  ChangeDetectionStrategy,
  Component,
  computed,
  effect,
  input,
  OnDestroy,
  output,
  signal,
} from '@angular/core';
import { environment } from '../../../environments/environment';
import { organizerFirestore } from '../data/firestore';
import type { TournamentMatch } from '../data/matches-repository';
import { fetchProfileDisplays, fetchTeamsByIds, teamMemberIds } from '../data/teams-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { OgIconComponent } from '../ui/icon.component';
import { PODIO_LAYOUTS, loadPodioPhotos, renderPodioPng, type PodioLayout } from './podio-card';
import {
  buildPodioCard,
  matchLabelsByTeam,
  podioFileName,
  podiumOf,
  type PodioCard,
  type PodioTeamSource,
} from './podio';

interface RenderedCard {
  layout: PodioLayout;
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

/** Elenco (nome + foto) das equipes do pódio — `teams` e `public_profiles`, como no telão. */
async function fetchPodioSources(teamIds: readonly string[]): Promise<Map<string, PodioTeamSource>> {
  const projectId = environment.firebase.projectId;
  if (!projectId || teamIds.length === 0) return new Map();
  const db = organizerFirestore();
  const teams = await fetchTeamsByIds(db, projectId, teamIds);
  const profiles = await fetchProfileDisplays(db, [...teams.values()].flatMap((t) => teamMemberIds(t)));
  const out = new Map<string, PodioTeamSource>();
  for (const [id, team] of teams) {
    out.set(id, {
      teamName: team.teamName,
      members: teamMemberIds(team).map((uid) => ({
        name: profiles.get(uid)?.name ?? '',
        photoUrl: profiles.get(uid)?.photoUrl ?? null,
      })),
    });
  }
  return out;
}

/**
 * "Compartilhar pódio" de UMA categoria: as três artes (Pódio, Campeões, Classificação) geradas
 * de uma vez, para o organizador escolher a que posta. Mesmo envio do Stories das inscritas: no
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
        <div class="og-podio-frame">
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
            <h2 id="og-podio-title" class="og-podio-title">{{ categoryName() }}</h2>
            <p class="og-podio-sub">{{ tournament().name }}</p>
          </div>
          <button type="button" class="og-podio-close" aria-label="Fechar" (click)="closed.emit()">
            <og-icon name="close" [size]="16" />
          </button>
        </header>

        <div class="og-podio-body">
          @if (!podium()) {
            <p class="og-podio-empty">
              O pódio aparece aqui quando a final desta categoria tiver um vencedor registrado.
            </p>
          } @else {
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
                  <span class="og-podio-thumb">
                    @if (thumbOf(option.id); as url) {
                      <img [src]="url" alt="" />
                    }
                  </span>
                  <span class="og-podio-layout-name">{{ option.label }}</span>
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
            <span class="og-podio-size">1080 × 1920 · Stories</span>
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
      aspect-ratio: 9 / 16;
      overflow: hidden;
      border-radius: 16px;
      background: #050505;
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
  readonly categoryId = input.required<string>();
  readonly categoryName = input.required<string>();
  readonly matches = input.required<readonly TournamentMatch[]>();
  readonly closed = output<void>();

  protected readonly layouts = PODIO_LAYOUTS;
  protected readonly canShareFiles = supportsFileShare();
  protected readonly layout = signal<PodioLayout>('podio');

  protected readonly podium = computed(() => podiumOf(this.matches(), this.categoryId()));
  private readonly sources = signal<ReadonlyMap<string, PodioTeamSource>>(new Map());
  protected readonly card = computed<PodioCard | null>(() => {
    const podium = this.podium();
    if (!podium) return null;
    return buildPodioCard(this.tournament(), this.categoryName(), podium, this.sources(), matchLabelsByTeam(this.matches()));
  });

  protected readonly renders = signal<readonly RenderedCard[]>([]);
  protected readonly rendering = signal(true);
  protected readonly busy = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly current = computed(() => this.renders().find((r) => r.layout === this.layout()) ?? null);
  protected readonly locked = computed(() => this.rendering() || this.busy() || this.current() == null);
  protected readonly placesSummary = computed(() =>
    (this.card()?.places ?? []).flatMap((p) => p.teams.map((t) => ({ place: p.place, label: t.label }))),
  );
  protected readonly hasThird = computed(() => this.placesSummary().some((r) => r.place === 3));

  /** Descarta desenho/busca em voo quando os dados mudam ou o diálogo fecha. */
  private generation = 0;

  constructor() {
    effect(() => {
      const ids = this.podium()?.places.flatMap((p) => p.teamIds) ?? [];
      void this.loadSources(ids);
    });
    effect(() => {
      const card = this.card();
      if (card) void this.render(card, ++this.generation);
    });
  }

  ngOnDestroy(): void {
    this.generation++;
    for (const r of this.renders()) URL.revokeObjectURL(r.url);
  }

  protected thumbOf(layout: PodioLayout): string | null {
    return this.renders().find((r) => r.layout === layout)?.url ?? null;
  }

  private async loadSources(teamIds: readonly string[]): Promise<void> {
    if (teamIds.length === 0) return;
    try {
      this.sources.set(await fetchPodioSources(teamIds));
    } catch {
      // Sem os perfis a arte sai com os nomes que a partida gravou e sem fotos — ainda serve.
      this.error.set('Não foi possível carregar as fotos dos atletas. A arte sai com as iniciais.');
    }
  }

  private async render(card: PodioCard, generation: number): Promise<void> {
    this.rendering.set(true);
    const out: RenderedCard[] = [];
    try {
      const photos = await loadPodioPhotos(card);
      for (const option of PODIO_LAYOUTS) {
        if (generation !== this.generation) break;
        const blob = await renderPodioPng(card, option.id, photos);
        if (!blob) throw new Error('canvas sem PNG');
        out.push({
          layout: option.id,
          url: URL.createObjectURL(blob),
          file: new File([blob], podioFileName(card, option.id), { type: 'image/png' }),
        });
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
