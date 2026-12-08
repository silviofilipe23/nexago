import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import { PillComponent, type PillTone } from '../ui/pill.component';
import {
  SITE_LEAD_PERSONAS,
  mailtoHref,
  matchesLeadSearch,
  personaLabel,
  siteLeadsErrorMessage,
  whatsappHref,
  type SiteLead,
  type SiteLeadPersona,
} from './data/site-leads';
import { SiteLeadsRepository, type SiteLeadsCursor } from './data/site-leads.repository';

type LoadState = 'loading' | 'ok' | 'error';

const DATE_FORMAT = new Intl.DateTimeFormat('pt-BR', {
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
});

const PERSONA_TONE: Record<SiteLeadPersona, PillTone> = {
  arena: 'green',
  organizador: 'orange',
  geral: 'dim',
};

/**
 * Contatos que chegam pelos formulários do site (/arenas, /organizadores, /contato).
 *
 * Lê a coleção `leads` em páginas, mais recentes primeiro. A busca filtra o que
 * já foi carregado: o Firestore não busca texto, e a equipe olha quase sempre os
 * contatos novos.
 */
@Component({
  selector: 'bo-panel-contatos',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelShellComponent, PageHeaderComponent, PanelCardComponent, PillComponent, IconComponent],
  template: `
    <bo-panel-shell>
      <bo-page-header title="Contatos do site" [subtitle]="subtitle()">
        <button type="button" class="bo-mini-btn" [disabled]="state() === 'loading'" (click)="reload()">
          <bo-icon name="swap" [size]="13" />
          Atualizar
        </button>
      </bo-page-header>

      <div class="bo-filter-bar">
        <div class="search">
          <bo-icon name="search" [size]="15" />
          <input
            type="search"
            class="search-input"
            placeholder="Nome, e-mail ou organização"
            aria-label="Buscar contato"
            [value]="term()"
            (input)="term.set(value($event))"
          />
          @if (term()) {
            <button type="button" class="clear" aria-label="Limpar busca" (click)="term.set('')">✕</button>
          }
        </div>
      </div>

      <div class="bo-filter-bar chips">
        <button type="button" class="bo-chip" [class.active]="persona() === null" (click)="selectPersona(null)">
          Todos{{ countSuffix(null) }}
        </button>
        @for (p of personas; track p) {
          <button type="button" class="bo-chip" [class.active]="persona() === p" (click)="selectPersona(p)">
            {{ label(p) }}{{ countSuffix(p) }}
          </button>
        }
      </div>

      <div class="body">
        <bo-panel-card pad="sm" kicker="formulários do site · mais recentes primeiro" [title]="cardTitle()">
          @if (state() === 'error') {
            <div class="bo-alert">
              <bo-icon name="alert" [size]="16" />
              <span>{{ errorMessage() }}</span>
            </div>
            <button type="button" class="bo-mini-btn retry" (click)="reload()">Tentar de novo</button>
          } @else {
            <div class="list">
              @for (lead of visibleRows(); track lead.id) {
                <article class="lead">
                  <header class="lead-head">
                    <div class="who">
                      <span class="name">{{ lead.name }}</span>
                      <bo-pill [tone]="tone(lead)">{{ label(lead.persona) }}</bo-pill>
                      @if (lead.org) {
                        <span class="org">{{ lead.org }}</span>
                      }
                    </div>
                    <time class="date">{{ formatDate(lead.createdAt) }}</time>
                  </header>

                  <div class="contact">
                    @if (mailto(lead.email); as href) {
                      <a class="contact-link" [href]="href">
                        <bo-icon name="mail" [size]="13" />
                        {{ lead.email }}
                      </a>
                    } @else {
                      <span class="dim">Sem e-mail</span>
                    }
                    @if (lead.phone) {
                      @if (whatsapp(lead.phone); as href) {
                        <a class="contact-link" [href]="href" target="_blank" rel="noopener">
                          <bo-icon name="phone" [size]="13" />
                          {{ lead.phone }} · WhatsApp
                        </a>
                      } @else {
                        <span class="contact-text">
                          <bo-icon name="phone" [size]="13" />
                          {{ lead.phone }}
                        </span>
                      }
                    }
                  </div>

                  @if (lead.message) {
                    <p class="message">{{ lead.message }}</p>
                  } @else {
                    <p class="message dim">Sem mensagem.</p>
                  }
                </article>
              } @empty {
                @if (state() === 'loading') {
                  <p class="status">Carregando contatos…</p>
                } @else if (term()) {
                  <p class="status">Nenhum contato carregado bate com "{{ term() }}".</p>
                } @else {
                  <p class="status">Nenhum contato {{ persona() ? 'de ' + label(persona()) : '' }} chegou pelo site ainda.</p>
                }
              }
            </div>

            @if (hasMore()) {
              <div class="more">
                @if (term()) {
                  <span class="dim">A busca vale para os contatos já carregados.</span>
                }
                <button type="button" class="bo-mini-btn" [disabled]="loadingMore()" (click)="loadMore()">
                  {{ loadingMore() ? 'Carregando…' : 'Carregar mais' }}
                </button>
              </div>
            }
          }
        </bo-panel-card>
      </div>
    </bo-panel-shell>
  `,
  styles: `
    .chips { flex-wrap: wrap; }
    .search {
      flex: 1; max-width: 420px; height: 34px; padding: 0 12px; display: flex; align-items: center; gap: 9px;
      background: var(--nx-surface-0); border: 1px solid var(--nx-line); border-radius: var(--nx-r-2); color: var(--nx-text-dim);
    }
    .search:focus-within { border-color: rgba(255, 106, 26, 0.5); }
    .search-input {
      flex: 1; min-width: 0; background: transparent; border: none; outline: none;
      color: var(--nx-text); font-family: var(--nx-font-ui); font-size: 13px;
    }
    .clear { background: transparent; border: none; cursor: pointer; color: var(--nx-text-dim); font: inherit; padding: 0 2px; }
    .body { flex: 1; padding: 22px 32px 28px; display: flex; flex-direction: column; gap: 16px; overflow: auto; }
    .status { margin: 16px 0 4px; font-size: 12.5px; color: var(--nx-text-dim); }
    .retry { align-self: flex-start; margin-top: 14px; }
    .lead { padding: 14px 4px; border-bottom: 1px solid var(--nx-line); display: flex; flex-direction: column; gap: 8px; }
    .lead:last-child { border-bottom: none; }
    .lead-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; }
    .who { min-width: 0; display: flex; flex-wrap: wrap; align-items: center; gap: 8px 10px; }
    .name { font-family: var(--nx-font-display); font-weight: 600; font-size: 14px; color: var(--nx-text); }
    .org { font-size: 12.5px; color: var(--nx-text-mute); }
    .date { flex: none; font-family: var(--nx-font-mono); font-size: 11.5px; color: var(--nx-text-dim); white-space: nowrap; }
    .contact { display: flex; flex-wrap: wrap; gap: 6px 18px; font-size: 12.5px; }
    .contact-link, .contact-text { display: inline-flex; align-items: center; gap: 6px; color: var(--nx-text-mute); }
    .contact-link { color: var(--nx-orange-400); text-decoration: none; }
    .contact-link:hover { text-decoration: underline; }
    .message {
      margin: 0; padding: 10px 12px; border-radius: var(--nx-r-2); background: var(--nx-surface-0);
      font-size: 13px; line-height: 1.55; color: var(--nx-text); white-space: pre-wrap; overflow-wrap: anywhere;
    }
    .dim { color: var(--nx-text-dim); font-size: 12px; }
    .message.dim { background: transparent; padding: 0; }
    .more { display: flex; align-items: center; justify-content: center; gap: 12px; padding-top: 14px; }
    @media (max-width: 720px) {
      .body { padding: 16px; }
      .lead-head { flex-direction: column; gap: 4px; }
    }
  `,
})
export class PanelContatosComponent {
  private readonly repository = inject(SiteLeadsRepository);

  protected readonly personas = SITE_LEAD_PERSONAS;

  protected readonly persona = signal<SiteLeadPersona | null>(null);
  protected readonly term = signal('');
  protected readonly rows = signal<readonly SiteLead[]>([]);
  protected readonly state = signal<LoadState>('loading');
  protected readonly errorMessage = signal('');
  protected readonly loadingMore = signal(false);
  protected readonly counts = signal<Record<SiteLeadPersona, number> | null>(null);
  private readonly cursor = signal<SiteLeadsCursor | null>(null);

  /** Descarta respostas de um filtro que já foi trocado. */
  private requestId = 0;

  protected readonly hasMore = computed(() => this.cursor() !== null);

  protected readonly visibleRows = computed(() => {
    const term = this.term();
    return this.rows().filter((lead) => matchesLeadSearch(lead, term));
  });

  protected readonly cardTitle = computed(() => {
    const p = this.persona();
    return p ? `Contatos · ${personaLabel(p)}` : 'Todos os contatos';
  });

  protected readonly subtitle = computed(() => {
    if (this.state() === 'loading') {
      return 'Carregando…';
    }
    const total = this.totalCount(null);
    if (total === null) {
      return 'Formulários de /arenas, /organizadores e /contato';
    }
    return total === 0 ? 'Nenhum contato pelo site ainda' : `${total} contato(s) pelo site`;
  });

  constructor() {
    void this.reload();
  }

  protected async reload(): Promise<void> {
    void this.loadCounts();
    await this.loadFirstPage();
  }

  protected selectPersona(persona: SiteLeadPersona | null): void {
    if (this.persona() === persona) {
      return;
    }
    this.persona.set(persona);
    void this.loadFirstPage();
  }

  protected async loadMore(): Promise<void> {
    const after = this.cursor();
    if (!after || this.loadingMore()) {
      return;
    }
    const id = this.requestId;
    this.loadingMore.set(true);
    try {
      const page = await this.repository.listPage(this.persona(), after);
      if (id !== this.requestId) {
        return;
      }
      this.rows.update((rows) => [...rows, ...page.rows]);
      this.cursor.set(page.next);
    } catch (error) {
      if (id === this.requestId) {
        this.fail(error);
      }
    } finally {
      this.loadingMore.set(false);
    }
  }

  private async loadFirstPage(): Promise<void> {
    const id = ++this.requestId;
    this.state.set('loading');
    this.rows.set([]);
    this.cursor.set(null);
    try {
      const page = await this.repository.listPage(this.persona(), null);
      if (id !== this.requestId) {
        return;
      }
      this.rows.set(page.rows);
      this.cursor.set(page.next);
      this.state.set('ok');
    } catch (error) {
      if (id === this.requestId) {
        this.fail(error);
      }
    }
  }

  private async loadCounts(): Promise<void> {
    try {
      this.counts.set(await this.repository.countByPersona());
    } catch {
      // Só enfeita os filtros: sem contagem, os chips mostram o rótulo puro.
      this.counts.set(null);
    }
  }

  private fail(error: unknown): void {
    this.errorMessage.set(siteLeadsErrorMessage(error));
    this.state.set('error');
  }

  private totalCount(persona: SiteLeadPersona | null): number | null {
    const counts = this.counts();
    if (!counts) {
      return null;
    }
    return persona ? counts[persona] : SITE_LEAD_PERSONAS.reduce((sum, p) => sum + counts[p], 0);
  }

  protected countSuffix(persona: SiteLeadPersona | null): string {
    const count = this.totalCount(persona);
    return count === null ? '' : ` · ${count}`;
  }

  protected label(persona: SiteLeadPersona | null): string {
    return personaLabel(persona);
  }

  protected tone(lead: SiteLead): PillTone {
    return lead.persona ? PERSONA_TONE[lead.persona] : 'dim';
  }

  protected whatsapp(phone: string): string | null {
    return whatsappHref(phone);
  }

  protected mailto(email: string): string | null {
    return mailtoHref(email);
  }

  protected formatDate(value: Date | null): string {
    return value == null ? '—' : DATE_FORMAT.format(value).replace(',', ' ·');
  }

  protected value(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }
}
