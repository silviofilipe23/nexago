import { ChangeDetectionStrategy, Component, ElementRef, computed, inject, input, linkedSignal, signal, viewChild } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { countTopics, highlightParts, searchHelp } from '@nexago/help-docs';
import { FinanceiroReachService } from '../shell/financeiro-reach.service';
import { canAccessOrganizerArea } from '../shell/panel-nav.model';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { HELP_GROUPS, HELP_SECTIONS, HELP_SUGGESTIONS, type HelpGroup, type HelpSection } from './help-content';

type GroupFilter = HelpGroup | 'all';

/** Texto com as palavras da busca destacadas (sem `innerHTML`). */
@Component({
  selector: 'og-hl',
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
 * Documentação do portal do organizador (`/painel/ajuda`): descreve cada tela e o que dá para
 * fazer nela, com busca sem acento, filtro por nível do menu e atalho para abrir a tela quando o
 * papel da pessoa nos eventos permite. A busca fica na URL (`?q=`) para dar para mandar o link de uma resposta.
 */
@Component({
  selector: 'og-panel-help',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPageHeaderComponent, OgIconComponent, RouterLink, HighlightComponent],
  host: { '(document:keydown)': 'onKey($event)' },
  template: `
    <og-page-header title="Documentação" subtitle="Como funciona cada tela do painel do organizador" />

      <div class="og-content help" #body>
        <section class="search">
          <label class="box">
            <og-icon name="search" [size]="18" />
            <input #searchInput type="search" class="field" aria-label="Buscar na documentação" autocomplete="off"
              placeholder="Buscar: inscrição, chave, placar, sorteio, saque…" [value]="query()" (input)="setQuery(value($event))" />
            @if (query()) {
              <button type="button" class="clear" aria-label="Limpar busca" (click)="setQuery(''); focusSearch()"><og-icon name="close" [size]="13" /></button>
            } @else {
              <kbd aria-hidden="true">/</kbd>
            }
          </label>
          @if (!query()) {
            <div class="row sugs">
              <span class="kick">Mais buscados</span>
              @for (s of suggestions; track s) {
                <button type="button" class="og-chip" (click)="setQuery(s)">{{ s }}</button>
              }
            </div>
          }
          <div class="row filters">
            <div class="og-filter-bar" role="group" aria-label="Grupo">
              @for (g of groupOptions; track g.value) {
                <button type="button" class="og-chip" [class.active]="group() === g.value" [attr.aria-pressed]="group() === g.value" (click)="group.set(g.value)">{{ g.label }}</button>
              }
            </div>
            <span class="grow"></span>
            <button type="button" class="og-chip mine" [class.active]="onlyMine()" [attr.aria-pressed]="onlyMine()" (click)="onlyMine.set(!onlyMine())">
              <og-icon name="check" [size]="13" /> Só o que eu acesso
            </button>
          </div>
          <div class="count" aria-live="polite">{{ resultLabel() }}</div>
        </section>

        @if (hits().length) {
          <div class="layout">
            <nav class="toc" aria-label="Índice da documentação">
              <div class="kick">Nesta página</div>
              @for (h of hits(); track h.section.id) {
                <button type="button" class="toc-item" (click)="scrollTo(h.section.id)">
                  <og-icon [name]="h.section.icon" [size]="14" />
                  <span class="grow">{{ h.section.title }}</span>
                  @if (query()) {
                    <span class="mono">{{ h.topics.length }}</span>
                  }
                </button>
              }
            </nav>

            <div class="docs">
              @for (h of hits(); track h.section.id) {
                <article class="doc" [id]="'doc-' + h.section.id">
                  <header class="doc-head">
                    <span class="ic"><og-icon [name]="h.section.icon" [size]="18" /></span>
                    <div class="grow">
                      <div class="kick">{{ groupLabel(h.section.group) }}</div>
                      <h2><og-hl [text]="h.section.title" [query]="query()" /></h2>
                    </div>
                    @if (canOpen(h.section)) {
                      @if (h.section.path) {
                        <a class="og-mini-btn" [routerLink]="h.section.path">
                          {{ h.section.where ? 'Abrir Meus eventos' : 'Abrir tela' }} <og-icon name="arrowRight" [size]="12" />
                        </a>
                      }
                    } @else {
                      <span class="tag">Fora do seu cargo</span>
                    }
                  </header>
                  <p class="summary"><og-hl [text]="h.section.summary" [query]="query()" /></p>
                  <div class="roles mono"><og-icon name="users" [size]="12" /> {{ h.section.roles }}</div>
                  @if (h.section.where) {
                    <div class="roles mono"><og-icon name="pin" [size]="12" /> {{ h.section.where }}</div>
                  }
                  <div class="topics">
                    @for (t of h.topics; track t.id) {
                      <section class="topic">
                        <h3><og-hl [text]="t.title" [query]="query()" /></h3>
                        <p><og-hl [text]="t.body" [query]="query()" /></p>
                        @if (t.steps?.length) {
                          <ol>
                            @for (s of t.steps; track $index) {
                              <li><og-hl [text]="s" [query]="query()" /></li>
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
          <div class="empty">
            <div class="empty-title">Nada encontrado para “{{ query() }}”</div>
            <p>Tente outra palavra ou um termo mais curto (ex.: “placar” em vez de “lançar o placar da partida”) e confira os filtros acima.</p>
            <button type="button" class="og-mini-btn" (click)="reset()">Limpar busca e filtros</button>
          </div>
        }
      </div>
  `,
  styles: `
    .help { gap: 16px; }
    .search, .doc, .empty { background: var(--nx-surface-0); border: 1px solid var(--nx-line); border-radius: var(--nx-r-4); padding: 18px; }
    .search { display: flex; flex-direction: column; gap: 12px; }
    .box { display: flex; align-items: center; gap: 10px; height: 48px; padding: 0 14px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); border: 1px solid var(--nx-line-strong); color: var(--nx-text-dim); cursor: text; }
    .box:focus-within { border-color: var(--nx-orange-500); box-shadow: 0 0 0 3px var(--nx-orange-tint); }
    .field { flex: 1; min-width: 0; height: 100%; background: none; border: 0; outline: 0; color: var(--nx-text); font: 500 15px var(--nx-font-ui); }
    .field::-webkit-search-cancel-button { display: none; }
    .clear { width: 26px; height: 26px; border-radius: 8px; border: 0; background: var(--nx-surface-2); color: var(--nx-text-mute); display: grid; place-items: center; cursor: pointer; }
    kbd { font: 600 11px var(--nx-font-mono); padding: 2px 7px; border-radius: 6px; border: 1px solid var(--nx-line-strong); color: var(--nx-text-dim); }
    .row { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
    .grow { flex: 1; min-width: 0; }
    .mine { display: inline-flex; align-items: center; gap: 6px; }
    .kick { font: 600 9.5px var(--nx-font-mono); letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    .mono, .count { font-family: var(--nx-font-mono); font-size: 11px; color: var(--nx-text-dim); }
    .layout { display: grid; grid-template-columns: 220px minmax(0, 1fr); gap: 16px; align-items: start; }
    .toc { position: sticky; top: 0; display: flex; flex-direction: column; gap: 2px; max-height: calc(100vh - 140px); overflow-y: auto; }
    .toc .kick { padding: 0 10px 8px; }
    .toc-item { display: flex; align-items: center; gap: 8px; padding: 7px 10px; border-radius: var(--nx-r-2); border: 0; background: none; color: var(--nx-text-mute); font: 500 13px var(--nx-font-ui); text-align: left; cursor: pointer; }
    .toc-item:hover, .toc-item:focus-visible { background: var(--nx-surface-1); color: var(--nx-text); }
    .docs { display: flex; flex-direction: column; gap: 14px; min-width: 0; }
    .doc { scroll-margin-top: 8px; display: flex; flex-direction: column; gap: 10px; }
    .doc-head { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
    .ic { width: 38px; height: 38px; border-radius: 11px; display: grid; place-items: center; background: var(--nx-orange-tint); color: var(--nx-orange-400); flex: none; }
    h2 { margin: 3px 0 0; font: 800 18px var(--nx-font-display); letter-spacing: -0.02em; color: var(--nx-text); }
    .tag { font: 600 10px var(--nx-font-mono); letter-spacing: 0.08em; text-transform: uppercase; padding: 4px 8px; border-radius: var(--nx-r-pill); border: 1px solid var(--nx-line-strong); color: var(--nx-text-dim); }
    .summary { margin: 0; font-size: 13.5px; line-height: 1.55; color: var(--nx-text-mute); }
    .roles { display: flex; align-items: center; gap: 6px; font-size: 10.5px; }
    .topics { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 10px; margin-top: 4px; }
    .topic { padding: 12px 14px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); border: 1px solid var(--nx-line); }
    h3 { margin: 0 0 4px; font: 700 13.5px var(--nx-font-display); color: var(--nx-text); }
    .topic p { margin: 0; font-size: 12.5px; line-height: 1.55; color: var(--nx-text-mute); }
    ol { margin: 8px 0 0; padding-left: 18px; font-size: 12.5px; line-height: 1.55; color: var(--nx-text-mute); }
    .empty { text-align: center; padding: 32px 16px; color: var(--nx-text-dim); font-size: 13px; }
    .empty-title { font: 700 15px var(--nx-font-display); color: var(--nx-text); }
    .empty p { max-width: 460px; margin: 8px auto 14px; }
    @media (max-width: 900px) { .layout { grid-template-columns: 1fr; } .toc { display: none; } }
  `,
})
export class PanelHelpComponent {
  /** `?q=` da URL. */
  readonly q = input<string | undefined>('');

  private readonly reach = inject(FinanceiroReachService);
  private readonly router = inject(Router);
  private readonly body = viewChild<ElementRef<HTMLElement>>('body');
  private readonly searchInput = viewChild<ElementRef<HTMLInputElement>>('searchInput');

  protected readonly suggestions = HELP_SUGGESTIONS;
  protected readonly groupOptions: { value: GroupFilter; label: string }[] = [{ value: 'all', label: 'Tudo' }, ...HELP_GROUPS];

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

  /** Mesmo critério do menu, olhando o papel da pessoa nos eventos dela. */
  protected canOpen(section: HelpSection): boolean {
    return canAccessOrganizerArea(section.area, this.reach.status(), this.reach.tournaments());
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
    this.body()?.nativeElement.querySelector(`#doc-${sectionId}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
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
