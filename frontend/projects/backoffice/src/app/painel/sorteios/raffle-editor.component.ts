import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { ConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { FieldComponent } from '../ui/field.component';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import { ToggleComponent } from '../ui/toggle.component';
import { AthletesRepository, type AthleteBaseRow } from '../atletas/data/athletes.repository';
import { ENTRY_MODE_LABELS, RAFFLE_LIMITS, STATUS_LABELS, isNoSignupMode, type EntryMode, type Raffle, type RaffleEntry } from './data/raffle';
import { raffleErrorMessage } from './data/raffle-error';
import {
  emptyRaffleForm,
  entryModeLocked,
  everyoneStripped,
  everyoneStrippedNote,
  formFromRaffle,
  formSnapshot,
  isEditableStatus,
  prizeListLocked,
  raffleFormPayload,
  rulesLocked,
  validateRaffleForm,
  type PrizeForm,
  type RaffleForm,
  type RequirementForm,
} from './data/raffle-form';
import { RAFFLE_IMAGE_SPEC, raffleImageError } from './data/raffle-image';
import { pickerAthletes } from './data/raffle-participants';
import { RafflesRepository } from './data/raffles.repository';
import { RaffleAthletePickerComponent } from './ui/raffle-athlete-picker.component';
import { RaffleStatusPillComponent, RaffleThumbComponent } from './ui/raffle-badges.component';
import { RaffleEntryModePickerComponent } from './ui/raffle-entry-mode-picker.component';
import { RafflePrizesEditorComponent, type PrizePhotoPick } from './ui/raffle-prizes-editor.component';
import { RaffleRequirementsEditorComponent } from './ui/raffle-requirements-editor.component';
import { RaffleShareCardComponent } from './ui/raffle-share-card.component';

type LoadState = 'loading' | 'ok' | 'missing' | 'error';
type Dialog = 'publish' | 'close' | 'cancel' | null;

/** Rota `novo` = sorteio novo; depois do primeiro save a URL troca para o id. */
export const NEW_RAFFLE_ROUTE_ID = 'novo';
const NOTICE_MS = 4000;
const key = (): string => crypto.randomUUID();

/**
 * Editor do sorteio: modalidade (com a lista de atletas no `selected`), textos, prazos, prêmios com
 * foto, requisitos, indicação e link.
 */
@Component({
  selector: 'bo-raffle-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { '(window:beforeunload)': 'onBeforeUnload($event)' },
  imports: [
    RouterLink,
    PanelShellComponent,
    PageHeaderComponent,
    PanelCardComponent,
    FieldComponent,
    IconComponent,
    ToggleComponent,
    ConfirmDialogComponent,
    RaffleStatusPillComponent,
    RaffleThumbComponent,
    RaffleEntryModePickerComponent,
    RaffleAthletePickerComponent,
    RafflePrizesEditorComponent,
    RaffleRequirementsEditorComponent,
    RaffleShareCardComponent,
  ],
  template: `
    <bo-panel-shell>
      <bo-page-header [title]="headerTitle()" [subtitle]="isNew() ? 'Sorteios › Novo' : 'Sorteios › Editar'">
        @if (dirty() && state() === 'ok' && editable()) {
          <span class="unsaved">Alterações não salvas</span>
        }
        @if (saved(); as r) {
          <bo-raffle-status-pill [status]="r.status" />
        }
        <a class="bo-mini-btn" routerLink="/painel/sorteios">Voltar</a>
        @if (saved(); as r) {
          @if (r.status !== 'draft') {
            <a class="bo-mini-btn" [routerLink]="['/painel/sorteios', r.id, 'console']">
              <bo-icon name="users" [size]="13" /> Console
            </a>
          }
          @if (r.status === 'open') {
            <button type="button" class="bo-mini-btn" [disabled]="busy()" (click)="dialog.set('close')">{{ noSignup() ? 'Encerrar agora' : 'Encerrar inscrições' }}</button>
          }
          @if (r.status !== 'drawn' && r.status !== 'cancelled') {
            <button type="button" class="bo-mini-btn danger" [disabled]="busy()" (click)="openCancel()">Cancelar sorteio</button>
          }
        }
        @if (editable() && state() === 'ok') {
          <button type="button" class="bo-mini-btn" [class.bo-mini-btn-primary]="!canPublish()" [disabled]="!canSave()" (click)="save()">
            @if (saving()) {
              <span class="bo-spinner small" aria-hidden="true"></span>
            }
            {{ isDraft() ? 'Salvar rascunho' : 'Salvar' }}
          </button>
          @if (canPublish()) {
            <button type="button" class="bo-mini-btn bo-mini-btn-primary" [disabled]="busy()" (click)="dialog.set('publish')">Publicar</button>
          }
        }
      </bo-page-header>

      <div class="body">
        @switch (state()) {
          @case ('loading') {
            <div class="skeleton" aria-hidden="true"></div>
          }
          @case ('missing') {
            <div class="empty">
              <bo-icon name="gift" [size]="20" />
              <p>Sorteio não encontrado</p>
              <a class="bo-mini-btn" routerLink="/painel/sorteios">Voltar aos sorteios</a>
            </div>
          }
          @case ('error') {
            <div class="bo-alert" role="alert">
              <bo-icon name="alert" [size]="16" />
              <span>{{ loadError() }}</span>
              <button type="button" class="bo-mini-btn push" (click)="load()">Tentar de novo</button>
            </div>
          }
          @default {
            <div class="stack-top">
              @if (notice(); as text) {
                <div class="bo-feedback" role="status" aria-live="polite"><bo-icon name="check" [size]="15" /><span>{{ text }}</span></div>
              }
              @if (actionError(); as text) {
                <div class="bo-alert" role="alert"><bo-icon name="alert" [size]="16" /><span>{{ text }}</span></div>
              }
              @if (visibleErrors().length > 0) {
                <div class="bo-alert" role="alert">
                  <bo-icon name="alert" [size]="16" />
                  <ul class="errors">
                    @for (e of visibleErrors(); track e) {
                      <li>{{ e }}</li>
                    }
                  </ul>
                </div>
              }
              @if (!editable()) {
                <div class="bo-alert info">
                  <bo-icon name="lock" [size]="16" />
                  <span>{{ readonlyNote() }}</span>
                </div>
              } @else if (locked()) {
                <div class="bo-alert info">
                  <bo-icon name="lock" [size]="16" />
                  <span>
                    {{ saved()!.entrantCount }} {{ saved()!.entrantCount === 1 ? 'atleta já entrou' : 'atletas já entraram' }}:
                    requisitos, indicação e suplentes ficaram travados. Texto, capa, fotos, apoiadores, prazo (só estender)
                    e quantidade (só aumentar) ainda mudam.
                  </span>
                </div>
              }
            </div>

            <div class="grid">
              <div class="main">
                <bo-panel-card kicker="Participação" title="Como os atletas entram">
                  <bo-raffle-entry-mode-picker
                    [mode]="form().entryMode"
                    [readonly]="!editable() || modeLocked()"
                    [strippedNote]="strippedNote()"
                    (modeChange)="setEntryMode($event)"
                  />
                </bo-panel-card>

                @if (selectedMode()) {
                  <bo-panel-card kicker="Participantes" title="Quem participa">
                    <bo-raffle-athlete-picker
                      [athletes]="pickerList()"
                      [selected]="form().participantUids"
                      [loading]="baseLoading()"
                      [error]="baseError()"
                      [readonly]="!editable()"
                      (selectedChange)="patch({ participantUids: $event })"
                      (retry)="loadBase()"
                    />
                  </bo-panel-card>
                }

                <bo-panel-card kicker="Sorteio" title="Textos e prazos">
                  <div class="stack">
                    <bo-field label="Título" [hint]="form().title.length + '/' + limits.titleMax">
                      <input class="bo-input" type="text" [maxLength]="limits.titleMax" placeholder="Ex.: Kit Drop Shot de verão" [value]="form().title" [disabled]="!editable()" (input)="patch({ title: text($event) })" />
                    </bo-field>
                    <bo-field label="Descrição" [hint]="form().description.length + '/' + limits.descriptionMax">
                      <textarea class="bo-input area" rows="4" [maxLength]="limits.descriptionMax" placeholder="O que está em jogo, quem apoia, como funciona a entrega." [value]="form().description" [disabled]="!editable()" (input)="patch({ description: text($event) })"></textarea>
                    </bo-field>
                    <div class="g3">
                      <bo-field [label]="noSignup() ? 'Encerra em' : 'Inscrições até'" hint="Horário do seu computador.">
                        <input class="bo-input mono" type="datetime-local" [value]="form().closesAt" [disabled]="!editable()" (input)="patch({ closesAt: text($event) })" />
                      </bo-field>
                      <bo-field label="Sorteio em (opcional)" hint="Só informa o atleta.">
                        <input class="bo-input mono" type="datetime-local" [value]="form().drawAt" [disabled]="!editable()" (input)="patch({ drawAt: text($event) })" />
                      </bo-field>
                      <bo-field label="Suplentes" [hint]="'De 0 a ' + limits.alternatesMax + '. Chamados se alguém for desclassificado.'">
                        <input class="bo-input mono" type="number" min="0" [max]="limits.alternatesMax" [value]="form().alternates" [disabled]="!editable() || locked()" (input)="patch({ alternates: number($event) })" />
                      </bo-field>
                    </div>
                    <div class="cover">
                      <bo-raffle-thumb [url]="form().coverUrl" [size]="72" />
                      <div class="cover-text">
                        <span class="lbl">Capa do link (opcional)</span>
                        <span class="hint">Sem capa, as telas usam as fotos dos prêmios. {{ imageSpec }}.</span>
                        <div class="cover-actions">
                          <label class="bo-mini-btn file" [class.disabled]="!editable() || uploading() !== null">
                            @if (uploading() === 'cover') {
                              Enviando… {{ uploadPercent() ?? 0 }}%
                            } @else {
                              <bo-icon name="camera" [size]="13" /> {{ form().coverUrl ? 'Trocar capa' : 'Enviar capa' }}
                            }
                            <input type="file" accept="image/jpeg,image/png,image/webp" aria-label="Capa do sorteio" [disabled]="!editable() || uploading() !== null" (change)="onCoverFile($event)" />
                          </label>
                          @if (form().coverUrl && editable()) {
                            <button type="button" class="bo-mini-btn" (click)="patch({ coverUrl: null })">Remover capa</button>
                          }
                        </div>
                      </div>
                    </div>
                  </div>
                </bo-panel-card>

                <bo-panel-card kicker="Requisitos" [title]="noSignup() ? 'Quem concorre' : 'Quem pode entrar'">
                  <bo-raffle-requirements-editor
                    [requirements]="form().requirements"
                    [readonly]="!editable() || locked()"
                    [declaredAllowed]="!noSignup()"
                    (requirementsChange)="setRequirements($event)"
                  />
                </bo-panel-card>
              </div>

              <div class="side">
                <bo-panel-card kicker="Prêmios" title="O que será sorteado">
                  <bo-raffle-prizes-editor
                    [prizes]="form().prizes"
                    [disabled]="!editable()"
                    [listLocked]="listLocked()"
                    [minQuantities]="minQuantities()"
                    [uploadingKey]="uploadingPrizeKey()"
                    [uploadPercent]="uploadPercent()"
                    [photoHint]="photoHint()"
                    (prizesChange)="setPrizes($event)"
                    (photoPicked)="onPrizePhoto($event)"
                  />
                </bo-panel-card>

                <bo-panel-card kicker="Chances extras" title="Indicação de amigos">
                  @if (noSignup()) {
                    <p class="hint">
                      Não vale no modo {{ modeLabel() }}: sem inscrição não há link de entrada para indicar, e cada
                      atleta concorre com 1 chance.
                    </p>
                  } @else {
                    <div class="switch">
                      <bo-toggle [checked]="form().referral.enabled" [disabled]="!editable() || locked()" ariaLabel="Indicação de amigos" (checkedChange)="patchReferral({ enabled: $event })" />
                      <span>Cada amigo que entra pelo link do atleta dá chances extras a ele. Só conta quem cumpre os requisitos.</span>
                    </div>
                    @if (form().referral.enabled) {
                      <div class="g2 referral">
                        <bo-field label="Chances por amigo" [hint]="'1 a ' + limits.ticketsPerReferralMax">
                          <input class="bo-input mono" type="number" min="1" [max]="limits.ticketsPerReferralMax" [value]="form().referral.ticketsPerReferral" [disabled]="!editable() || locked()" (input)="patchReferral({ ticketsPerReferral: number($event) })" />
                        </bo-field>
                        <bo-field label="Teto de extras" [hint]="'1 a ' + limits.maxBonusTicketsMax">
                          <input class="bo-input mono" type="number" min="1" [max]="limits.maxBonusTicketsMax" [value]="form().referral.maxBonusTickets" [disabled]="!editable() || locked()" (input)="patchReferral({ maxBonusTickets: number($event) })" />
                        </bo-field>
                      </div>
                    }
                  }
                </bo-panel-card>

                <bo-panel-card kicker="Divulgação" title="Link do sorteio">
                  @if (raffleId(); as id) {
                    <bo-raffle-share-card [raffleId]="id" [published]="saved()?.status !== 'draft'" />
                  } @else {
                    <p class="hint">O link aparece quando o rascunho for salvo.</p>
                  }
                </bo-panel-card>
              </div>
            </div>
          }
        }
      </div>

      <bo-confirm-dialog
        [open]="dialog() === 'publish'"
        title="Publicar o sorteio?"
        [description]="publishDescription()"
        confirmLabel="Publicar"
        [busy]="saving()"
        [error]="dialogError()"
        (confirmed)="publish()"
        (dismissed)="closeDialog()"
      />
      <bo-confirm-dialog
        [open]="dialog() === 'close'"
        [title]="noSignup() ? 'Encerrar o sorteio agora?' : 'Encerrar as inscrições agora?'"
        [description]="closeDescription()"
        [confirmLabel]="noSignup() ? 'Encerrar agora' : 'Encerrar inscrições'"
        tone="danger"
        [busy]="saving()"
        [error]="dialogError()"
        (confirmed)="closeEntries()"
        (dismissed)="closeDialog()"
      />
      <bo-confirm-dialog
        [open]="dialog() === 'cancel'"
        title="Cancelar o sorteio?"
        description="O link mostra que o sorteio foi cancelado, com o motivo. Não dá para desfazer."
        confirmLabel="Cancelar sorteio"
        tone="danger"
        size="md"
        [busy]="saving()"
        [confirmDisabled]="cancelReason().trim().length < limits.cancelReasonMin"
        [error]="dialogError()"
        (confirmed)="cancel()"
        (dismissed)="closeDialog()"
      >
        <bo-field label="Motivo (aparece para os atletas)" [hint]="cancelReason().length + '/' + limits.cancelReasonMax">
          <textarea class="bo-input area" rows="3" [maxLength]="limits.cancelReasonMax" [value]="cancelReason()" (input)="cancelReason.set(text($event))"></textarea>
        </bo-field>
      </bo-confirm-dialog>
      <bo-confirm-dialog
        [open]="leaveOpen()"
        title="Sair sem salvar?"
        description="As alterações deste sorteio se perdem."
        confirmLabel="Sair sem salvar"
        tone="danger"
        (confirmed)="resolveLeave(true)"
        (dismissed)="resolveLeave(false)"
      />
    </bo-panel-shell>
  `,
  styles: `
    .body { padding: 22px 32px 40px; min-width: 0; }
    @media (max-width: 760px) { .body { padding: 16px; } }
    .stack-top { display: flex; flex-direction: column; gap: 10px; margin-bottom: 16px; }
    .stack-top:empty { display: none; }
    .grid { display: grid; grid-template-columns: minmax(0, 1fr) 380px; gap: 20px; align-items: start; }
    @media (max-width: 1180px) { .grid { grid-template-columns: minmax(0, 1fr); } }
    .main, .side { display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    .stack { display: flex; flex-direction: column; gap: 16px; }
    .g2 { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px; }
    .g3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; align-items: start; }
    @media (max-width: 860px) { .g3, .g2 { grid-template-columns: minmax(0, 1fr); } }
    .mono { font-family: var(--nx-font-mono); }
    .bo-input.area { height: auto; min-height: 76px; padding: 10px 13px; resize: vertical; line-height: 1.45; font-family: var(--nx-font-ui); }
    .lbl { font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    .hint { margin: 0; font-size: 11.5px; line-height: 1.45; color: var(--nx-text-dim); }
    .cover { display: flex; gap: 14px; align-items: flex-start; }
    .cover-text { display: flex; flex-direction: column; gap: 6px; min-width: 0; }
    .cover-actions { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 2px; }
    .file { position: relative; overflow: hidden; cursor: pointer; }
    .file input { position: absolute; inset: 0; opacity: 0; cursor: pointer; }
    .file.disabled { opacity: 0.5; pointer-events: none; }
    .file:focus-within { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
    .switch { display: flex; align-items: flex-start; gap: 12px; font-size: 12.5px; line-height: 1.45; color: var(--nx-text-mute); }
    .referral { margin-top: 14px; }
    .errors { margin: 0; padding-left: 16px; display: flex; flex-direction: column; gap: 2px; }
    .bo-alert.info { border-color: var(--nx-line-strong); background: var(--nx-surface-1); color: var(--nx-text-mute); }
    .unsaved { font-family: var(--nx-font-mono); font-size: 10px; letter-spacing: 0.1em; text-transform: uppercase; color: var(--nx-pending); white-space: nowrap; }
    .bo-mini-btn { text-decoration: none; }
    .bo-mini-btn.danger { color: var(--nx-live); border-color: rgba(255, 59, 48, 0.35); }
    .bo-spinner.small { width: 13px; height: 13px; border-width: 2px; }
    .push { margin-left: auto; flex: none; }
    .skeleton { height: 420px; border-radius: var(--nx-r-4); background: var(--nx-surface-1); opacity: 0.5; }
    .empty { display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 60px 0; color: var(--nx-text-dim); text-align: center; }
    .empty p { margin: 0; font-size: 14px; color: var(--nx-text); }
  `,
})
export class RaffleEditorComponent {
  private readonly repository = inject(RafflesRepository);
  private readonly athletesRepository = inject(AthletesRepository);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);

  protected readonly limits = RAFFLE_LIMITS;
  protected readonly imageSpec = RAFFLE_IMAGE_SPEC;

  /** `null` = sorteio novo (rota `novo`). */
  protected readonly raffleId = signal<string | null>(this.routeId());
  protected readonly isNew = computed(() => this.raffleId() === null);
  protected readonly state = signal<LoadState>('loading');
  protected readonly loadError = signal('');
  /** O doc como está gravado; `null` no novo. */
  protected readonly saved = signal<Raffle | null>(null);
  protected readonly form = signal<RaffleForm>(emptyRaffleForm(Date.now(), key));
  private readonly savedJson = signal(formSnapshot(this.form()));

  protected readonly saving = signal(false);
  /** `'cover'` ou a chave do prêmio cuja foto está subindo. */
  protected readonly uploading = signal<string | null>(null);
  protected readonly uploadPercent = signal<number | null>(null);
  protected readonly submitted = signal(false);
  protected readonly actionError = signal('');
  protected readonly notice = signal('');
  protected readonly dialog = signal<Dialog>(null);
  protected readonly dialogError = signal<string | null>(null);
  protected readonly cancelReason = signal('');
  protected readonly leaveOpen = signal(false);
  private leaveResolver: ((ok: boolean) => void) | null = null;
  private noticeTimer: ReturnType<typeof setTimeout> | null = null;

  protected readonly isDraft = computed(() => (this.saved()?.status ?? 'draft') === 'draft');
  protected readonly editable = computed(() => {
    const r = this.saved();
    return r === null || isEditableStatus(r.status);
  });
  protected readonly locked = computed(() => rulesLocked(this.saved()));
  protected readonly modeLocked = computed(() => entryModeLocked(this.saved()));
  protected readonly everyone = computed(() => this.form().entryMode === 'everyone');
  protected readonly selectedMode = computed(() => this.form().entryMode === 'selected');
  /** Sem inscrição pelo atleta (`everyone`, `selected`). */
  protected readonly noSignup = computed(() => isNoSignupMode(this.form().entryMode));
  protected readonly modeLabel = computed(() => ENTRY_MODE_LABELS[this.form().entryMode]);
  /** Sem inscrição, o que o form tem e não vai para o servidor (declarados, indicação). */
  protected readonly stripped = computed(() => (this.noSignup() && !this.locked() ? everyoneStripped(this.form()) : null));
  protected readonly strippedNote = computed(() => everyoneStrippedNote(this.stripped()));
  protected readonly publishDescription = computed(() => {
    if (this.everyone()) {
      return 'O link passa a abrir para todos os atletas. Concorrem todos os atletas ativos com o app instalado que cumprem os requisitos, sem inscrição. A modalidade não muda mais.';
    }
    if (this.selectedMode()) {
      const n = this.form().participantUids.length;
      return `O link passa a abrir para os atletas. Concorrem só os ${n.toLocaleString('pt-BR')} atletas escolhidos, sem inscrição; os requisitos travam. A modalidade não muda mais.`;
    }
    return 'O link passa a abrir para todos os atletas e as inscrições começam. Os requisitos travam no primeiro participante.';
  });
  protected readonly closeDescription = computed(() =>
    this.noSignup()
      ? 'O sorteio fica pronto para sortear pelo console. Não dá para reabrir.'
      : 'Ninguém mais entra. Depois é só sortear pelo console. Não dá para reabrir.',
  );

  /** Base de atletas (a mesma da tela Atletas), carregada quando a modalidade é `selected`. */
  private readonly baseRows = signal<AthleteBaseRow[] | null>(null);
  protected readonly baseLoading = signal(false);
  protected readonly baseError = signal('');
  /** Entradas gravadas do `selected`: nome e foto de quem saiu da base ativa. */
  private readonly savedEntries = signal<ReadonlyMap<string, RaffleEntry>>(new Map());
  protected readonly pickerList = computed(() =>
    pickerAthletes(this.baseRows() ?? [], this.form().participantUids, this.savedEntries()),
  );
  protected readonly listLocked = computed(() => prizeListLocked(this.saved()));
  protected readonly minQuantities = computed<ReadonlyMap<string, number>>(() => {
    const r = this.saved();
    return r?.status === 'open' ? new Map(r.prizes.map((p) => [p.id, p.quantity])) : new Map();
  });
  protected readonly dirty = computed(() => formSnapshot(this.form()) !== this.savedJson());
  protected readonly busy = computed(() => this.saving() || this.uploading() !== null);
  protected readonly errors = computed(() => validateRaffleForm(this.form(), Date.now(), this.saved()));
  protected readonly visibleErrors = computed(() => (this.submitted() ? this.errors() : []));
  protected readonly canSave = computed(() => !this.busy() && (this.isNew() || this.dirty()));
  protected readonly canPublish = computed(() => this.isDraft() && this.state() === 'ok');
  protected readonly uploadingPrizeKey = computed(() => {
    const u = this.uploading();
    return u === null || u === 'cover' ? null : u;
  });
  protected readonly headerTitle = computed(() => this.saved()?.title || (this.isNew() ? 'Novo sorteio' : 'Sorteio'));
  protected readonly photoHint = computed(() =>
    this.isNew() ? 'Ao escolher a primeira foto o rascunho é salvo (a foto precisa do id do sorteio).' : '',
  );
  protected readonly readonlyNote = computed(() => {
    const r = this.saved();
    if (!r) return '';
    const base = `Sorteio ${STATUS_LABELS[r.status].toLowerCase()}: só leitura.`;
    return r.status === 'cancelled' && r.cancelReason ? `${base} Motivo: ${r.cancelReason}` : base;
  });

  constructor() {
    inject(DestroyRef).onDestroy(() => {
      if (this.noticeTimer !== null) clearTimeout(this.noticeTimer);
    });
    void this.load();
  }

  private routeId(): string | null {
    const id = this.route.snapshot.paramMap.get('id');
    return !id || id === NEW_RAFFLE_ROUTE_ID ? null : id;
  }

  async load(): Promise<void> {
    const id = this.raffleId();
    if (id === null) {
      this.state.set('ok');
      return;
    }
    this.state.set('loading');
    try {
      const raffle = await this.repository.get(id);
      if (!raffle) {
        this.state.set('missing');
        return;
      }
      await this.applySaved(raffle);
      this.state.set('ok');
    } catch (error) {
      this.loadError.set(`Não foi possível carregar o sorteio. ${raffleErrorMessage(error)}`);
      this.state.set('error');
    }
  }

  /** No `selected`, a lista de escolhidos vem das entradas (o doc não guarda a lista). */
  private async applySaved(raffle: Raffle): Promise<void> {
    const entries = raffle.entryMode === 'selected' ? await this.repository.allEntries(raffle.id) : [];
    const form = formFromRaffle(raffle, key, entries.map((e) => e.uid));
    this.savedEntries.set(new Map(entries.map((e) => [e.uid, e])));
    this.saved.set(raffle);
    this.form.set(form);
    this.savedJson.set(formSnapshot(form));
    if (raffle.entryMode === 'selected') void this.loadBase();
  }

  /** Carrega a base de atletas uma vez (é uma leitura grande: a base inteira). */
  async loadBase(): Promise<void> {
    if (this.baseLoading() || (this.baseRows() !== null && !this.baseError())) return;
    this.baseLoading.set(true);
    this.baseError.set('');
    try {
      const base = await this.athletesRepository.athleteBase(true);
      this.baseRows.set(base.rows);
    } catch (error) {
      this.baseError.set(`Não foi possível carregar os atletas. ${raffleErrorMessage(error)}`);
    } finally {
      this.baseLoading.set(false);
    }
  }

  // ---------- edição ----------

  protected patch(change: Partial<RaffleForm>): void {
    this.form.update((f) => ({ ...f, ...change }));
  }

  protected patchReferral(change: Partial<RaffleForm['referral']>): void {
    this.form.update((f) => ({ ...f, referral: { ...f.referral, ...change } }));
  }

  protected setPrizes(prizes: PrizeForm[]): void {
    this.patch({ prizes });
  }

  protected setRequirements(requirements: RequirementForm[]): void {
    this.patch({ requirements });
  }

  /** Troca a modalidade; o form guarda declarados e indicação (o aviso diz que saem ao salvar). */
  protected setEntryMode(entryMode: EntryMode): void {
    if (this.modeLocked()) return;
    this.patch({ entryMode });
    if (entryMode === 'selected') void this.loadBase();
  }

  // ---------- gravar ----------

  /** Grava (cria ou edita) e relê o doc. Devolve o id, ou `null` se não deu. */
  protected async save(): Promise<string | null> {
    this.submitted.set(true);
    this.actionError.set('');
    if (this.errors().length > 0) return null;
    this.saving.set(true);
    try {
      const wasNew = this.isNew();
      const strippedNote = this.strippedNote();
      const id = await this.repository.upsert(raffleFormPayload(this.form(), this.raffleId(), this.saved()));
      await this.reload(id);
      this.submitted.set(false);
      if (wasNew) {
        await this.router.navigate(['/painel/sorteios', id], { replaceUrl: true });
      }
      const saved = wasNew ? 'Rascunho criado.' : 'Alterações salvas.';
      this.showNotice(strippedNote ? `${saved} Requisitos declarados e indicação saíram: não valem no modo ${this.modeLabel()}.` : saved);
      return id;
    } catch (error) {
      this.actionError.set(raffleErrorMessage(error));
      return null;
    } finally {
      this.saving.set(false);
    }
  }

  private async reload(id: string): Promise<void> {
    this.raffleId.set(id);
    const raffle = await this.repository.get(id);
    if (raffle) await this.applySaved(raffle);
  }

  /** Para subir foto o sorteio precisa de id: no novo, salva o rascunho antes. */
  private async ensureSaved(): Promise<string | null> {
    const id = this.raffleId();
    if (id !== null) return id;
    return this.save();
  }

  protected async publish(): Promise<void> {
    this.dialogError.set(null);
    const id = this.dirty() || this.isNew() ? await this.save() : this.raffleId();
    if (id === null) {
      this.dialogError.set(this.actionError() || 'Corrija os campos destacados antes de publicar.');
      return;
    }
    await this.runAction(() => this.repository.publish(id), 'Sorteio publicado. O link já abre para os atletas.');
  }

  protected async closeEntries(): Promise<void> {
    const id = this.raffleId();
    if (id) await this.runAction(() => this.repository.close(id), 'Inscrições encerradas. Sorteie pelo console.');
  }

  protected openCancel(): void {
    this.cancelReason.set('');
    this.dialog.set('cancel');
  }

  protected async cancel(): Promise<void> {
    const id = this.raffleId();
    const reason = this.cancelReason().trim();
    if (id) await this.runAction(() => this.repository.cancel(id, reason), 'Sorteio cancelado.');
  }

  private async runAction(action: () => Promise<void>, success: string): Promise<void> {
    const id = this.raffleId();
    if (id === null) return;
    this.saving.set(true);
    this.dialogError.set(null);
    try {
      await action();
      await this.reload(id);
      this.dialog.set(null);
      this.showNotice(success);
    } catch (error) {
      this.dialogError.set(raffleErrorMessage(error));
    } finally {
      this.saving.set(false);
    }
  }

  protected closeDialog(): void {
    if (this.saving()) return;
    this.dialog.set(null);
    this.dialogError.set(null);
  }

  // ---------- fotos ----------

  protected async onCoverFile(event: Event): Promise<void> {
    const file = this.takeFile(event);
    if (!file) return;
    const url = await this.upload(file, 'cover');
    if (url) this.patch({ coverUrl: url });
  }

  protected async onPrizePhoto(pick: PrizePhotoPick): Promise<void> {
    // Pela posição: salvar o rascunho novo relê o doc e troca as chaves locais.
    const index = this.form().prizes.findIndex((p) => p.key === pick.key);
    if (index < 0) return;
    const url = await this.upload(pick.file, pick.key, index);
    if (url === null) return;
    this.setPrizes(this.form().prizes.map((p, i) => (i === index ? { ...p, imageUrl: url } : p)));
  }

  /** Valida, garante o id e sobe. Devolve a URL, ou `null` (com o erro na tela). */
  private async upload(file: File, target: string, prizeIndex = -1): Promise<string | null> {
    this.actionError.set('');
    const problem = raffleImageError(file);
    if (problem) {
      this.actionError.set(problem);
      return null;
    }
    const id = await this.ensureSaved();
    if (id === null) {
      if (this.errors().length > 0) this.actionError.set('Para enviar fotos, salve o rascunho: corrija os campos acima.');
      return null;
    }
    const uploadingKey = prizeIndex >= 0 ? (this.form().prizes[prizeIndex]?.key ?? target) : target;
    this.uploading.set(uploadingKey);
    this.uploadPercent.set(0);
    try {
      const url = await this.repository.uploadImage(id, file, (p) => this.uploadPercent.set(p));
      this.showNotice('Foto enviada. Salve para gravar no sorteio.');
      return url;
    } catch (error) {
      this.actionError.set(`Não foi possível enviar a foto. ${raffleErrorMessage(error)}`);
      return null;
    } finally {
      this.uploading.set(null);
      this.uploadPercent.set(null);
    }
  }

  private takeFile(event: Event): File | null {
    const el = event.target as HTMLInputElement;
    const file = el.files?.[0] ?? null;
    el.value = '';
    return file;
  }

  private showNotice(text: string): void {
    this.notice.set(text);
    if (this.noticeTimer !== null) clearTimeout(this.noticeTimer);
    this.noticeTimer = setTimeout(() => this.notice.set(''), NOTICE_MS);
  }

  protected text(event: Event): string {
    return (event.target as HTMLInputElement | HTMLTextAreaElement).value;
  }

  protected number(event: Event): number {
    const n = Number((event.target as HTMLInputElement).value);
    return Number.isFinite(n) ? n : 0;
  }

  // ---------- sair com alteração ----------

  canLeave(): boolean | Promise<boolean> {
    if (!this.dirty() || this.state() !== 'ok' || !this.editable()) return true;
    this.leaveOpen.set(true);
    return new Promise<boolean>((resolve) => (this.leaveResolver = resolve));
  }

  protected resolveLeave(ok: boolean): void {
    this.leaveOpen.set(false);
    this.leaveResolver?.(ok);
    this.leaveResolver = null;
  }

  protected onBeforeUnload(event: BeforeUnloadEvent): void {
    if (this.dirty() && this.state() === 'ok' && this.editable()) event.preventDefault();
  }
}
