import { ChangeDetectionStrategy, Component, computed, input, output, signal } from '@angular/core';
import { athleteDisplayName, searchAthletes, type AthleteSearchResult } from '../data/athlete-search-repository';
import { importLadderEntries, type LadderInvite } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { friendlyLadderError } from './escada-errors';
import {
  MAX_IMPORT_ROWS,
  importPayloadRows,
  parseImportText,
  withDuplicateErrors,
  type ImportRow,
  type LadderDivision,
} from './escada.model';

/** Colar a lista do ano anterior, conferir linha a linha e vincular quem tem conta.
 *
 *  Vincular é manual de propósito: buscar 100 nomes sozinho seria 100 consultas e casaria
 *  homônimos errado. Sem conta vinculada, a linha vira convite (o servidor gera o token e o
 *  atleta guarda a posição se aceitar antes da 1ª rodada). */
@Component({
  selector: 'og-escada-importar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgIconComponent],
  template: `
    <og-card [title]="'Importar lista · ' + division().label" icon="users">
      @if (rows().length === 0) {
        <p class="og-imp-help">
          Cole a lista na ordem do ranking anterior, um atleta por linha: <code>Nome ; Categoria</code>. A numeração da planilha
          pode vir junto. Marque <code>novato</code> numa terceira coluna para quem entra agora: ele vai para o fim do bloco da
          categoria. Categorias desta divisão: <strong>{{ division().categories.join(', ') }}</strong>.
        </p>
        <textarea
          class="og-textarea-el og-imp-text"
          rows="10"
          [value]="text()"
          (input)="text.set($any($event.target).value)"
          placeholder="1. João Silva ; A&#10;2. Pedro Souza ; A&#10;3. Carlos Lima ; B&#10;Marcos Dias ; C ; novato"
        ></textarea>
        <div class="og-imp-actions">
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="text().trim() === ''" (click)="read()">
            Conferir lista
          </button>
        </div>
      } @else {
        <div class="og-imp-summary">
          <span><strong>{{ rows().length }}</strong> linhas</span>
          <span><strong>{{ linkedCount() }}</strong> com conta</span>
          <span><strong>{{ rows().length - linkedCount() }}</strong> viram convite</span>
          @if (errorCount() > 0) {
            <span class="og-imp-bad"><strong>{{ errorCount() }}</strong> com erro</span>
          }
        </div>
        <div class="og-imp-list">
          @for (row of rows(); track row.line; let i = $index) {
            <div class="og-imp-row" [class.bad]="row.error">
              <span class="og-imp-pos">{{ i + 1 }}</span>
              <span class="og-imp-name">
                <span>{{ row.name }}</span>
                @if (row.athleteName) {
                  <span class="og-imp-linked"><og-icon name="check" [size]="12" />{{ row.athleteName }}</span>
                }
                @if (row.error) {
                  <span class="og-imp-err">Linha {{ row.line }}: {{ row.error }}</span>
                }
              </span>
              <select class="og-select-el og-imp-cat" [attr.aria-label]="'Categoria de ' + row.name" (change)="setCategory(i, $any($event.target).value)">
                <option value="" [selected]="!row.category">—</option>
                @for (c of division().categories; track c) {
                  <option [value]="c" [selected]="c === row.category">{{ c }}</option>
                }
              </select>
              <label class="og-imp-new">
                <input type="checkbox" [checked]="row.newcomer" (change)="setNewcomer(i, $any($event.target).checked)" />
                Novato
              </label>
              @if (row.athleteId) {
                <button type="button" class="og-ghost-btn" (click)="unlink(i)">Desvincular</button>
              } @else {
                <button type="button" class="og-ghost-btn" (click)="openSearch(i)">Vincular conta</button>
              }
            </div>
            @if (searchIndex() === i) {
              <div class="og-imp-search">
                <input
                  class="og-input-el"
                  [value]="searchTerm()"
                  (input)="searchTerm.set($any($event.target).value)"
                  (keydown.enter)="runSearch()"
                  [attr.aria-label]="'Buscar conta de ' + row.name"
                />
                <button type="button" class="og-mini-btn" [disabled]="searching()" (click)="runSearch()">Buscar</button>
                <button type="button" class="og-ghost-btn" (click)="closeSearch()">Fechar</button>
                <div class="og-imp-results">
                  @if (searching()) {
                    <span class="og-imp-muted">Buscando…</span>
                  } @else if (searchDone() && results().length === 0) {
                    <span class="og-imp-muted">Nenhuma conta com esse nome. Sem conta, a linha vira convite.</span>
                  }
                  @for (a of results(); track a.uid) {
                    <button type="button" class="og-imp-result" (click)="link(i, a)">
                      {{ nameOf(a) }}
                      @if (a.nickname) {
                        <span class="og-imp-muted">· {{ a.nickname }}</span>
                      }
                    </button>
                  }
                </div>
              </div>
            }
          }
        </div>
        @if (rows().length > maxRows) {
          <div class="og-alert" role="alert">Envie no máximo {{ maxRows }} atletas por vez.</div>
        }
        @if (error(); as msg) {
          <div class="og-alert" role="alert">{{ msg }}</div>
        }
        <div class="og-imp-actions">
          <button type="button" class="og-ghost-btn" [disabled]="saving()" (click)="reset()">Voltar ao texto</button>
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="!canImport() || saving()" (click)="submit()">
            {{ saving() ? 'Importando…' : 'Importar ' + rows().length + ' atletas' }}
          </button>
        </div>
      }
    </og-card>
  `,
  styles: `
    .og-imp-help {
      margin: 0 0 12px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .og-imp-help code {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text);
    }
    .og-imp-text {
      width: 100%;
      font-family: var(--nx-font-mono);
      font-size: 13px;
    }
    .og-imp-actions {
      display: flex;
      justify-content: flex-end;
      gap: 8px;
      margin-top: 12px;
    }
    .og-imp-summary {
      display: flex;
      gap: 16px;
      flex-wrap: wrap;
      margin-bottom: 12px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-imp-summary strong {
      color: var(--nx-text);
    }
    .og-imp-bad,
    .og-imp-bad strong,
    .og-imp-err {
      color: #ff9b94;
    }
    .og-imp-list {
      display: flex;
      flex-direction: column;
      border-top: 1px solid var(--nx-line);
      max-height: 520px;
      overflow-y: auto;
    }
    .og-imp-row {
      display: grid;
      grid-template-columns: 36px minmax(0, 1fr) 88px 88px 132px;
      align-items: center;
      gap: 10px;
      padding: 8px 0;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-imp-row.bad {
      background: rgba(255, 59, 48, 0.06);
    }
    .og-imp-pos {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-dim);
      text-align: right;
    }
    .og-imp-name {
      display: flex;
      flex-direction: column;
      gap: 2px;
      min-width: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-imp-linked {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      font-size: 12px;
      color: var(--nx-win);
    }
    .og-imp-err {
      font-size: 12px;
    }
    .og-imp-cat {
      width: 88px;
    }
    .og-imp-new {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-imp-search {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      align-items: center;
      padding: 10px 0 12px 46px;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-imp-search .og-input-el {
      flex: 1;
      min-width: 200px;
    }
    .og-imp-results {
      flex-basis: 100%;
      display: flex;
      flex-direction: column;
      gap: 4px;
    }
    .og-imp-result {
      text-align: left;
      padding: 8px 10px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
      cursor: pointer;
    }
    .og-imp-result:hover {
      border-color: var(--nx-orange-500);
    }
    .og-imp-muted {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
  `,
})
export class EscadaImportarComponent {
  readonly ladderId = input.required<string>();
  readonly division = input.required<LadderDivision>();
  /** Contas já na lista desta divisão: a busca não as oferece de novo. */
  readonly takenUids = input<readonly string[]>([]);
  readonly imported = output<{ imported: number; invites: LadderInvite[] }>();

  protected readonly maxRows = MAX_IMPORT_ROWS;
  protected readonly text = signal('');
  private readonly parsed = signal<ImportRow[]>([]);
  protected readonly rows = computed(() => withDuplicateErrors(this.parsed()));
  protected readonly linkedCount = computed(() => this.rows().filter((r) => r.athleteId).length);
  protected readonly errorCount = computed(() => this.rows().filter((r) => r.error).length);
  protected readonly canImport = computed(
    () => this.rows().length > 0 && this.rows().length <= MAX_IMPORT_ROWS && this.errorCount() === 0,
  );

  protected readonly searchIndex = signal<number | null>(null);
  protected readonly searchTerm = signal('');
  protected readonly searching = signal(false);
  protected readonly searchDone = signal(false);
  protected readonly results = signal<AthleteSearchResult[]>([]);

  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected nameOf(a: AthleteSearchResult): string {
    return athleteDisplayName(a);
  }

  protected read(): void {
    this.error.set(null);
    this.parsed.set(parseImportText(this.text(), this.division().categories));
  }

  protected reset(): void {
    this.parsed.set([]);
    this.closeSearch();
  }

  private patchRow(index: number, change: (r: ImportRow) => ImportRow): void {
    this.parsed.update((rows) => rows.map((r, i) => (i === index ? change(r) : r)));
  }

  protected setCategory(index: number, category: string): void {
    this.patchRow(index, (r) => ({
      ...r,
      category,
      error: r.name.length < 2 ? 'Nome vazio.' : category ? null : 'Informe a categoria.',
    }));
  }

  protected setNewcomer(index: number, newcomer: boolean): void {
    this.patchRow(index, (r) => ({ ...r, newcomer }));
  }

  protected openSearch(index: number): void {
    this.searchIndex.set(index);
    this.searchTerm.set(this.parsed()[index]?.name ?? '');
    this.results.set([]);
    this.searchDone.set(false);
    void this.runSearch();
  }

  protected closeSearch(): void {
    this.searchIndex.set(null);
    this.results.set([]);
  }

  protected async runSearch(): Promise<void> {
    const term = this.searchTerm().trim();
    if (term.length < 2) return;
    this.searching.set(true);
    try {
      const exclude = [...this.takenUids(), ...this.parsed().map((r) => r.athleteId).filter((id): id is string => !!id)];
      this.results.set(await searchAthletes(term, exclude));
    } catch {
      this.results.set([]);
    } finally {
      this.searching.set(false);
      this.searchDone.set(true);
    }
  }

  protected link(index: number, athlete: AthleteSearchResult): void {
    this.patchRow(index, (r) => ({ ...r, athleteId: athlete.uid, athleteName: athleteDisplayName(athlete) }));
    this.closeSearch();
  }

  protected unlink(index: number): void {
    this.patchRow(index, (r) => ({ ...r, athleteId: null, athleteName: null }));
  }

  protected async submit(): Promise<void> {
    if (!this.canImport()) return;
    this.saving.set(true);
    this.error.set(null);
    try {
      const out = await importLadderEntries(this.ladderId(), this.division().id, importPayloadRows(this.rows()));
      this.parsed.set([]);
      this.text.set('');
      this.imported.emit(out);
    } catch (e) {
      this.error.set(friendlyLadderError(e, 'Não foi possível importar a lista. Confira a lista do ranking antes de tentar de novo.'));
    } finally {
      this.saving.set(false);
    }
  }
}
