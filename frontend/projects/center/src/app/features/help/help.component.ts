import { ChangeDetectionStrategy, Component, ElementRef, computed, inject, input, linkedSignal, signal, viewChild } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { CenterContextService } from '../../core/center-context.service';
import { canAccessArea } from '../../domain/roles';
import { IconComponent } from '../../ui/icon.component';
import { PageHeaderComponent } from '../../ui/kit';
import { HELP_GROUPS, HELP_SECTIONS, HELP_SUGGESTIONS, type HelpGroup, type HelpSection } from './help-content';
import { countTopics, highlightParts, searchHelp } from '@nexago/help-docs';

type GroupFilter = HelpGroup | 'all';

/** Texto com as palavras da busca destacadas (sem `innerHTML`). */
@Component({
  selector: 'ct-hl',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `@for (p of parts(); track $index) {@if (p.match) {<mark>{{ p.text }}</mark>} @else {{{ p.text }}}}`,
  styles: `mark { background: var(--nx-orange-tint); color: var(--nx-orange-400); border-radius: 3px; padding: 0 1px; }`,
})
export class HighlightComponent {
  readonly text = input.required<string>();
  readonly query = input('');
  protected readonly parts = computed(() => highlightParts(this.text(), this.query()));
}

/**
 * Documentação do portal (`/centro/:id/ajuda`): descreve cada tela e o que dá para fazer nela,
 * com busca sem acento, filtro por grupo e atalho para abrir a tela quando o papel permite.
 * A busca fica na URL (`?q=`) para dar para mandar o link de uma resposta.
 */
@Component({
  selector: 'ct-help',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PageHeaderComponent, IconComponent, RouterLink, HighlightComponent],
  host: { '(document:keydown)': 'onKey($event)' },
  template: `
    <ct-page-header title="Documentação" [subtitle]="totalLabel" />
    <div class="page">
      <section class="search ct-card">
        <label class="box" [class.filled]="query()">
          <ct-icon name="search" [size]="18" />
          <input #searchInput type="search" class="field" aria-label="Buscar na documentação" autocomplete="off"
            placeholder="Buscar: matrícula, Pix, chamada, lista de espera…" [value]="query()" (input)="setQuery(value($event))" />
          @if (query()) {
            <button type="button" class="clear" aria-label="Limpar busca" (click)="setQuery(''); focusSearch()"><ct-icon name="x" [size]="13" /></button>
          } @else {
            <kbd aria-hidden="true">/</kbd>
          }
        </label>
        @if (!query()) {
          <div class="ct-row ct-wrap sugs">
            <span class="ct-kick">Mais buscados</span>
            @for (s of suggestions; track s) {
              <button type="button" class="ct-chip" (click)="setQuery(s)">{{ s }}</button>
            }
          </div>
        }
        <div class="ct-row ct-wrap filters">
          <div class="ct-filter-bar" role="group" aria-label="Grupo">
            @for (g of groupOptions; track g.value) {
              <button type="button" class="ct-chip" [class.active]="group() === g.value" [attr.aria-pressed]="group() === g.value" (click)="group.set(g.value)">{{ g.label }}</button>
            }
          </div>
          <span class="ct-grow"></span>
          <button type="button" class="ct-chip" [class.active]="onlyMine()" [attr.aria-pressed]="onlyMine()" (click)="onlyMine.set(!onlyMine())">
            <ct-icon name="shield" [size]="13" /> Só o que eu acesso
          </button>
        </div>
        <div class="ct-mono count" aria-live="polite">{{ resultLabel() }}</div>
      </section>

      @if (hits().length) {
        <div class="layout">
          <nav class="toc" aria-label="Índice da documentação">
            <div class="ct-kick">Nesta página</div>
            @for (h of hits(); track h.section.id) {
              <button type="button" class="toc-item" (click)="scrollTo(h.section.id)">
                <ct-icon [name]="h.section.icon" [size]="14" />
                <span class="ct-grow">{{ h.section.title }}</span>
                @if (query()) {
                  <span class="ct-mono">{{ h.topics.length }}</span>
                }
              </button>
            }
          </nav>

          <div class="docs">
            @for (h of hits(); track h.section.id) {
              <article class="ct-card doc" [id]="'doc-' + h.section.id">
                <header class="doc-head">
                  <span class="ic"><ct-icon [name]="h.section.icon" [size]="18" /></span>
                  <div class="ct-grow">
                    <div class="ct-kick">{{ groupLabel(h.section.group) }}</div>
                    <h2><ct-hl [text]="h.section.title" [query]="query()" /></h2>
                  </div>
                  @if (linkOf(h.section); as link) {
                    <a class="ct-mini-btn" [routerLink]="link">Abrir tela <ct-icon name="chevron" [size]="12" /></a>
                  } @else if (h.section.area && !canOpen(h.section)) {
                    <span class="ct-tag">Fora do seu papel</span>
                  }
                </header>
                <p class="summary"><ct-hl [text]="h.section.summary" [query]="query()" /></p>
                <div class="roles ct-mono"><ct-icon name="users" [size]="12" /> {{ h.section.roles }}</div>
                <div class="topics">
                  @for (t of h.topics; track t.id) {
                    <section class="topic">
                      <h3><ct-hl [text]="t.title" [query]="query()" /></h3>
                      <p><ct-hl [text]="t.body" [query]="query()" /></p>
                      @if (t.steps?.length) {
                        <ol>
                          @for (s of t.steps; track $index) {
                            <li><ct-hl [text]="s" [query]="query()" /></li>
                          }
                        </ol>
                      }
                    </section>
                  }
                </div>
              </article>
            }
          </div>
        </div>
      } @else {
        <div class="ct-card ct-empty">
          <div class="ct-disp">Nada encontrado para “{{ query() }}”</div>
          <p>Tente outra palavra ou um termo mais curto (ex.: “trancar” em vez de “trancamento de matrícula”) e confira os filtros acima.</p>
          <button type="button" class="ct-mini-btn" (click)="reset()">Limpar busca e filtros</button>
        </div>
      }
    </div>
  `,
  styles: `
    .page { padding: 20px var(--ct-gutter) 32px; display: flex; flex-direction: column; gap: 16px; }
    .search { display: flex; flex-direction: column; gap: 12px; }
    .box { display: flex; align-items: center; gap: 10px; height: 48px; padding: 0 14px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); border: 1px solid var(--nx-line-strong); color: var(--nx-text-dim); cursor: text; }
    .box:focus-within { border-color: var(--nx-orange-500); box-shadow: 0 0 0 3px var(--nx-orange-tint); }
    .field { flex: 1; min-width: 0; height: 100%; background: none; border: 0; outline: 0; color: var(--nx-text); font: 500 15px var(--nx-font-ui); }
    .field::-webkit-search-cancel-button { display: none; }
    .clear { width: 26px; height: 26px; border-radius: 8px; border: 0; background: var(--nx-surface-2); color: var(--nx-text-mute); display: grid; place-items: center; cursor: pointer; }
    kbd { font: 600 11px var(--nx-font-mono); padding: 2px 7px; border-radius: 6px; border: 1px solid var(--nx-line-strong); color: var(--nx-text-dim); }
    .sugs, .filters { gap: 8px; align-items: center; }
    .count { color: var(--nx-text-dim); font-size: 11px; }
    .layout { display: grid; grid-template-columns: 220px minmax(0, 1fr); gap: 16px; align-items: start; }
    .toc { position: sticky; top: 16px; display: flex; flex-direction: column; gap: 2px; max-height: calc(100vh - 32px); overflow-y: auto; }
    .toc .ct-kick { padding: 0 10px 8px; }
    .toc-item { display: flex; align-items: center; gap: 8px; padding: 7px 10px; border-radius: var(--nx-r-2); border: 0; background: none; color: var(--nx-text-mute); font: 500 13px var(--nx-font-ui); text-align: left; cursor: pointer; }
    .toc-item:hover, .toc-item:focus-visible { background: var(--nx-surface-1); color: var(--nx-text); }
    .docs { display: flex; flex-direction: column; gap: 14px; min-width: 0; }
    .doc { scroll-margin-top: 16px; display: flex; flex-direction: column; gap: 10px; }
    .doc-head { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
    .ic { width: 38px; height: 38px; border-radius: 11px; display: grid; place-items: center; background: var(--nx-orange-tint); color: var(--nx-orange-400); flex: none; }
    h2 { margin: 3px 0 0; font: 800 18px var(--nx-font-display); letter-spacing: -0.02em; color: var(--nx-text); }
    .summary { margin: 0; font-size: 13.5px; line-height: 1.55; color: var(--nx-text-mute); }
    .roles { display: flex; align-items: center; gap: 6px; font-size: 10.5px; color: var(--nx-text-dim); }
    .topics { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 10px; margin-top: 4px; }
    .topic { padding: 12px 14px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); border: 1px solid var(--nx-line); }
    h3 { margin: 0 0 4px; font: 700 13.5px var(--nx-font-display); color: var(--nx-text); }
    .topic p { margin: 0; font-size: 12.5px; line-height: 1.55; color: var(--nx-text-mute); }
    ol { margin: 8px 0 0; padding-left: 18px; font-size: 12.5px; line-height: 1.55; color: var(--nx-text-mute); }
    .ct-empty p { max-width: 460px; margin: 8px auto 14px; }
    @media (max-width: 900px) { .layout { grid-template-columns: 1fr; } .toc { display: none; } }
  `,
})
export class HelpComponent {
  readonly centerId = input.required<string>();
  /** `?q=` da URL. */
  readonly q = input<string | undefined>('');

  private readonly ctx = inject(CenterContextService);
  private readonly router = inject(Router);
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly searchInput = viewChild<ElementRef<HTMLInputElement>>('searchInput');

  protected readonly suggestions = HELP_SUGGESTIONS;
  protected readonly groupOptions: { value: GroupFilter; label: string }[] = [{ value: 'all', label: 'Tudo' }, ...HELP_GROUPS];
  protected readonly totalLabel = 'Como funciona cada tela do portal do centro, por papel';

  protected readonly query = linkedSignal(() => this.q() ?? '');
  protected readonly group = signal<GroupFilter>('all');
  protected readonly onlyMine = signal(false);

  protected readonly hits = computed(() => {
    const group = this.group();
    const onlyMine = this.onlyMine();
    const pool = HELP_SECTIONS.filter((s) => (group === 'all' || s.group === group) && (!onlyMine || this.canOpen(s)));
    return searchHelp(pool, this.query());
  });

  protected readonly resultLabel = computed(() => {
    const hits = this.hits();
    const topics = countTopics(hits);
    const sections = `${hits.length} ${hits.length === 1 ? 'seção' : 'seções'}`;
    if (!this.query()) {
      return `${sections} · ${topics} tópicos`;
    }
    return `${topics} ${topics === 1 ? 'resultado' : 'resultados'} em ${sections}`;
  });

  /** Seção sem área (primeiros passos, página pública) vale para todos. */
  protected canOpen(section: HelpSection): boolean {
    return section.area === null || canAccessArea(this.ctx.me(), section.area);
  }

  protected linkOf(section: HelpSection): string[] | null {
    if (!section.path || !this.canOpen(section)) {
      return null;
    }
    return ['/centro', this.centerId(), ...section.path.split('/')];
  }

  protected groupLabel(group: HelpGroup): string {
    return HELP_GROUPS.find((g) => g.value === group)?.label ?? '';
  }

  protected setQuery(text: string): void {
    this.query.set(text);
    void this.router.navigate([], { queryParams: { q: text.trim() || null }, replaceUrl: true, queryParamsHandling: 'merge' });
  }

  protected reset(): void {
    this.group.set('all');
    this.onlyMine.set(false);
    this.setQuery('');
  }

  protected focusSearch(): void {
    this.searchInput()?.nativeElement.focus();
  }

  protected scrollTo(sectionId: string): void {
    this.host.nativeElement.querySelector(`#doc-${sectionId}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  /** "/" em qualquer lugar da página foca a busca (fora de campos de texto). */
  protected onKey(event: KeyboardEvent): void {
    const target = event.target as HTMLElement | null;
    const typing = !!target?.closest('input, textarea, select, [contenteditable="true"]');
    if (event.key === '/' && !typing && !event.metaKey && !event.ctrlKey) {
      event.preventDefault();
      this.focusSearch();
    }
  }

  protected value(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }
}
