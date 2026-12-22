import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, inject, input, output, signal } from '@angular/core';
import {
  athleteIdentity,
  athleteIdentityLabel,
  type AthleteSearchResult,
} from '../data/athlete-search-repository';
import type { LadderInvite } from '../data/ladders-repository';
import { initialsOf } from '../data/mock-data';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { EscadaImportarApi } from './escada-importar.api';
import { friendlyLadderError } from './escada-errors';
import {
  MAX_IMPORT_ROWS,
  accountRow,
  importPayloadRows,
  parseImportText,
  withDuplicateErrors,
  type ImportRow,
  type LadderDivision,
} from './escada.model';

const NO_ACCOUNT_NOTICE =
  'Nenhuma conta com esse nome. Sem conta na nexaGO o atleta não entra no ranking: ele cria a conta no app e depois você o adiciona aqui.';
const SEARCH_FAILED_NOTICE = 'Não foi possível buscar. Confira a internet e tente de novo.';

/** Onde a busca de conta está aberta: numa linha da lista, ou no fim para adicionar atleta. */
type SearchTarget = number | 'new';

/** Monta a lista inicial da divisão. Todo atleta entra pela conta nexaGO: o organizador cola a
 *  lista do ano anterior (para manter a ordem) e escolhe a conta de cada linha na busca, ou monta
 *  a lista direto pela busca. Linha sem conta não entra: ou ganha a conta, ou sai da lista.
 *
 *  Escolher a conta é manual de propósito: buscar 100 nomes sozinho seria 100 consultas e casaria
 *  homônimos errado. */
@Component({
  selector: 'og-escada-importar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgTemplateOutlet, OgAvatarComponent, OgCardComponent, OgIconComponent],
  template: `
    <og-card [title]="'Importar lista · ' + division().label" icon="users">
      @if (!reviewing()) {
        <p class="og-imp-help">
          Todo atleta do ranking precisa ter conta na nexaGO. Cole a lista na ordem do ranking anterior, um atleta por
          linha: <code>Nome ; Categoria</code>, e depois escolha a conta de cada um na busca. A numeração da planilha pode
          vir junto. Marque <code>novato</code> numa terceira coluna para quem entra agora: ele vai para o fim do bloco da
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
          <button type="button" class="og-ghost-btn" (click)="startByAccount()">Escolher atletas pela conta</button>
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="text().trim() === ''" (click)="read()">
            Conferir lista
          </button>
        </div>
      } @else {
        <div class="og-imp-summary">
          <span><strong>{{ rows().length }}</strong> {{ rows().length === 1 ? 'atleta' : 'atletas' }}</span>
          <span><strong>{{ linkedCount() }}</strong> com conta</span>
          @if (missingCount() > 0) {
            <span class="og-imp-warn"><strong>{{ missingCount() }}</strong> sem conta</span>
          }
          @if (errorCount() > 0) {
            <span class="og-imp-bad"><strong>{{ errorCount() }}</strong> com erro</span>
          }
        </div>
        @if (missingCount() > 0) {
          <p class="og-imp-note">
            Escolha a conta nexaGO de cada atleta ou tire da lista quem ainda não tem conta. Quem não tem cria a conta no app
            nexaGO e depois entra pela busca.
          </p>
        }
        <div class="og-imp-list">
          @for (row of rows(); track row.line; let i = $index) {
            <div class="og-imp-row" [class.bad]="row.error">
              <span class="og-imp-pos">{{ i + 1 }}</span>
              <span class="og-imp-name">
                <span>{{ row.name }}</span>
                @if (row.athleteId) {
                  <span class="og-imp-linked">
                    <og-icon name="check" [size]="12" />{{ row.athleteName === row.name ? 'Conta nexaGO' : row.athleteName }}
                  </span>
                } @else {
                  <span class="og-imp-missing">Sem conta nexaGO</span>
                }
                @if (row.error) {
                  <span class="og-imp-err">{{ row.error }}</span>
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
              <span class="og-imp-acts">
                <button type="button" class="og-ghost-btn" (click)="openSearch(i)">
                  {{ row.athleteId ? 'Trocar conta' : 'Escolher conta' }}
                </button>
                <button type="button" class="og-ghost-btn" [attr.aria-label]="'Tirar ' + row.name + ' da lista'" (click)="remove(i)">
                  Tirar
                </button>
              </span>
            </div>
            @if (searchTarget() === i) {
              <ng-container *ngTemplateOutlet="searchPanel; context: { $implicit: i, label: 'Buscar conta de ' + row.name }" />
            }
          }
        </div>
        @if (searchTarget() === 'new') {
          <ng-container *ngTemplateOutlet="searchPanel; context: { $implicit: 'new', label: 'Buscar atleta pelo nome ou apelido' }" />
        } @else {
          <div class="og-imp-add">
            <button type="button" class="og-ghost-btn" (click)="openSearch('new')">
              <og-icon name="plus" [size]="14" /> Adicionar atleta
            </button>
          </div>
        }
        @if (rows().length > maxRows) {
          <div class="og-alert" role="alert">Envie no máximo {{ maxRows }} atletas por vez.</div>
        }
        @if (error(); as msg) {
          <div class="og-alert" role="alert">{{ msg }}</div>
        }
        <div class="og-imp-actions">
          <button type="button" class="og-ghost-btn" [disabled]="saving()" (click)="reset()">Voltar ao texto</button>
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="!canImport() || saving()" (click)="submit()">
            {{ saving() ? 'Importando…' : 'Importar ' + rows().length + (rows().length === 1 ? ' atleta' : ' atletas') }}
          </button>
        </div>
      }
    </og-card>

    <ng-template #searchPanel let-target let-label="label">
      <div class="og-imp-search" [class.add]="target === 'new'">
        @if (target === 'new') {
          <span class="og-imp-search-label">Só aparecem atletas com conta na nexaGO.</span>
        }
        <input
          class="og-input-el"
          [value]="searchTerm()"
          (input)="searchTerm.set($any($event.target).value)"
          (keydown.enter)="runSearch()"
          [attr.aria-label]="label"
          [placeholder]="label"
        />
        <button type="button" class="og-mini-btn" [disabled]="searching()" (click)="runSearch()">Buscar</button>
        <button type="button" class="og-ghost-btn" (click)="closeSearch()">Fechar</button>
        <div class="og-imp-results">
          @if (searching()) {
            <span class="og-imp-muted">Buscando…</span>
          } @else if (searchNotice(); as notice) {
            <span class="og-imp-muted" role="status">{{ notice }}</span>
          }
          @for (a of results(); track a.uid) {
            @let who = identityOf(a);
            <button type="button" class="og-imp-result" (click)="pick(target, a)">
              <og-avatar [initials]="initials(who.fullName)" [photoUrl]="a.photoUrl" [size]="28" />
              <span>
                {{ who.fullName }}
                @if (who.nickname) {
                  <span class="og-imp-muted">· {{ who.nickname }}</span>
                }
              </span>
            </button>
          }
        </div>
      </div>
    </ng-template>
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
      grid-template-columns: 36px minmax(0, 1fr) 88px 88px 190px;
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
    .og-imp-missing {
      font-size: 12px;
      color: var(--nx-pending);
    }
    .og-imp-warn,
    .og-imp-warn strong {
      color: var(--nx-pending);
    }
    .og-imp-note {
      margin: 0 0 12px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-pending);
    }
    .og-imp-acts {
      display: inline-flex;
      gap: 4px;
      justify-content: flex-end;
    }
    .og-imp-add {
      padding: 10px 0 0;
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
    .og-imp-search.add {
      padding-left: 0;
      border-bottom: 0;
    }
    .og-imp-search-label {
      flex-basis: 100%;
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-mute);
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
      display: flex;
      align-items: center;
      gap: 10px;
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
  private readonly api = inject(EscadaImportarApi);

  readonly ladderId = input.required<string>();
  readonly division = input.required<LadderDivision>();
  /** Contas já na lista desta divisão: a busca não as oferece de novo. */
  readonly takenUids = input<readonly string[]>([]);
  readonly imported = output<{ imported: number; invites: LadderInvite[] }>();

  protected readonly maxRows = MAX_IMPORT_ROWS;
  protected readonly text = signal('');
  /** Revisando a lista (colada ou montada pela busca) em vez do texto. */
  protected readonly reviewing = signal(false);
  private readonly parsed = signal<ImportRow[]>([]);
  protected readonly rows = computed(() => withDuplicateErrors(this.parsed()));
  protected readonly linkedCount = computed(() => this.rows().filter((r) => r.athleteId).length);
  protected readonly missingCount = computed(() => this.rows().length - this.linkedCount());
  protected readonly errorCount = computed(() => this.rows().filter((r) => r.error).length);
  protected readonly canImport = computed(
    () =>
      this.rows().length > 0 &&
      this.rows().length <= MAX_IMPORT_ROWS &&
      this.missingCount() === 0 &&
      this.errorCount() === 0,
  );

  protected readonly searchTarget = signal<SearchTarget | null>(null);
  protected readonly searchTerm = signal('');
  protected readonly searching = signal(false);
  /** Por que a busca voltou vazia: ninguém com o nome, já está na lista ou falhou. */
  protected readonly searchNotice = signal<string | null>(null);
  protected readonly results = signal<AthleteSearchResult[]>([]);

  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly identityOf = athleteIdentity;
  protected readonly initials = initialsOf;

  protected read(): void {
    this.error.set(null);
    this.parsed.set(parseImportText(this.text(), this.division().categories));
    this.reviewing.set(true);
  }

  protected startByAccount(): void {
    this.error.set(null);
    this.parsed.set([]);
    this.reviewing.set(true);
    this.openSearch('new');
  }

  protected reset(): void {
    this.parsed.set([]);
    this.reviewing.set(false);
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

  protected remove(index: number): void {
    this.parsed.update((rows) => rows.filter((_, i) => i !== index));
    this.closeSearch();
  }

  protected openSearch(target: SearchTarget): void {
    this.searchTarget.set(target);
    this.results.set([]);
    this.searchNotice.set(null);
    this.searchTerm.set(target === 'new' ? '' : this.parsed()[target]?.name ?? '');
    if (target !== 'new') void this.runSearch();
  }

  protected closeSearch(): void {
    this.searchTarget.set(null);
    this.results.set([]);
  }

  protected async runSearch(): Promise<void> {
    const term = this.searchTerm().trim();
    if (term.length < 2) return;
    this.searching.set(true);
    this.searchNotice.set(null);
    try {
      const listed = [...this.takenUids(), ...this.parsed().map((r) => r.athleteId).filter((id): id is string => !!id)];
      const found = await this.api.search(term, listed);
      this.results.set(found);
      if (found.length === 0) this.searchNotice.set(await this.emptySearchNotice(term, listed));
    } catch {
      this.results.set([]);
      this.searchNotice.set(SEARCH_FAILED_NOTICE);
    } finally {
      this.searching.set(false);
    }
  }

  /** A busca tira quem já está na lista. Vazia, só uma segunda consulta sem esse corte separa
   *  "não tem conta" de "já está na lista". */
  private async emptySearchNotice(term: string, listed: readonly string[]): Promise<string> {
    if (listed.length === 0) return NO_ACCOUNT_NOTICE;
    const all = await this.api.search(term, []);
    if (all.length === 0) return NO_ACCOUNT_NOTICE;
    return all.length === 1
      ? `${athleteIdentityLabel(athleteIdentity(all[0]!))} já está na lista.`
      : 'Todas as contas com esse nome já estão na lista.';
  }

  protected pick(target: SearchTarget, athlete: AthleteSearchResult): void {
    const name = athleteIdentityLabel(athleteIdentity(athlete));
    if (target === 'new') {
      const line = Math.max(0, ...this.parsed().map((r) => r.line)) + 1;
      this.parsed.update((rows) => [...rows, accountRow({ uid: athlete.uid, name }, this.division().categories, line)]);
      // Continua aberta para adicionar o próximo.
      this.searchTerm.set('');
      this.results.set([]);
      this.searchNotice.set(null);
      return;
    }
    this.patchRow(target, (r) => ({ ...r, athleteId: athlete.uid, athleteName: name }));
    this.closeSearch();
  }

  protected async submit(): Promise<void> {
    if (!this.canImport()) return;
    this.saving.set(true);
    this.error.set(null);
    try {
      const out = await this.api.importEntries(this.ladderId(), this.division().id, importPayloadRows(this.rows()));
      this.parsed.set([]);
      this.text.set('');
      this.reviewing.set(false);
      this.imported.emit(out);
    } catch (e) {
      this.error.set(friendlyLadderError(e, 'Não foi possível importar a lista. Confira a lista do ranking antes de tentar de novo.'));
    } finally {
      this.saving.set(false);
    }
  }
}
