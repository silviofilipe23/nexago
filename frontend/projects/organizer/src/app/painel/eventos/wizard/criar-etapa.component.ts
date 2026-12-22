import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../../auth/auth.service';
import {
  type LeagueStageDraft,
  type PublishedLeagueForStageAdd,
  emptyStageDraft,
  getPublishedLeagueForStageAdd,
  saveLeagueStage,
} from '../../data/league-create.model';
import { listMyLeagues } from '../../data/leagues-repository';
import type { League } from '@nexago/leagues';
import { OgCardComponent } from '../../ui/card.component';
import { OgFormFieldComponent } from '../../ui/form-field.component';
import { OgIconComponent } from '../../ui/icon.component';
import { OgReviewRowComponent } from '../../ui/review-row.component';
import { OgStepperStaticComponent } from '../../ui/stepper-static.component';
import { OgToggleRowComponent } from '../../ui/toggle-row.component';
import { BrLocationsService } from '@nexago/br-locations';
import { PanelContextService } from '../../shell/panel-context.service';
import { OgWizardShellComponent } from '../../ui/wizard-shell.component';
import { OgLigaResumoComponent } from './liga-resumo.component';
import { existingGrandFinalStage, grandFinalToggleDesc, stageStatusSummary } from './liga-resumo';

type Step = 1 | 2 | 3;

const TITLES = ['', 'Liga e local', 'Inscrições', 'Publicar a etapa'];
/** Rótulos curtos do stepper — mesma ordem dos passos, sem o índice 0 de `TITLES`. */
const STEP_LABELS = ['Liga e local', 'Inscrições', 'Publicar'];
const SUBTITLES = [
  '',
  'Escolha o circuito e onde a etapa acontece — categorias, formato e ranking vêm da liga.',
  'Janela de inscrição e quadras desta etapa.',
  'Confira — preço, formato e ranking seguem a liga.',
];

function dateToInput(d: Date | null): string {
  if (!d) return '';
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function inputToDate(v: string): Date | null {
  if (!v) return null;
  const [y, m, d] = v.split('-').map(Number);
  if (!y || !m || !d) return null;
  return new Date(y, m - 1, d);
}

export function datetimeToInput(d: Date | null): string {
  if (!d) return '';
  return `${dateToInput(d)}T${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

export function inputToDatetime(v: string): Date | null {
  if (!v) return null;
  const date = new Date(v);
  return Number.isNaN(date.getTime()) ? null : date;
}

/** Wizard REAL de nova etapa — espelha `league_stage_create` (Flutter)/`saveStage`: escolhe
 *  uma liga PUBLICADA do organizador, define local/datas/inscrições, e publica o torneio da
 *  etapa (batch: torneio + merge no `stages[]` da liga, herdando categorias/preço/ranking). */
@Component({
  selector: 'og-criar-etapa',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    OgWizardShellComponent,
    OgCardComponent,
    OgFormFieldComponent,
    OgStepperStaticComponent,
    OgToggleRowComponent,
    OgReviewRowComponent,
    OgIconComponent,
    OgLigaResumoComponent,
  ],
  template: `
    @if (publishedTournamentId(); as pubId) {
      <div class="og-wizard-done" style="background:radial-gradient(60% 50% at 50% 30%, rgba(43,209,126,0.14) 0%, transparent 65%)">
        <div class="og-wizard-done-badge" style="background:var(--nx-win);box-shadow:0 0 0 1px rgba(43,209,126,0.4),0 16px 48px rgba(43,209,126,0.30)">
          <og-icon name="check" [size]="44" style="color:#0a0a0a" />
        </div>
        <div>
          <div class="og-wizard-done-kicker" style="color:var(--nx-win)">Etapa no ar</div>
          <h1>Etapa publicada!</h1>
          <p>O torneio da etapa já está aberto pra inscrições, herdando as categorias da liga.</p>
        </div>
        <div class="og-wizard-done-actions">
          <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', pubId]">Ver página da etapa</a>
          @if (selectedLeagueId(); as ligaId) {
            <a class="og-ghost-btn" [routerLink]="['/painel/ligas', ligaId, 'etapas']">Etapas da liga</a>
          } @else {
            <a class="og-ghost-btn" routerLink="/painel/eventos">Meus eventos</a>
          }
        </div>
      </div>
    } @else {
      <og-wizard-shell
        flow="Nova etapa"
        [steps]="stepLabels"
        [step]="step()"
        [unlockedUpTo]="maxStepReached()"
        [title]="titles[step()]!"
        [subtitle]="subtitles[step()]!"
        [ctaLabel]="step() === 3 ? 'Publicar etapa' : 'Continuar'"
        [ctaDisabled]="saving()"
        [ctaBusy]="saving()"
        ctaBusyLabel="Publicando…"
        busyTitle="Publicando etapa…"
        busyDescription="Criando a etapa e vinculando ao circuito."
        [showDraft]="false"
        (cta)="onCta()"
        (back)="onBack()"
        (stepSelected)="goToStep($event)"
      >
        @if (feedback(); as fb) {
          <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
        }

        <div class="og-step-split">
          <div class="og-step-split-main">
            @switch (step()) {
              @case (1) {
                <og-card kicker="Circuito" title="Qual liga recebe a etapa?" icon="flag">
                  @if (loadingLeagues()) {
                    <p class="og-liga-note">Carregando ligas…</p>
                  } @else if (leagues().length === 0) {
                    <p class="og-liga-note">Nenhuma liga publicada — crie um circuito primeiro.</p>
                  } @else {
                    <div class="og-step-stack">
                      <og-form-field label="Liga" forId="og-new-stage-league">
                        <select id="og-new-stage-league" class="og-select-el" (change)="onLeague($event)">
                          <option value="" disabled [selected]="!selectedLeagueId()">Escolha a liga…</option>
                          @for (l of leagues(); track l.id) {
                            <option [value]="l.id" [selected]="l.id === selectedLeagueId()">{{ l.name }}</option>
                          }
                        </select>
                      </og-form-field>
                      @if (leagueError(); as msg) {
                        <p class="og-etapa-error">{{ msg }}</p>
                      }
                      @if (league(); as lg) {
                        <p class="og-liga-note">Etapa {{ stage().order }} · categorias herdadas: {{ lg.categoriesRaw.length }}</p>
                      }
                    </div>
                  }
                </og-card>
                <og-card title="Etapa" icon="calendar">
                  <div class="og-step-stack">
                    <div class="og-field-grid">
                      <og-form-field label="Nome da etapa (vazio = 'Liga · Etapa N')" forId="og-new-stage-name">
                        <input id="og-new-stage-name" class="og-input-el" [value]="stage().name" (input)="patchStage({ name: $any($event.target).value })" placeholder="Ex.: Etapa 1 — Goiânia" />
                      </og-form-field>
                      <og-form-field label="Arena / local" forId="og-new-stage-arena">
                        <input id="og-new-stage-arena" class="og-input-el" [value]="stage().locationName" (input)="patchStage({ locationName: $any($event.target).value })" placeholder="Ex.: Arena ErreJota" />
                      </og-form-field>
                    </div>
                    <div class="og-field-grid">
                      <og-form-field label="UF da etapa (vazio = UF da liga)" forId="og-new-stage-uf">
                        <select id="og-new-stage-uf" class="og-select-el" (change)="onStageStateChange($any($event.target).value)">
                          <option value="">— usa UF da liga —</option>
                          @for (s of brLocations.states; track s.sigla) {
                            <option [value]="s.sigla" [selected]="s.sigla === stage().state">{{ s.name }} ({{ s.sigla }})</option>
                          }
                        </select>
                      </og-form-field>
                      <og-form-field label="Cidade (vazio = cidade da liga)" forId="og-new-stage-city">
                        <select id="og-new-stage-city" class="og-select-el" [disabled]="!stageEffectiveState()" (change)="patchStage({ city: $any($event.target).value })">
                          <option value="">{{ !stageEffectiveState() ? 'Defina a UF da liga primeiro' : '— usa cidade da liga —' }}</option>
                          @for (c of citiesForStageState(); track c) {
                            <option [value]="c" [selected]="c === stage().city">{{ c }}</option>
                          }
                        </select>
                      </og-form-field>
                    </div>
                    <div class="og-field-grid">
                      <og-form-field label="Início" forId="og-new-stage-start">
                        <input id="og-new-stage-start" class="og-input-el og-input-mono" type="date" [value]="dateVal(stage().startAt)" (input)="patchStage({ startAt: toDateVal($any($event.target).value) })" />
                      </og-form-field>
                      <og-form-field label="Fim" forId="og-new-stage-end">
                        <input id="og-new-stage-end" class="og-input-el og-input-mono" type="date" [value]="dateVal(stage().endAt)" (input)="patchStage({ endAt: toDateVal($any($event.target).value) })" />
                      </og-form-field>
                    </div>
                    <div class="og-step-toggles">
                      <og-toggle-row
                        title="É a Grande Final"
                        [desc]="grandFinalDesc()"
                        [on]="stage().isGrandFinal"
                        [disabled]="existingGrandFinal() !== null"
                        (toggled)="patchStage({ isGrandFinal: $event })"
                      />
                    </div>
                    <p class="og-liga-note">Local e data de início são obrigatórios: a etapa nasce como torneio publicado, aberto às inscrições, com as categorias da liga.</p>
                  </div>
                </og-card>
              }
              @case (2) {
                <og-card kicker="Período" title="Janela de inscrição (opcional)" icon="clock">
                  <div class="og-field-grid">
                    <og-form-field label="Abrem em" forId="og-new-stage-reg-open">
                      <input id="og-new-stage-reg-open" class="og-input-el og-input-mono" type="datetime-local" [value]="datetimeVal(registrationOpensAt())" (input)="registrationOpensAt.set(toDatetimeVal($any($event.target).value))" />
                    </og-form-field>
                    <og-form-field label="Fecham em" forId="og-new-stage-reg-close">
                      <input id="og-new-stage-reg-close" class="og-input-el og-input-mono" type="datetime-local" [value]="datetimeVal(registrationClosesAt())" (input)="registrationClosesAt.set(toDatetimeVal($any($event.target).value))" />
                    </og-form-field>
                  </div>
                </og-card>
                <og-card kicker="Estrutura" title="Quadras" icon="court">
                  <div class="og-field-grid og-etapa-courts">
                    <og-stepper-static class="og-liga-compact-stepper" label="Quadras disponíveis" [value]="'' + courtsCount()" suffix="quadras" (bump)="bumpCourts($event)" />
                    <p class="og-liga-note">Usado para distribuir os horários das partidas da etapa.</p>
                  </div>
                </og-card>
              }
              @case (3) {
                <og-card [title]="stageName()" icon="calendar">
                  <og-review-row label="Liga" [value]="league()?.leagueName ?? '—'" />
                  <og-review-row label="Local" [value]="reviewLocal()" />
                  <og-review-row label="Datas" [value]="reviewDates()" />
                  <og-review-row label="Tipo" [value]="stage().isGrandFinal ? 'Grande Final' : 'Etapa classificatória'" />
                  <og-review-row label="Categorias" [value]="(league()?.categoriesRaw?.length ?? 0) + ' herdadas da liga'" />
                  <og-review-row label="Quadras" [value]="courtsCount() + ' quadras'" />
                </og-card>
              }
            }
          </div>
          <aside class="og-step-split-aside" aria-label="Status da etapa">
            <og-liga-resumo
              kicker="Status da etapa"
              [summary]="stageStatus()"
              [ctaLabel]="asideCtaLabel()"
              [ctaIcon]="step() === 3 ? 'check' : null"
              [ctaDisabled]="saving()"
              (cta)="onCta()"
            />
          </aside>
        </div>
      </og-wizard-shell>
    }
  `,
  styles: `
    .og-etapa-error {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-live);
      margin: 0;
    }
    /* Quadras: stepper compacto à esquerda, explicação à direita. */
    .og-etapa-courts {
      align-items: end;
    }
    .og-etapa-courts .og-liga-note {
      margin-bottom: 4px;
    }
  `,
})
export class CriarEtapaComponent {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly ctx = inject(PanelContextService);
  protected readonly brLocations = inject(BrLocationsService);

  protected readonly titles = TITLES;
  protected readonly subtitles = SUBTITLES;
  protected readonly stepLabels = STEP_LABELS;

  protected readonly step = signal<Step>(1);
  /** Passo mais avançado já alcançado (1-based) — limita o clique direto no stepper. */
  protected readonly maxStepReached = signal(1);
  protected readonly saving = signal(false);
  protected readonly loadingLeagues = signal(true);
  protected readonly leagues = signal<League[]>([]);
  protected readonly selectedLeagueId = signal<string | null>(null);
  protected readonly league = signal<PublishedLeagueForStageAdd | null>(null);
  protected readonly leagueError = signal<string | null>(null);
  protected readonly stage = signal<LeagueStageDraft>(emptyStageDraft(1));
  protected readonly registrationOpensAt = signal<Date | null>(null);
  protected readonly registrationClosesAt = signal<Date | null>(null);
  protected readonly courtsCount = signal(4);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  protected readonly publishedTournamentId = signal<string | null>(null);

  protected readonly stageName = computed(() => {
    const s = this.stage();
    const lg = this.league();
    return s.name.trim() || (lg ? `${lg.leagueName} · Etapa ${s.order}` : `Etapa ${s.order}`);
  });

  /** Coluna fixa, igual à do "Editar etapa" da liga. Aqui a etapa sem local/data não publica
   *  (o Continuar barra), então o rótulo diz o que falta em vez de "planejada". O título segue
   *  o `stageName` da revisão; o tipo acompanha o switch "É a Grande Final". */
  protected readonly stageStatus = computed(() => ({
    ...stageStatusSummary(this.stage(), this.league()?.leagueName ?? '', 'Falta local e data'),
    title: this.stageName(),
  }));

  /** Grande Final que a liga escolhida já tem; com ela, a nova etapa não pode ser outra. */
  protected readonly existingGrandFinal = computed(() => existingGrandFinalStage(this.league()?.existingStages ?? []));
  protected readonly grandFinalDesc = computed(() => grandFinalToggleDesc(this.existingGrandFinal()));

  /** CTA da coluna fixa: nomeia o passo seguinte; no último, publica. */
  protected readonly asideCtaLabel = computed(() => {
    const next = STEP_LABELS[this.step()];
    return next ? `Continuar para ${next}` : 'Publicar etapa';
  });

  constructor() {
    const uid = this.auth.user()?.uid;
    if (!uid) {
      this.loadingLeagues.set(false);
      return;
    }
    void listMyLeagues(uid)
      .then((leagues) => {
        // Só liga publicada recebe etapa (`saveStage` e as rules exigem `listingStatus == 'open'`).
        // Liga em escada fica de fora: as etapas dela são as rodadas, publicadas pelo servidor.
        this.leagues.set(leagues.filter((l) => l.listingStatus === 'open' && !l.ladderId));
        // Entrando por `/painel/ligas/:leagueId/nova-etapa`, o circuito já vem escolhido.
        const fromRoute = this.ctx.leagueId();
        if (fromRoute && this.leagues().some((l) => l.id === fromRoute)) this.selectLeague(fromRoute, uid);
      })
      .finally(() => this.loadingLeagues.set(false));
  }

  protected patchStage(partial: Partial<LeagueStageDraft>): void {
    this.stage.update((s) => ({ ...s, ...partial }));
  }

  protected readonly stageEffectiveState = computed(() => this.stage().state || this.league()?.state || '');
  protected readonly citiesForStageState = computed(() => this.brLocations.citiesFor(this.stageEffectiveState()));

  protected onStageStateChange(uf: string): void {
    this.patchStage({ state: uf, city: '' });
  }

  protected dateVal = dateToInput;
  protected toDateVal = inputToDate;
  protected datetimeVal = datetimeToInput;
  protected toDatetimeVal = inputToDatetime;

  protected onLeague(event: Event): void {
    const id = (event.target as HTMLSelectElement).value;
    const uid = this.auth.user()?.uid;
    if (!id || !uid) return;
    this.selectLeague(id, uid);
  }

  private selectLeague(id: string, uid: string): void {
    this.selectedLeagueId.set(id);
    this.leagueError.set(null);
    void getPublishedLeagueForStageAdd(id, uid)
      .then((league) => {
        this.league.set(league);
        const nextOrder = league.existingStages.length + 1;
        // Marcada como final antes de escolher (ou trocar) a liga: desmarca se a liga já tem uma.
        const finalTaken = existingGrandFinalStage(league.existingStages) !== null;
        this.stage.update((s) => ({
          ...s,
          order: nextOrder,
          id: `stage-${nextOrder}-${Date.now()}`,
          isGrandFinal: s.isGrandFinal && !finalTaken,
        }));
      })
      .catch((e) => {
        this.league.set(null);
        this.leagueError.set((e as Error).message);
      });
  }

  protected bumpCourts(delta: number): void {
    this.courtsCount.update((v) => Math.min(Math.max(v + delta, 1), 20));
  }

  protected onCta(): void {
    this.feedback.set(null);
    const s = this.step();
    if (s === 1) {
      if (!this.league()) {
        this.feedback.set({ ok: false, message: 'Escolha uma liga publicada.' });
        return;
      }
      if (!this.stage().locationName.trim() || !this.stage().startAt) {
        this.feedback.set({ ok: false, message: 'Preencha local e data de início da etapa.' });
        return;
      }
      this.goTo(2);
      return;
    }
    if (s === 2) {
      this.goTo(3);
      return;
    }
    void this.publish();
  }

  private goTo(s: Step): void {
    this.step.set(s);
    this.maxStepReached.update((m) => Math.max(m, s));
  }

  /** Pulo direto pelo stepper — só chega aqui pra passo já alcançado, que já passou pela validação. */
  protected goToStep(n: number): void {
    if (n === this.step()) return;
    this.feedback.set(null);
    this.step.set(n as Step);
  }

  protected onBack(): void {
    this.feedback.set(null);
    if (this.step() > 1) this.step.set((this.step() - 1) as Step);
  }

  private async publish(): Promise<void> {
    const uid = this.auth.user()?.uid;
    const league = this.league();
    if (!uid || !league || this.saving()) return;
    if (this.stage().isGrandFinal && this.existingGrandFinal()) {
      this.feedback.set({ ok: false, message: 'Esta liga já tem uma Grande Final. Desmarque a opção na etapa.' });
      return;
    }
    this.saving.set(true);
    try {
      const tournamentId = await saveLeagueStage({
        league,
        stage: this.stage(),
        managerId: uid,
        registrationOpensAt: this.registrationOpensAt(),
        registrationClosesAt: this.registrationClosesAt(),
        courtsCount: this.courtsCount(),
      });
      this.publishedTournamentId.set(tournamentId);
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao publicar a etapa.' });
    } finally {
      this.saving.set(false);
    }
  }

  protected reviewLocal(): string {
    const s = this.stage();
    const lg = this.league();
    return `${s.locationName.trim()} · ${s.city.trim() || lg?.city || ''}`;
  }

  protected reviewDates(): string {
    const s = this.stage();
    if (!s.startAt) return 'Data a definir';
    return `${dateToInput(s.startAt)}${s.endAt ? ` a ${dateToInput(s.endAt)}` : ''}`;
  }
}
