import { participantUnit } from '../data/team-size';
import { qualifyLinkOfMain } from '../data/qualify-link';
import { DRAW_WAITING_TITLE, mainDrawGate, nestQualifyCategories, type MainDrawGate } from './qualify-category-view';
import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  Injector,
  afterNextRender,
  computed,
  effect,
  inject,
  input,
  signal,
  viewChild,
} from '@angular/core';
import { RouterLink } from '@angular/router';
import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import { environment } from '../../../environments/environment';
import { listInscriptions, type TournamentInscription } from '../data/inscriptions-repository';
import { listMatches } from '../data/matches-repository';
import { cancelTournament, closeTournamentRegistrations, reopenTournamentRegistrations } from '../data/organizer-ops.service';
import { isPaidRegistrationsRejection } from '../data/tournament-cancel-escalation';
import type { OrganizerTournament, OrganizerTournamentSponsor, OrganizerTournamentStatus } from '../data/tournament.model';
import { EMPTY_TOURNAMENT_COLLECTED, formatCentsShort } from '../data/tournament-collected';
import { reviewKpiLabel, type TournamentReviewSummary } from '../data/tournament-reviews';
import { watchTournamentReviewSummary } from '../data/tournament-reviews-repository';
import { tournamentUsesUniform } from '../data/uniforms';
import { addTournamentSponsor, getTournament, removeTournamentSponsor, validateSponsorLogoFile } from '../data/tournaments-repository';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgFormFieldComponent } from '../ui/form-field.component';
import { OgIconComponent, type OgIconName } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import { OgCompartilharTorneioDialogComponent } from './compartilhar-torneio-dialog.component';
import { OgCompartilharPodioDialogComponent } from '../podio/compartilhar-podio-dialog.component';
import { podiumOf } from '../podio/podio';
import type { TournamentMatch } from '../data/matches-repository';

const STATUS_LABEL: Record<OrganizerTournamentStatus, string> = {
  inscricoes: 'Inscrições abertas',
  encerradas: 'Inscrições encerradas',
  andamento: 'Em andamento',
  concluido: 'Concluído',
  cancelado: 'Cancelado',
};

/** Ações do torneio que passam pelo diálogo de confirmação. `cancelPaid` não é um botão: é o
 *  segundo degrau do cancelamento, quando o servidor recusa por haver inscrições pagas. */
type PendingAction = 'close' | 'reopen' | 'cancel' | 'cancelPaid';

const CONFIRM_COPY: Record<PendingAction, { title: string; message: string; confirmLabel: string }> = {
  close: {
    title: 'Encerrar inscrições?',
    message:
      'As inscrições de TODAS as categorias deste torneio fecham. Quem já se inscreveu continua na lista; ninguém novo entra.',
    confirmLabel: 'Encerrar inscrições',
  },
  reopen: {
    title: 'Reabrir inscrições?',
    message:
      'As inscrições de todas as categorias voltam a aceitar duplas até o prazo de inscrição. Se o prazo já passou, edite o torneio e estenda a data antes de reabrir.',
    confirmLabel: 'Reabrir inscrições',
  },
  cancel: {
    title: 'Cancelar torneio?',
    message: 'Os atletas inscritos serão notificados e o torneio sai do catálogo público.',
    confirmLabel: 'Cancelar torneio',
  },
  cancelPaid: {
    title: 'Há inscrições pagas',
    message:
      'Este torneio já tem inscrições pagas. Cancelar mesmo assim é possível, mas a plataforma não estorna — a devolução fica por sua conta, combinada fora dela.',
    confirmLabel: 'Cancelar mesmo assim',
  },
};

/** Atalhos do torneio no telefone — os mesmos itens da sidebar contextual (nível torneio). */
interface ToolLink {
  label: string;
  icon: OgIconName;
  path: string;
  badge: number | null;
}

const SHORT_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'short' });

interface CategoriaRow {
  id: string;
  name: string;
  taken: number;
  total: number | null;
  pagas: number;
  pend: number;
  full: boolean;
  /** "duplas" ou "equipes" (categoria trio/quarteto/quinteto). */
  unit: string;
  /** Chave já sorteada (categoria com jogos) — regerar apagaria resultados. */
  hasMatches: boolean;
  /** Final decidida — a categoria tem pódio pra compartilhar. */
  hasPodium: boolean;
  /** Qualify aninhado nesta principal (`null` = categoria comum). */
  qualify: QualifyNested | null;
  /** Sorteio da principal: `waiting` enquanto o qualify não terminou. */
  gate: MainDrawGate;
}

interface QualifyNested {
  id: string;
  name: string;
  taken: number;
  total: number | null;
  unit: string;
  /** Vagas na chave principal. */
  spots: number;
}

/** Visão geral do torneio — hub do nível 2 da cascata: KPIs + grade de categorias,
 *  onde o organizador seleciona a categoria pra descer ao nível 3 (operação). As telas
 *  de inscritos e jogos que viviam em abas aqui viraram itens da sidebar contextual. */
@Component({
  selector: 'og-torneio-detalhe',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { '(document:keydown.escape)': 'closeActions()' },
  imports: [
    RouterLink,
    OgPageHeaderComponent,
    OgIconComponent,
    OgPillComponent,
    NxSpinnerComponent,
    OgCompartilharTorneioDialogComponent,
    OgCompartilharPodioDialogComponent,
    OgConfirmDialogComponent,
    OgFormFieldComponent,
  ],
  template: `
    <og-page-header [title]="tournament()?.name ?? 'Torneio'" [subtitle]="headerSubtitle()">
      @if (tournament(); as t) {
        @if (canShare()) {
          <button type="button" class="og-mini-btn og-mini-btn-primary og-torneio-hdr-act og-torneio-share" (click)="shareOpen.set(true)">
            <og-icon name="share" [size]="14" />Compartilhar
          </button>
        }
        @if (podiumCount() > 0) {
          <button type="button" class="og-mini-btn og-torneio-hdr-act" (click)="openPodium(null)">
            <og-icon name="trophy" [size]="14" />Compartilhar pódio
          </button>
        }
        @if (t.status === 'inscricoes') {
          <button type="button" class="og-ghost-btn og-torneio-hdr-act" [disabled]="acting()" (click)="ask('close')">
            @if (actingKind() === 'close') {
              <app-nx-spinner [size]="12" />
            }
            {{ actingKind() === 'close' ? 'Encerrando…' : 'Encerrar inscrições' }}
          </button>
        }
        @if (t.status === 'encerradas') {
          <button type="button" class="og-ghost-btn og-torneio-hdr-act" [disabled]="acting()" (click)="ask('reopen')">
            @if (actingKind() === 'reopen') {
              <app-nx-spinner [size]="12" />
            }
            {{ actingKind() === 'reopen' ? 'Reabrindo…' : 'Reabrir inscrições' }}
          </button>
        }
        @if (t.status !== 'cancelado' && t.status !== 'concluido') {
          <button type="button" class="og-ghost-btn og-torneio-danger og-torneio-hdr-act" [disabled]="acting()" (click)="ask('cancel')">
            @if (actingKind() === 'cancel') {
              <app-nx-spinner [size]="12" />
            }
            {{ actingKind() === 'cancel' ? 'Cancelando…' : 'Cancelar torneio' }}
          </button>
        }
        <a class="og-mini-btn og-torneio-hdr-act" routerLink="/painel/novo-torneio" [queryParams]="{ editar: t.id }"
          ><og-icon name="edit" [size]="14" />Editar torneio</a
        >
      }
    </og-page-header>

    <div class="og-content">
      @if (loading()) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Carregando torneio…</div>
      } @else if (!tournament()) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Torneio não encontrado.</div>
      } @else {
        @if (tournament(); as t) {
          <div class="og-torneio-hero">
            @if (cover(); as capa) {
              @if (!coverFailed()) {
                <img [src]="capa" alt="" aria-hidden="true" (error)="coverFailed.set(true)" />
              }
            }
            <div class="og-torneio-hero-bar">
              <div class="og-torneio-hero-chips">
                <span class="og-torneio-hero-status" [attr.data-status]="t.status">{{ statusLabel() }}</span>
                <span class="og-torneio-hero-chip">{{ heroPlaceDate() }}</span>
              </div>
              @if (fillPct() !== null) {
                <span class="og-torneio-hero-chip">{{ fillPct() }}% das vagas preenchidas</span>
              }
            </div>
          </div>
        }
        <!-- Só no telefone (o CSS acende): o subtítulo do cabeçalho some abaixo de 1024px e as
             ações do cabeçalho abaixo de 640px — status, data, local e ações voltam aqui, com
             alvos de 48px. Encerrar/cancelar ficam na folha "Mais ações". -->
        @if (tournament(); as t) {
          <div class="og-torneio-m">
            <span class="og-torneio-m-status" [attr.data-status]="t.status">{{ statusLabel() }}</span>
            <div class="og-torneio-m-meta">
              <span><og-icon name="calendar" [size]="16" />{{ shareDateLabel() ?? 'Data a definir' }}</span>
              <span><og-icon name="pin" [size]="16" />{{ sharePlace() ?? 'Local a definir' }}</span>
            </div>
            <div class="og-torneio-m-actions">
              @if (canShare()) {
                <button type="button" class="og-torneio-m-btn primary" (click)="shareOpen.set(true)">
                  <og-icon name="share" [size]="18" />Compartilhar
                </button>
              }
              @if (podiumCount() > 0) {
                <button type="button" class="og-torneio-m-btn" (click)="openPodium(null)">
                  <og-icon name="trophy" [size]="17" />Pódio
                </button>
              }
              <a class="og-torneio-m-btn" routerLink="/painel/novo-torneio" [queryParams]="{ editar: t.id }">
                <og-icon name="edit" [size]="17" />Editar
              </a>
              @if (hasSheetActions()) {
                <button
                  #actionsTrigger
                  type="button"
                  class="og-torneio-m-btn icon"
                  aria-label="Mais ações do torneio"
                  aria-haspopup="dialog"
                  [disabled]="acting()"
                  (click)="openActions()"
                >
                  <og-icon name="more" [size]="20" />
                </button>
              }
            </div>
            @if (collected().toVerifyCents > 0) {
              <a class="og-torneio-m-alert" [routerLink]="['/painel/eventos', id(), 'inscricoes']">
                <og-icon name="alert" [size]="18" />
                <span>
                  <strong>{{ money(collected().toVerifyCents) }} a conferir</strong>
                  <small>Pagamentos diretos esperando sua confirmação</small>
                </span>
                <og-icon name="chevron" [size]="16" />
              </a>
            }
          </div>
        }
        @if (feedback(); as fb) {
          <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
        }
        <section class="og-torneio-kpis" aria-label="Resumo do torneio">
          <a class="og-card og-card-pad-sm og-torneio-kpi og-torneio-kpi-link" [routerLink]="['/painel/eventos', id(), 'inscricoes']">
            <div class="og-torneio-kpi-head">
              <span class="og-kpi-label">Inscritos</span>
              <og-icon class="og-torneio-kpi-icon" name="users" [size]="20" />
            </div>
            <div class="og-kpi-value">{{ inscritosCount() }}</div>
          </a>
          <a class="og-card og-card-pad-sm og-torneio-kpi og-torneio-kpi-link" [routerLink]="['/painel/eventos', id(), 'inscricoes']">
            <div class="og-torneio-kpi-head">
              <span class="og-kpi-label">Pendentes</span>
              <og-icon class="og-torneio-kpi-icon orange" name="clock" [size]="20" />
            </div>
            <div class="og-kpi-value orange">{{ pendentesCount() }}</div>
          </a>
          <div class="og-card og-card-pad-sm og-torneio-kpi">
            <div class="og-torneio-kpi-head">
              <span class="og-kpi-label">Categorias</span>
              <og-icon class="og-torneio-kpi-icon" name="grid" [size]="20" />
            </div>
            <div class="og-kpi-value">{{ categoriasCount() }}</div>
          </div>
          <div class="og-card og-card-pad-sm og-torneio-kpi">
            <div class="og-torneio-kpi-head">
              <span class="og-kpi-label">Arrecadado</span>
              <og-icon class="og-torneio-kpi-icon green" name="cash" [size]="20" />
            </div>
            <div class="og-kpi-value green">{{ money(collected().totalCents) }}</div>
            @if (collectedSplit(); as split) {
              <div class="og-torneio-kpi-split">{{ split }}</div>
            }
          </div>
          <a class="og-card og-card-pad-sm og-torneio-kpi og-torneio-kpi-link" [routerLink]="['/painel/eventos', id(), 'avaliacoes']">
            <div class="og-torneio-kpi-head">
              <span class="og-kpi-label">Avaliação</span>
              <og-icon class="og-torneio-kpi-icon" name="star" [size]="20" />
            </div>
            <div class="og-kpi-value" [class.dim]="reviewKpi() === '—'">{{ reviewKpi() }}</div>
          </a>
        </section>

        <!-- Só no telefone: a sidebar contextual vira gaveta, e as ferramentas do torneio
             ficavam a dois toques. Aqui ficam na tela, com o número de pendentes. -->
        <nav class="og-torneio-tools" aria-label="Gerenciar torneio">
          <h2 class="og-torneio-m-title">Gerenciar torneio</h2>
          <div class="og-torneio-tools-grid">
            @for (tool of tools(); track tool.path) {
              <a class="og-torneio-tool" [routerLink]="['/painel/eventos', id(), tool.path]">
                <og-icon [name]="tool.icon" [size]="22" [strokeWidth]="1.9" />
                <span>{{ tool.label }}</span>
                @if (tool.badge) {
                  <span class="og-torneio-tool-badge" [attr.aria-label]="tool.badge + ' pendentes'">{{ tool.badge }}</span>
                }
              </a>
            }
          </div>
        </nav>

        <section class="og-card og-torneio-section" aria-labelledby="og-torneio-cats-title">
        <div class="og-torneio-section-head">
          <div class="og-card-head-text">
            <div class="og-card-kicker og-torneio-kicker-orange">Categorias · passo 2</div>
            <h2 id="og-torneio-cats-title" class="og-torneio-section-title">Categorias — selecione para gerenciar</h2>
          </div>
          <div class="og-page-header-spacer"></div>
          <!-- Categoria nova entra pelo wizard de edição, direto no passo Categorias. -->
          <a class="og-mini-btn og-torneio-add-btn og-torneio-cats-add" routerLink="/painel/novo-torneio" [queryParams]="{ editar: id(), passo: 'categories' }">
            <og-icon name="plus" [size]="14" />Adicionar categoria
          </a>
        </div>

        <div class="og-torneio-cats-grid">
          @for (c of categoriaRows(); track c.id) {
            <article class="og-torneio-cat">
              <a class="og-torneio-cat-body" [routerLink]="['/painel/eventos', id(), 'categorias', c.id]">
                <div class="og-torneio-cat-top">
                  <h3 class="og-torneio-cat-name">{{ c.name }}</h3>
                  <og-pill [tone]="c.hasMatches || c.total == null ? 'dim' : c.full ? 'green' : 'orange'">
                    {{ c.hasMatches ? 'Chave gerada' : c.total == null ? 'Sem limite' : c.full ? 'Lotado' : 'Abertas' }}
                  </og-pill>
                </div>
                @if (c.total != null) {
                  <div class="og-torneio-cat-progress">
                    <div class="row">
                      <span class="frac"><strong>{{ c.taken }}</strong>/{{ c.total }} {{ c.unit }}</span>
                      <span class="pct" [class.full]="c.full">{{ pct(c) }}%</span>
                    </div>
                    <div class="og-torneio-cat-bar" [class.full]="c.full"><span [style.width.%]="pct(c)"></span></div>
                  </div>
                } @else {
                  <div class="og-torneio-cat-progress">
                    <div class="row"><span class="frac"><strong>{{ c.taken }}</strong> {{ c.unit }} inscritas</span></div>
                  </div>
                }
                <div class="og-torneio-cat-pay">
                  <span class="paid"><og-icon name="check" [size]="14" [strokeWidth]="2.4" />{{ c.pagas }} pagas</span>
                  @if (c.pend > 0) {
                    <span class="pend"><og-icon name="clock" [size]="14" />{{ c.pend }} pend.</span>
                  }
                  <og-icon class="og-torneio-cat-chev" name="chevron" [size]="16" />
                </div>
                @if (c.gate.state === 'waiting') {
                  <div class="og-torneio-cat-qwait">Aguardando {{ c.gate.spots }} classificados do qualify</div>
                }
              </a>
              @if (c.qualify; as q) {
                <a class="og-torneio-cat-qualify" [routerLink]="['/painel/eventos', id(), 'categorias', q.id]">
                  <og-pill tone="dim">Qualify</og-pill>
                  <span class="og-torneio-cat-qualify-name">{{ q.name }}</span>
                  <span class="og-torneio-cat-qualify-meta">
                    {{ q.taken }}{{ q.total != null ? '/' + q.total : '' }} {{ q.unit }} · {{ q.spots }} vagas na chave principal
                  </span>
                  <og-icon name="chevron" [size]="13" />
                </a>
              }
              <div class="og-torneio-cat-cta" [class.link-only]="(!c.full || c.hasMatches) && !c.hasPodium">
                <a class="og-torneio-cat-cta-link" [routerLink]="['/painel/eventos', id(), 'categorias', c.id]">
                  Gerenciar categoria
                  <og-icon name="chevron" [size]="14" />
                </a>
                <div class="og-page-header-spacer"></div>
                <!-- Some quando a chave já foi gerada (categoria com jogos) — regerar apagaria resultados. -->
                @if (c.full && !c.hasMatches) {
                  @if (c.gate.state === 'waiting') {
                    <button type="button" class="og-mini-btn og-mini-btn-primary" disabled [title]="drawWaitingTitle">
                      <og-icon name="bracket" [size]="14" />Gerar chave
                    </button>
                  } @else {
                    <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', id(), 'categorias', c.id, 'seeds']">
                      <og-icon name="bracket" [size]="14" />Gerar chave
                    </a>
                  }
                }
                @if (c.hasPodium) {
                  <button type="button" class="og-mini-btn og-mini-btn-primary" (click)="openPodium(c.id)">
                    <og-icon name="trophy" [size]="14" />Pódio
                  </button>
                }
              </div>
            </article>
          } @empty {
            <p class="og-empty">Nenhuma categoria cadastrada ainda</p>
          }
        </div>
        </section>

        <section class="og-card og-torneio-section" aria-labelledby="og-torneio-sponsors-title">
          <div class="og-torneio-section-head">
            <div class="og-card-head-text">
              <div class="og-card-kicker">Marketing</div>
              <h2 id="og-torneio-sponsors-title" class="og-torneio-section-title">Patrocinadores</h2>
            </div>
            <div class="og-page-header-spacer"></div>
            @if (!addingSponsor()) {
              <button
                type="button"
                class="og-mini-btn og-torneio-add-btn og-sponsor-add-btn"
                aria-label="Adicionar patrocinador"
                (click)="startAddSponsor()"
              >
                <og-icon name="plus" [size]="14" /><span>Adicionar<span class="og-sponsor-add-btn-long"> patrocinador</span></span>
              </button>
            }
          </div>

          @if (addingSponsor()) {
            <button type="button" class="og-sponsor-scrim" aria-label="Fechar" (click)="cancelAddSponsor()"></button>
            <div class="og-sponsor-add" role="group" aria-label="Novo patrocinador">
              <div class="og-sponsor-add-title">Novo patrocinador</div>
              <div class="og-sponsor-add-logo">
                @if (sponsorLogoPreview(); as preview) {
                  <img [src]="preview" alt="" />
                } @else {
                  <span class="og-sponsor-add-logo-empty">Logo</span>
                }
              </div>
              <div class="og-sponsor-add-fields">
                <og-form-field label="Nome do patrocinador">
                  <input
                    class="og-input-el"
                    type="text"
                    [value]="sponsorName()"
                    (input)="onSponsorNameInput($event)"
                    placeholder="Nome da empresa"
                  />
                </og-form-field>
                <button type="button" class="og-ghost-btn" [disabled]="sponsorSaving()" (click)="sponsorLogoInput.click()">
                  {{ sponsorLogoFile() ? 'Trocar logo' : 'Escolher logo' }}
                </button>
                <input #sponsorLogoInput type="file" accept="image/*" hidden (change)="onSponsorLogoPicked($event)" />
              </div>
              @if (sponsorError(); as e) {
                <p class="og-sponsor-error">{{ e }}</p>
              }
              <div class="og-sponsor-add-actions">
                <button type="button" class="og-ghost-btn" [disabled]="sponsorSaving()" (click)="cancelAddSponsor()">Cancelar</button>
                <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="!canSaveSponsor()" (click)="submitSponsor()">
                  @if (sponsorSaving()) {
                    <app-nx-spinner [size]="12" tone="dark" />
                  }
                  {{ sponsorSaving() ? 'Salvando…' : 'Adicionar' }}
                </button>
              </div>
            </div>
          }

          <div class="og-sponsor-grid">
            @for (s of sponsors(); track s.id) {
              <div class="og-sponsor-chip">
                <img class="og-sponsor-logo" [src]="s.logoUrl" [alt]="s.name" />
                <span class="og-sponsor-name">{{ s.name }}</span>
                <button type="button" class="og-mini-btn og-mini-btn-danger" (click)="askRemoveSponsor(s)">Remover</button>
              </div>
            } @empty {
              @if (!addingSponsor()) {
                <div class="og-sponsor-empty">
                  <span class="og-sponsor-empty-ico"><og-icon name="store" [size]="20" /></span>
                  <span class="og-sponsor-empty-text">
                    <strong>Nenhum patrocinador cadastrado ainda.</strong>
                    <small>Adicione marcas parceiras para exibir nos placares e na transmissão do torneio.</small>
                  </span>
                </div>
              }
            }
          </div>
        </section>
      }
    </div>

    @if (sponsorPendingRemoval(); as s) {
      <og-confirm-dialog
        title="Remover patrocinador?"
        [message]="'&quot;' + s.name + '&quot; sai da lista do torneio.'"
        confirmLabel="Remover"
        [destructive]="true"
        [busy]="sponsorRemoving()"
        [error]="sponsorRemoveError()"
        (confirmed)="confirmRemoveSponsor(s)"
        (cancelled)="sponsorPendingRemoval.set(null)"
      />
    }

    @if (pending(); as action) {
      <og-confirm-dialog
        [title]="confirmCopy(action).title"
        [message]="confirmCopy(action).message"
        [confirmLabel]="confirmCopy(action).confirmLabel"
        [destructive]="action !== 'close'"
        [busy]="acting()"
        [error]="actionError()"
        (confirmed)="confirmPending(action)"
        (cancelled)="dismissPending()"
      />
    }

    @if (actionsOpen()) {
      @if (tournament(); as t) {
        <div class="og-torneio-sheet-backdrop" (click)="closeActions()">
          <div class="og-torneio-sheet" role="dialog" aria-modal="true" aria-labelledby="og-torneio-sheet-title" (click)="$event.stopPropagation()">
            <div class="og-torneio-sheet-head">
              <h2 id="og-torneio-sheet-title">Ações do torneio</h2>
              <button #sheetClose type="button" class="og-torneio-sheet-close" aria-label="Fechar" (click)="closeActions()">
                <og-icon name="close" [size]="20" />
              </button>
            </div>
            @if (t.status === 'inscricoes') {
              <button type="button" class="og-torneio-sheet-item" (click)="askFromSheet('close')">
                <span class="og-torneio-sheet-ico pend"><og-icon name="clock" [size]="19" /></span>
                <span>
                  <strong>Encerrar inscrições</strong>
                  <small>Fecha todas as categorias. Quem já entrou continua.</small>
                </span>
              </button>
            }
            @if (t.status === 'encerradas') {
              <button type="button" class="og-torneio-sheet-item" (click)="askFromSheet('reopen')">
                <span class="og-torneio-sheet-ico pend"><og-icon name="clock" [size]="19" /></span>
                <span>
                  <strong>Reabrir inscrições</strong>
                  <small>Volta a aceitar duplas até o prazo de inscrição.</small>
                </span>
              </button>
            }
            @if (t.status !== 'cancelado' && t.status !== 'concluido') {
              <div class="og-torneio-sheet-kicker">Zona de risco</div>
              <button type="button" class="og-torneio-sheet-item danger" (click)="askFromSheet('cancel')">
                <span class="og-torneio-sheet-ico"><og-icon name="close" [size]="19" /></span>
                <span>
                  <strong>Cancelar torneio</strong>
                  <small>Atletas são avisados e o torneio sai do catálogo</small>
                </span>
              </button>
            }
          </div>
        </div>
      }
    }

    @if (podiumOpen()) {
      @if (tournament(); as t) {
        <og-compartilhar-podio-dialog
          [tournament]="t"
          [categories]="t.categories"
          [initialCategoryId]="podiumCategoryId()"
          [matches]="matches()"
          (closed)="podiumOpen.set(false)"
        />
      }
    }

    @if (shareOpen()) {
      @if (tournament(); as t) {
        <og-compartilhar-torneio-dialog
          [tournament]="t"
          [bases]="shareBases"
          [place]="sharePlace()"
          [dateLabel]="shareDateLabel()"
          (closed)="shareOpen.set(false)"
        />
      }
    }
  `,
  styleUrl: './torneio-detalhe.component.scss',
})
export class TorneioDetalheComponent {
  private readonly injector = inject(Injector);
  readonly id = input<string>('');

  protected readonly loading = signal(true);
  protected readonly acting = signal(false);
  /** Qual ação de header está em andamento — o botão certo mostra spinner/rótulo. */
  protected readonly actingKind = signal<'close' | 'reopen' | 'cancel' | null>(null);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);

  /** Ação aguardando confirmação no diálogo; `null` = nenhum diálogo aberto. */
  protected readonly pending = signal<PendingAction | null>(null);
  /** Erro da ação — fica DENTRO do diálogo, com ele aberto, e não no banner da página. */
  protected readonly actionError = signal<string | null>(null);
  protected readonly tournament = signal<OrganizerTournament | null>(null);
  protected readonly inscriptions = signal<TournamentInscription[]>([]);
  /** Ids das categorias que já têm jogos gerados — controlam a oferta de "Gerar chave". */
  protected readonly categoriesWithMatches = signal<ReadonlySet<string>>(new Set<string>());
  /** Partidas do torneio — o pódio de cada categoria sai delas (`podiumOf`). */
  protected readonly matches = signal<readonly TournamentMatch[]>([]);
  /** Categorias com a Final decidida: só elas têm pódio pra compartilhar. */
  protected readonly categoriesWithPodium = computed<ReadonlySet<string>>(() => {
    const ms = this.matches();
    return new Set((this.tournament()?.categories ?? []).filter((c) => podiumOf(ms, c.id) != null).map((c) => c.id));
  });
  protected readonly podiumCount = computed(() => this.categoriesWithPodium().size);
  protected readonly podiumOpen = signal(false);
  /** Categoria que o diálogo abre; `null` = a primeira com pódio. */
  protected readonly podiumCategoryId = signal<string | null>(null);
  /** Capa falhou ao carregar — o banner some (a página funciona igual sem ele). */
  protected readonly coverFailed = signal(false);

  /** Resumo das avaliações dos atletas, ao vivo — `null` até a janela abrir. */
  protected readonly reviewSummary = signal<TournamentReviewSummary | null>(null);
  protected readonly reviewKpi = computed(() => reviewKpiLabel(this.reviewSummary()));

  /** Formulário de "Adicionar patrocinador" — upload só acontece ao confirmar (`submitSponsor`),
   *  não ao escolher o arquivo, pra cancelar não deixar logo órfão no Storage. */
  protected readonly addingSponsor = signal(false);
  protected readonly sponsorName = signal('');
  protected readonly sponsorLogoFile = signal<File | null>(null);
  protected readonly sponsorLogoPreview = signal<string | null>(null);
  protected readonly sponsorSaving = signal(false);
  protected readonly sponsorError = signal<string | null>(null);
  /** Patrocinador aguardando confirmação de remoção; `null` = diálogo fechado. */
  protected readonly sponsorPendingRemoval = signal<OrganizerTournamentSponsor | null>(null);
  protected readonly sponsorRemoving = signal(false);
  protected readonly sponsorRemoveError = signal<string | null>(null);

  protected readonly canSaveSponsor = computed(
    () => !this.sponsorSaving() && this.sponsorName().trim().length > 0 && this.sponsorLogoFile() != null,
  );
  protected readonly sponsors = computed(() => this.tournament()?.sponsors ?? []);

  /** Capa enviada, senão a arte do esporte; `null` = torneio sem hero. */
  protected readonly cover = computed(() => {
    const t = this.tournament();
    return t ? tournamentCoverOrDefault(t.coverUrl, t.sportId) : null;
  });
  protected readonly shareOpen = signal(false);

  /** Folha "Mais ações" do telefone — encerrar inscrições e cancelar, longe do Compartilhar. */
  protected readonly actionsOpen = signal(false);
  private readonly actionsTrigger = viewChild<ElementRef<HTMLButtonElement>>('actionsTrigger');
  private readonly sheetClose = viewChild<ElementRef<HTMLButtonElement>>('sheetClose');

  /** Mesma regra dos botões do cabeçalho: há o que encerrar/cancelar enquanto o torneio vive. */
  protected readonly hasSheetActions = computed(() => {
    const status = this.tournament()?.status;
    return status === 'inscricoes' || status === 'encerradas' || status === 'andamento';
  });

  protected readonly statusLabel = computed(() => {
    const t = this.tournament();
    return t ? STATUS_LABEL[t.status] : '';
  });

  protected readonly tools = computed<ToolLink[]>(() => {
    const pend = this.pendentesCount();
    return [
      { label: 'Inscrições', icon: 'users', path: 'inscricoes', badge: pend > 0 ? pend : null },
      ...(tournamentUsesUniform(this.tournament())
        ? [{ label: 'Uniformes', icon: 'shirt' as OgIconName, path: 'uniformes', badge: null }]
        : []),
      { label: 'Agendamento', icon: 'calendar', path: 'agendamento', badge: null },
      { label: 'Telão', icon: 'tv', path: 'telao', badge: null },
      { label: 'Transmissão', icon: 'broadcast', path: 'transmissao', badge: null },
      { label: 'Sorteio de brindes', icon: 'trophy', path: 'brindes', badge: null },
      { label: 'Comunicação', icon: 'mail', path: 'comunicacao', badge: null },
      { label: 'Equipe', icon: 'team', path: 'equipe', badge: null },
      { label: 'Avaliações', icon: 'star', path: 'avaliacoes', badge: null },
    ];
  });

  protected readonly shareBases = {
    siteBaseUrl: environment.publicSiteUrl,
    athleteBaseUrl: environment.athleteAppUrl,
  };

  /** Divulgar segue valendo com o torneio rolando (categoria não lotada ainda recebe inscrição);
   *  em concluído/cancelado o link só levaria o atleta a uma porta fechada. */
  protected readonly canShare = computed(() => {
    const status = this.tournament()?.status;
    return status === 'inscricoes' || status === 'encerradas' || status === 'andamento';
  });

  protected readonly sharePlace = computed(() => {
    const t = this.tournament();
    return t ? (t.location ?? t.city) : null;
  });

  protected readonly shareDateLabel = computed(() => {
    const t = this.tournament();
    return t?.startAt ? this.dateRangeLabel(t.startAt, t.endAt) : null;
  });

  protected readonly headerSubtitle = computed(() => {
    const t = this.tournament();
    if (!t) return '';
    const local = t.location ?? t.city ?? 'Local a definir';
    return `Torneio · ${local} · ${this.dateRangeLabel(t.startAt, t.endAt)} · ${STATUS_LABEL[t.status]}`;
  });

  /** Selo do banner: "Local · data", com o mesmo fallback do cabeçalho. */
  protected readonly heroPlaceDate = computed(() => {
    const place = this.sharePlace() ?? 'Local a definir';
    return `${place} · ${this.shareDateLabel() ?? 'data a definir'}`;
  });

  /** Lotação somada das categorias com limite; `null` quando nenhuma tem teto. */
  protected readonly fillPct = computed<number | null>(() => {
    const t = this.tournament();
    if (!t) return null;
    const limited = t.categories.filter((c) => c.maxTeams != null && c.maxTeams > 0);
    if (limited.length === 0) return null;
    const insc = this.inscriptions();
    let total = 0;
    let taken = 0;
    for (const c of limited) {
      const max = c.maxTeams ?? 0;
      total += max;
      taken += Math.min(max, insc.filter((i) => i.categoryId === c.id).length);
    }
    return Math.round((taken / total) * 100);
  });

  protected readonly inscritosCount = computed(() => this.inscriptions().length);
  protected readonly pendentesCount = computed(() => this.inscriptions().filter((i) => !i.paid).length);
  protected readonly categoriasCount = computed(() => this.tournament()?.categories.length ?? 0);

  protected readonly collected = computed(() => this.tournament()?.collected ?? EMPTY_TOURNAMENT_COLLECTED);

  protected money(cents: number): string {
    return formatCentsShort(cents);
  }

  /** Mesma regra do card na lista de eventos: recorte só quando os dois canais têm valor. O
   *  "a conferir" aparece mesmo sozinho — é uma pendência de ação, não um detalhe. */
  protected readonly collectedSplit = computed<string | null>(() => {
    const c = this.collected();
    const parts: string[] = [];
    if (c.viaAppCents > 0 && c.viaOrganizerCents > 0) {
      parts.push(`${formatCentsShort(c.viaAppCents)} app · ${formatCentsShort(c.viaOrganizerCents)} direto`);
    }
    if (c.toVerifyCents > 0) parts.push(`${formatCentsShort(c.toVerifyCents)} a conferir`);
    return parts.length > 0 ? parts.join(' · ') : null;
  });

  protected readonly categoriaRows = computed<CategoriaRow[]>(() => {
    const t = this.tournament();
    if (!t) return [];
    const insc = this.inscriptions();
    const withMatches = this.categoriesWithMatches();
    const withPodium = this.categoriesWithPodium();
    const countOf = (id: string) => insc.filter((i) => i.categoryId === id).length;
    return nestQualifyCategories(t.categories, t.qualifyLinks).map(({ category: c, qualify }) => {
      const rows = insc.filter((i) => i.categoryId === c.id);
      const pagas = rows.filter((r) => r.paid).length;
      const link = qualifyLinkOfMain(t, c.id);
      return {
        id: c.id,
        name: c.name,
        taken: rows.length,
        total: c.maxTeams,
        pagas,
        pend: rows.length - pagas,
        full: c.maxTeams != null && rows.length >= c.maxTeams,
        unit: participantUnit(c.teamSize, { plural: true }),
        hasMatches: withMatches.has(c.id),
        hasPodium: withPodium.has(c.id),
        qualify:
          qualify && link
            ? {
                id: qualify.id,
                name: qualify.name,
                taken: countOf(qualify.id),
                total: qualify.maxTeams,
                unit: participantUnit(qualify.teamSize, { plural: true }),
                spots: link.spots,
              }
            : null,
        gate: mainDrawGate(link, qualify?.bracketStatus ?? null),
      };
    });
  });

  protected readonly drawWaitingTitle = DRAW_WAITING_TITLE;

  constructor() {
    effect(() => {
      const tid = this.id();
      this.tournament.set(null);
      this.inscriptions.set([]);
      this.categoriesWithMatches.set(new Set<string>());
      this.matches.set([]);
      this.coverFailed.set(false);
      this.shareOpen.set(false);
      this.podiumOpen.set(false);
      this.actionsOpen.set(false);
      if (!tid) {
        this.loading.set(false);
        return;
      }
      this.loading.set(true);
      void this.load(tid);
    });

    effect((onCleanup) => {
      const tid = this.id();
      if (!tid) return;
      const stop = watchTournamentReviewSummary(
        tid,
        (s) => this.reviewSummary.set(s),
        () => this.reviewSummary.set(null),
      );
      onCleanup(() => {
        stop();
        this.reviewSummary.set(null);
      });
    });
  }

  private async load(tid: string): Promise<void> {
    try {
      const [tournament, inscriptions, matches] = await Promise.all([getTournament(tid), listInscriptions(tid), listMatches(tid)]);
      this.tournament.set(tournament);
      this.inscriptions.set(inscriptions);
      this.categoriesWithMatches.set(new Set(matches.map((m) => m.categoryId).filter((cid): cid is string => cid != null)));
      this.matches.set(matches);
    } finally {
      this.loading.set(false);
    }
  }

  protected openPodium(categoryId: string | null): void {
    this.podiumCategoryId.set(categoryId);
    this.podiumOpen.set(true);
  }

  protected ask(action: PendingAction): void {
    if (this.acting()) return;
    this.actionError.set(null);
    this.pending.set(action);
  }

  protected openActions(): void {
    this.actionsOpen.set(true);
    afterNextRender(() => this.sheetClose()?.nativeElement.focus(), { injector: this.injector });
  }

  protected closeActions(): void {
    if (!this.actionsOpen()) return;
    this.actionsOpen.set(false);
    afterNextRender(() => this.actionsTrigger()?.nativeElement.focus(), { injector: this.injector });
  }

  /** A folha fecha antes do diálogo de confirmação abrir — nunca dois modais empilhados. */
  protected askFromSheet(action: 'close' | 'reopen' | 'cancel'): void {
    this.actionsOpen.set(false);
    this.ask(action);
  }

  protected dismissPending(): void {
    if (this.acting()) return;
    this.pending.set(null);
    this.actionError.set(null);
  }

  protected confirmCopy(action: PendingAction): { title: string; message: string; confirmLabel: string } {
    return CONFIRM_COPY[action];
  }

  protected confirmPending(action: PendingAction): void {
    if (action === 'close') {
      void this.closeRegistrations();
      return;
    }
    if (action === 'reopen') {
      void this.reopenRegistrations();
      return;
    }
    void this.cancel(action === 'cancelPaid');
  }

  private async closeRegistrations(): Promise<void> {
    const t = this.tournament();
    if (!t || this.acting()) return;
    this.acting.set(true);
    this.actingKind.set('close');
    this.feedback.set(null);
    try {
      await closeTournamentRegistrations(t.id);
      this.pending.set(null);
      this.feedback.set({ ok: true, message: 'Inscrições encerradas.' });
      await this.load(t.id);
    } catch (e) {
      this.actionError.set((e as Error).message || 'Falha ao encerrar inscrições.');
    } finally {
      this.acting.set(false);
      this.actingKind.set(null);
    }
  }

  private async reopenRegistrations(): Promise<void> {
    const t = this.tournament();
    if (!t || this.acting()) return;
    this.acting.set(true);
    this.actingKind.set('reopen');
    this.feedback.set(null);
    try {
      await reopenTournamentRegistrations(t.id);
      this.pending.set(null);
      this.feedback.set({ ok: true, message: 'Inscrições reabertas.' });
      await this.load(t.id);
    } catch (e) {
      this.actionError.set((e as Error).message || 'Falha ao reabrir inscrições.');
    } finally {
      this.acting.set(false);
      this.actingKind.set(null);
    }
  }

  /** `force` = segunda passada, depois que o servidor recusou por haver inscrições pagas. */
  private async cancel(force: boolean): Promise<void> {
    const t = this.tournament();
    if (!t || this.acting()) return;
    this.acting.set(true);
    this.actingKind.set('cancel');
    this.feedback.set(null);
    try {
      await cancelTournament(t.id, force ? { force: true } : undefined);
      this.pending.set(null);
      this.feedback.set({ ok: true, message: 'Torneio cancelado.' });
      await this.load(t.id);
    } catch (e) {
      const err = e as { message?: string; details?: { reason?: string } };
      // Espelha o app: com inscrições pagas o servidor pede confirmação extra (force). Em vez do
      // segundo confirm() nativo que abria em cima do primeiro, o próprio diálogo troca de
      // mensagem — o organizador continua no mesmo lugar, lendo por que subiu a aposta.
      if (!force && isPaidRegistrationsRejection(err)) {
        this.pending.set('cancelPaid');
      } else {
        this.actionError.set(err.message || 'Falha ao cancelar.');
      }
    } finally {
      this.acting.set(false);
      this.actingKind.set(null);
    }
  }

  protected pct(c: CategoriaRow): number {
    if (!c.total) return 0;
    return Math.round((c.taken / c.total) * 100);
  }

  protected dateRangeLabel(start: Date | null, end: Date | null): string {
    if (!start) return 'data a definir';
    if (!end || end.getTime() === start.getTime()) return SHORT_DATE.format(start);
    return `${SHORT_DATE.format(start)} – ${SHORT_DATE.format(end)}`;
  }

  protected startAddSponsor(): void {
    this.sponsorName.set('');
    this.sponsorLogoFile.set(null);
    this.sponsorLogoPreview.set(null);
    this.sponsorError.set(null);
    this.addingSponsor.set(true);
  }

  protected cancelAddSponsor(): void {
    if (this.sponsorSaving()) return;
    this.addingSponsor.set(false);
  }

  protected onSponsorNameInput(event: Event): void {
    this.sponsorName.set((event.target as HTMLInputElement).value);
  }

  protected onSponsorLogoPicked(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = '';
    if (!file) return;
    const invalid = validateSponsorLogoFile(file);
    if (invalid) {
      this.sponsorError.set(invalid);
      return;
    }
    this.sponsorError.set(null);
    this.sponsorLogoFile.set(file);
    this.sponsorLogoPreview.set(URL.createObjectURL(file));
  }

  protected async submitSponsor(): Promise<void> {
    const t = this.tournament();
    const file = this.sponsorLogoFile();
    const name = this.sponsorName().trim();
    if (!t || !file || !name || this.sponsorSaving()) return;
    this.sponsorSaving.set(true);
    this.sponsorError.set(null);
    try {
      const sponsor = await addTournamentSponsor(t.id, name, file);
      this.tournament.update((cur) => (cur ? { ...cur, sponsors: [...cur.sponsors, sponsor] } : cur));
      this.addingSponsor.set(false);
    } catch (e) {
      this.sponsorError.set((e as Error).message || 'Falha ao adicionar patrocinador.');
    } finally {
      this.sponsorSaving.set(false);
    }
  }

  protected askRemoveSponsor(sponsor: OrganizerTournamentSponsor): void {
    if (this.sponsorRemoving()) return;
    this.sponsorRemoveError.set(null);
    this.sponsorPendingRemoval.set(sponsor);
  }

  protected async confirmRemoveSponsor(sponsor: OrganizerTournamentSponsor): Promise<void> {
    const t = this.tournament();
    if (!t) return;
    this.sponsorRemoving.set(true);
    this.sponsorRemoveError.set(null);
    try {
      await removeTournamentSponsor(t.id, sponsor.id);
      this.tournament.update((cur) => (cur ? { ...cur, sponsors: cur.sponsors.filter((s) => s.id !== sponsor.id) } : cur));
      this.sponsorPendingRemoval.set(null);
    } catch (e) {
      this.sponsorRemoveError.set((e as Error).message || 'Falha ao remover patrocinador.');
    } finally {
      this.sponsorRemoving.set(false);
    }
  }
}
