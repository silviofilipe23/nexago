import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../../auth/auth.service';
import { fetchOrganizerSettings } from '../../data/organizer-settings-repository';
import {
  DEFAULT_ORGANIZER_EVENT_DEFAULTS,
  applyOrganizerCategoryDefaults,
  type OrganizerEventDefaults,
} from '../../data/organizer-settings.model';
import {
  COUNTING_MODE_LABEL,
  LEAGUE_RANKING_POINT_KEYS,
  LEAGUE_RANKING_POINT_LABEL,
  type LeagueCountingStagesMode,
  type LeagueCreateDraft,
  type LeagueStageDraft,
  effectiveRankingPoints,
  emptyLeagueDraft,
  emptyStageDraft,
  isCustomRankingTable,
  isValidLeagueForPublish,
  leagueBracketError,
  publishLeague,
  reviewRankingSummary,
  withRankingPoint,
} from '../../data/league-create.model';
import {
  AGE_BAND_LABEL,
  BRACKET_SYSTEM_SHORT_LABEL,
  CATEGORY_LEVEL_PRESETS,
  DISPUTE_LABEL,
  disputeOptionsForSport,
  disputeSpotsStep,
  withSportDisputes,
  GENDER_LABEL,
  SKILL_LEVEL_LABEL,
  SPORT_LABEL,
  type AgeBand,
  type CategoryDispute,
  type CategoryGender,
  type TournamentCategoryDraft,
  type TournamentSport,
  categoryTags,
  categoryTeamSize,
  categoryUnitLabel,
  emptyCategoryDraft,
  isTeamDispute,
  normalizeCategoryComposition,
  suggestCategoryName,
  withSportScoring,
} from '../../data/tournament-create.model';
import { OgAddTileComponent } from '../../ui/add-tile.component';
import { OgCardComponent } from '../../ui/card.component';
import { OgCategoryCardComponent } from '../../ui/category-card.component';
import { OgFormFieldComponent } from '../../ui/form-field.component';
import { OgConfirmDialogComponent } from '../../ui/confirm-dialog.component';
import { OgIconComponent } from '../../ui/icon.component';
import { OgReviewRowComponent } from '../../ui/review-row.component';
import { OgSelectChipsComponent } from '../../ui/select-chips.component';
import { OgStepperStaticComponent } from '../../ui/stepper-static.component';
import { OgToggleRowComponent } from '../../ui/toggle-row.component';
import { BrLocationsService } from '@nexago/br-locations';
import { OgWizardShellComponent } from '../../ui/wizard-shell.component';
import { OgLigaResumoComponent } from './liga-resumo.component';
import {
  type LeagueAsideSummary,
  calendarSummary,
  isStageDefined,
  leaguePreview,
  rankingSummary,
  seasonSummary,
  stageDisplayName,
  stageMetaLabel,
  stageStatusSummary,
  existingGrandFinalStage,
  grandFinalStagesCount,
  grandFinalToggleDesc,
} from './liga-resumo';

type Step = 1 | 2 | 3 | 4 | 5 | 6;
type SubView = 'categoria' | 'etapa' | null;

const TITLES = ['', 'Identidade da liga', 'Temporada', 'Categorias da liga', 'Ranking & Grande Final', 'Etapas da temporada', 'Revisar a liga'];
/** Rótulos curtos do stepper — mesma ordem dos passos, sem o índice 0 de `TITLES`. */
const STEP_LABELS = ['Identidade', 'Temporada', 'Categorias', 'Ranking', 'Etapas', 'Revisão'];
const SUBTITLES = [
  '',
  'O circuito completo — as etapas você adiciona depois.',
  'O intervalo do circuito e quantas etapas você planeja.',
  'Valem para todas as etapas. Cada etapa pode abrir ou fechar uma delas.',
  'Como os pontos somam e quem chega à decisão.',
  'Adicione as etapas agora ou ao longo do ano.',
  'Publique para abrir o circuito. Etapas podem ser adicionadas depois.',
];

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });

/** Cabeçalho da prévia do passo "Identidade" — o card do circuito entra projetado. */
const PREVIEW_HEAD: LeagueAsideSummary = { title: 'Como aparece no app', rows: [] };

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

/** Wizard REAL de criação de liga — espelha os 6 passos do app (`league_create_draft.dart`)
 *  e publica igual ao `publishLeague` do Flutter: doc `leagues/{id}` + um torneio por etapa
 *  DEFINIDA (com local + data), tudo num batch (ver `league-create.model.ts`). Etapas só
 *  planejadas (sem local/data) ficam `pending` e viram torneio depois em "Nova etapa". */
/** Alvo do diálogo de remoção do wizard — categoria ou etapa do rascunho da liga. */
interface RemoveTarget {
  kind: 'categoria' | 'etapa';
  id: string;
  label: string;
}

@Component({
  selector: 'og-criar-liga',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    OgWizardShellComponent,
    OgCardComponent,
    OgFormFieldComponent,
    OgSelectChipsComponent,
    OgStepperStaticComponent,
    OgToggleRowComponent,
    OgCategoryCardComponent,
    OgAddTileComponent,
    OgReviewRowComponent,
    OgIconComponent,
    OgConfirmDialogComponent,
    OgLigaResumoComponent,
  ],
  template: `
    @if (publishedId(); as pubId) {
      <div class="og-wizard-done" style="background:radial-gradient(60% 50% at 50% 30%, rgba(255,106,26,0.18) 0%, transparent 65%)">
        <div class="og-wizard-done-badge" style="background:var(--nx-orange-500);box-shadow:0 0 0 1px rgba(255,106,26,0.4),0 16px 48px rgba(255,106,26,0.30)">
          <og-icon name="flag" [size]="40" style="color:#0a0a0a" />
        </div>
        <div>
          <div class="og-wizard-done-kicker" style="color:var(--nx-orange-500)">Circuito no ar</div>
          <h1>{{ draft().name }} começou!</h1>
          <p>A liga está visível no Competir. As etapas definidas já nasceram como torneios abertos.</p>
        </div>
        <div class="og-wizard-done-actions">
          <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/ligas', pubId]">Gerenciar o circuito</a>
          <a class="og-ghost-btn" routerLink="/painel/eventos">Meus eventos</a>
        </div>
      </div>
    } @else {
      <og-wizard-shell
        [flow]="flow()"
        [steps]="stepLabels"
        [step]="step()"
        [unlockedUpTo]="unlockedUpTo()"
        [title]="title()"
        [subtitle]="subtitle()"
        [ctaLabel]="ctaLabel()"
        [ctaDisabled]="saving()"
        [ctaBusy]="saving()"
        busyTitle="Salvando circuito…"
        busyDescription="Enviando os dados da liga."
        [showDraft]="false"
        (cta)="onCta()"
        (back)="onBack()"
        (stepSelected)="goToStep($event)"
      >
        @if (feedback(); as fb) {
          <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
        }

        @switch (subView()) {
          @case ('categoria') {
            <og-card title="Identidade">
              <og-form-field label="Nome da categoria (vazio = sugere pelo gênero/faixa/nível)">
                <input class="og-input-el" [value]="cat().name" (input)="patchCat({ name: $any($event.target).value })" [placeholder]="suggestCategoryName(cat())" />
              </og-form-field>
              <div class="og-field-grid" style="margin-top:16px">
                <og-form-field label="Disputa">
                  <og-select-chips [options]="disputeOptions()" [active]="disputeLabel[cat().dispute]" (changed)="setCatDispute($event)" />
                </og-form-field>
                <og-form-field label="Gênero">
                  <og-select-chips [options]="catGenderOptions()" [active]="catGenderActive()" (changed)="setCatGender($event)" />
                </og-form-field>
              </div>
              @if (catIsTeam() && cat().gender === 'mixed' && !cat().genderFree) {
                <div class="og-field-grid" style="margin-top:16px">
                  <og-stepper-static label="Homens por equipe" [value]="'' + cat().menCount" (bump)="bumpCatMen($event)" />
                  <og-stepper-static label="Mulheres por equipe" [value]="'' + cat().womenCount" (bump)="bumpCatMen(-$event)" />
                </div>
                <p class="og-wizard-hint">Cada equipe terá exatamente {{ cat().menCount }} homem{{ cat().menCount > 1 ? 's' : '' }} e {{ cat().womenCount }} mulher{{ cat().womenCount > 1 ? 'es' : '' }}.</p>
              } @else if (catIsTeam() && cat().genderFree) {
                <p class="og-wizard-hint">Sem restrição de gênero — qualquer composição de {{ catTeamSize() }} atletas.</p>
              }
              <div class="og-field-grid" style="margin-top:16px">
                <og-form-field label="Faixa etária">
                  <og-select-chips [options]="ageBandOptions" [active]="ageBandLabel[cat().ageBand]" (changed)="setCatAgeBand($event)" />
                </og-form-field>
              </div>
              <div style="margin-top:16px">
                <og-form-field label="Faixa de nível">
                  <og-select-chips [options]="levelPresetOptions" [active]="activeLevelPreset() ?? ''" (changed)="setCatLevelPreset($event)" />
                </og-form-field>
                @if (cat().minSkillLevel != null && cat().minSkillLevel !== 'iniciante1') {
                  <p class="og-wizard-hint">Piso de nível: atletas sem nível declarado não conseguem se inscrever nesta categoria.</p>
                }
                @if (activeLevelPreset() === null) {
                  <p class="og-wizard-hint">Faixa personalizada (legado): {{ levelRangeLabel() }} — escolha um preset para alterar.</p>
                }
              </div>
              <div class="og-field-grid" style="margin-top:16px">
                <og-stepper-static label="Vagas por etapa" [value]="'' + cat().spots" [suffix]="catUnit()" (bump)="bumpCatSpots($event)" />
                <og-form-field label="Preço por etapa (R$)">
                  <input class="og-input-el" type="number" min="0" step="10" [value]="cat().priceCents / 100" (input)="patchCat({ priceCents: toCents($any($event.target).value) })" />
                </og-form-field>
              </div>
            </og-card>
          }
          @case ('etapa') {
            <div class="og-step-split">
              <div class="og-step-split-main">
                <og-card title="Etapa" icon="calendar">
                  <div class="og-step-stack">
                    <div class="og-field-grid">
                      <og-form-field label="Nome (vazio = 'Liga · Etapa N')" forId="og-stage-name">
                        <input id="og-stage-name" class="og-input-el" [value]="stage().name" (input)="patchStage({ name: $any($event.target).value })" placeholder="Ex.: Etapa 1 — Goiânia" />
                      </og-form-field>
                      <og-form-field label="Local / arena" forId="og-stage-arena">
                        <input id="og-stage-arena" class="og-input-el" [value]="stage().locationName" (input)="patchStage({ locationName: $any($event.target).value })" placeholder="Ex.: Arena ErreJota" />
                      </og-form-field>
                    </div>
                    <div class="og-field-grid">
                      <og-form-field label="UF da etapa (vazio = UF da liga)" forId="og-stage-uf">
                        <select id="og-stage-uf" class="og-select-el" (change)="onStageStateChange($any($event.target).value)">
                          <option value="">— usa UF da liga —</option>
                          @for (s of brLocations.states; track s.sigla) {
                            <option [value]="s.sigla" [selected]="s.sigla === stage().state">{{ s.name }} ({{ s.sigla }})</option>
                          }
                        </select>
                      </og-form-field>
                      <og-form-field label="Cidade (vazio = cidade da liga)" forId="og-stage-city">
                        <select id="og-stage-city" class="og-select-el" [disabled]="!stageEffectiveState()" (change)="patchStage({ city: $any($event.target).value })">
                          <option value="">{{ !stageEffectiveState() ? 'Defina a UF da liga primeiro' : '— usa cidade da liga —' }}</option>
                          @for (c of citiesForStageState(); track c) {
                            <option [value]="c" [selected]="c === stage().city">{{ c }}</option>
                          }
                        </select>
                      </og-form-field>
                    </div>
                    <div class="og-field-grid">
                      <og-form-field label="Início" forId="og-stage-start">
                        <input id="og-stage-start" class="og-input-el og-input-mono" type="date" [value]="dateVal(stage().startAt)" (input)="patchStage({ startAt: toDateVal($any($event.target).value) })" />
                      </og-form-field>
                      <og-form-field label="Fim" forId="og-stage-end">
                        <input id="og-stage-end" class="og-input-el og-input-mono" type="date" [value]="dateVal(stage().endAt)" (input)="patchStage({ endAt: toDateVal($any($event.target).value) })" />
                      </og-form-field>
                    </div>
                    <div class="og-step-toggles">
                      <og-toggle-row
                        title="É a Grande Final"
                        [desc]="grandFinalDesc()"
                        [on]="stage().isGrandFinal"
                        [disabled]="otherGrandFinal() !== null && !stage().isGrandFinal"
                        (toggled)="patchStage({ isGrandFinal: $event })"
                      />
                    </div>
                    <p class="og-liga-note">Com local e data preenchidos a etapa nasce como torneio publicado junto com a liga. Sem eles, fica planejada (pendente).</p>
                  </div>
                </og-card>
              </div>
              <aside class="og-step-split-aside" aria-label="Status da etapa">
                <og-liga-resumo kicker="Status da etapa" [summary]="stageStatus()" ctaLabel="Salvar etapa" ctaIcon="check" (cta)="onCta()" />
              </aside>
            </div>
          }
          @default {
            @switch (step()) {
              @case (1) {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card title="Detalhes" icon="flag">
                      <div class="og-step-stack">
                        <og-form-field label="Esporte">
                          <og-select-chips [options]="sportOptions" [active]="sportLabel[draft().sport]" (changed)="setSport($event)" />
                        </og-form-field>
                        <div class="og-field-grid">
                          <og-form-field label="Nome da liga" forId="og-league-name">
                            <input id="og-league-name" class="og-input-el" [value]="draft().name" (input)="patch({ name: $any($event.target).value })" placeholder="Ex.: Copa Goiás Beach 2026" />
                          </og-form-field>
                          <og-form-field label="Organização (opcional)" forId="og-league-org">
                            <input id="og-league-org" class="og-input-el" [value]="draft().organizationName" (input)="patch({ organizationName: $any($event.target).value })" placeholder="Ex.: Federação Goiana / Arena Pro" />
                          </og-form-field>
                        </div>
                        <div class="og-field-grid">
                          <og-form-field label="UF" forId="og-league-uf">
                            <select id="og-league-uf" class="og-select-el" (change)="onStateChange($any($event.target).value)">
                              <option value="">Selecione</option>
                              @for (s of brLocations.states; track s.sigla) {
                                <option [value]="s.sigla" [selected]="s.sigla === draft().state">{{ s.name }} ({{ s.sigla }})</option>
                              }
                            </select>
                          </og-form-field>
                          <og-form-field label="Cidade-sede" forId="og-league-city">
                            <select id="og-league-city" class="og-select-el" [disabled]="!draft().state" (change)="patch({ city: $any($event.target).value })">
                              <option value="">{{ !draft().state ? 'Selecione a UF primeiro' : (brLocations.loaded() ? 'Selecione' : 'Carregando…') }}</option>
                              @for (c of citiesForState(); track c) {
                                <option [value]="c" [selected]="c === draft().city">{{ c }}</option>
                              }
                            </select>
                          </og-form-field>
                        </div>
                        <og-form-field label="Descrição (opcional)" forId="og-league-desc">
                          <textarea
                            id="og-league-desc"
                            class="og-textarea-el"
                            rows="4"
                            placeholder="Apresente a proposta do circuito, critérios de participação e diferenciais da temporada."
                            [value]="draft().description"
                            (input)="patch({ description: $any($event.target).value })"
                          ></textarea>
                        </og-form-field>
                      </div>
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Prévia do circuito no app">
                    <og-liga-resumo kicker="Prévia do circuito" [summary]="previewHead" [ctaLabel]="asideCtaLabel()" (cta)="onCta()">
                      <article class="og-liga-preview" aria-label="Prévia do card da liga no app">
                        <div class="og-liga-preview-cover" [style.background-image]="preview().coverUrl ? 'url(&quot;' + preview().coverUrl + '&quot;)' : null">
                          <div class="og-liga-preview-scrim" aria-hidden="true"></div>
                          <span class="og-liga-preview-sport">{{ preview().sport }}</span>
                        </div>
                        <div class="og-liga-preview-body">
                          <h3 class="og-liga-preview-title" [class.placeholder]="!preview().hasTitle">{{ preview().title }}</h3>
                          <p class="og-liga-preview-sub">{{ preview().subtitle }}</p>
                        </div>
                      </article>
                    </og-liga-resumo>
                  </aside>
                </div>
              }
              @case (2) {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card kicker="Temporada" title="Intervalo do circuito" icon="calendar">
                      <div class="og-step-stack">
                        <div class="og-field-grid">
                          <og-form-field label="Começa em" forId="og-season-start">
                            <input id="og-season-start" class="og-input-el og-input-mono" type="date" [value]="dateVal(draft().seasonStartAt)" (input)="patch({ seasonStartAt: toDateVal($any($event.target).value) })" />
                          </og-form-field>
                          <og-form-field label="Termina em" forId="og-season-end">
                            <input id="og-season-end" class="og-input-el og-input-mono" type="date" [value]="dateVal(draft().seasonEndAt)" (input)="patch({ seasonEndAt: toDateVal($any($event.target).value) })" />
                          </og-form-field>
                        </div>
                        <div class="og-field-grid og-liga-season-row">
                          <og-stepper-static class="og-liga-compact-stepper" label="Etapas planejadas" [value]="'' + draft().plannedStagesCount" suffix="etapas" (bump)="bumpPlanned($event)" />
                          <div class="og-step-toggles">
                            <og-toggle-row title="Grande Final" desc="Fecha a temporada com os melhores do ranking." [on]="draft().grandFinalEnabled" (toggled)="patch({ grandFinalEnabled: $event })" />
                          </div>
                        </div>
                      </div>
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo da temporada">
                    <og-liga-resumo kicker="Resumo da temporada" [summary]="seasonView()" [ctaLabel]="asideCtaLabel()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case (3) {
                <og-card title="Categorias da liga">
                  <div style="display:flex;flex-direction:column;gap:12px">
                    @for (c of draft().categories; track c.id) {
                      <og-category-card
                        [name]="c.name.trim() || suggestCategoryName(c)"
                        [tags]="tagsOf(c)"
                        [vagas]="c.spots + ' ' + unitOf(c)"
                        [price]="brl(c.priceCents)"
                        [format]="bracketShortLabel[c.bracketSystem]"
                        [removable]="true"
                        (edit)="openCategoria(c.id)"
                        (remove)="removeCategory(c.id)"
                      />
                    }
                    <og-add-tile label="Adicionar categoria" sub="Vale para todas as etapas do circuito" (click)="openCategoria(null)" />
                  </div>
                </og-card>
              }
              @case (4) {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card kicker="Contagem" title="Como os pontos somam">
                      <div class="og-liga-counting" role="radiogroup" aria-label="Regra de contagem de pontos">
                        @for (mode of countingModes; track mode) {
                          <button
                            type="button"
                            role="radio"
                            class="og-radio-row og-liga-counting-option"
                            [class.selected]="draft().countingStagesMode === mode"
                            [attr.aria-checked]="draft().countingStagesMode === mode"
                            (click)="patch({ countingStagesMode: mode })"
                          >
                            <span class="og-radio-dot">
                              @if (draft().countingStagesMode === mode) {
                                <span></span>
                              }
                            </span>
                            <span class="og-radio-title">{{ countingLabel[mode] }}</span>
                          </button>
                        }
                      </div>
                    </og-card>
                    <og-card kicker="Pontuação" title="Tabela por colocação">
                      @if (isCustomTable()) {
                        <button card-action type="button" class="og-ghost-btn" (click)="resetPoints()">Restaurar padrão nexaGO</button>
                      }
                      <div class="og-liga-points">
                        @for (key of pointKeys; track key) {
                          <og-form-field [label]="pointFieldLabel(key)" [forId]="'og-points-' + key">
                            <input [id]="'og-points-' + key" class="og-input-el og-input-mono" type="number" min="0" step="10" [value]="pointsOf(key)" (input)="setPoints(key, $any($event.target).value)" />
                          </og-form-field>
                        }
                      </div>
                    </og-card>
                    <og-card>
                      <div class="og-liga-final">
                        <div class="og-liga-final-text">
                          <div class="og-card-kicker">Grande Final</div>
                          <div class="og-card-title">Classificação</div>
                          <p class="og-liga-note">Quantidade de duplas ou atletas que garantem vaga na decisão da temporada.</p>
                        </div>
                        <og-stepper-static class="og-liga-compact-stepper" label="Vagas na Grande Final" [value]="'' + draft().grandFinalSpots" suffix="vagas" (bump)="bumpGrandFinalSpots($event)" />
                      </div>
                      <div class="og-step-toggles og-liga-wildcard">
                        <og-toggle-row title="Convites (wildcard)" desc="Vagas extras por convite do organizador." [on]="draft().wildcardEnabled" (toggled)="patch({ wildcardEnabled: $event })" />
                      </div>
                      @if (draft().wildcardEnabled) {
                        <div class="og-field-grid og-liga-wildcard-spots">
                          <og-stepper-static class="og-liga-compact-stepper" label="Vagas por convite" [value]="'' + draft().wildcardSpots" suffix="vagas" (bump)="bumpWildcardSpots($event)" />
                        </div>
                      }
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo do ranking">
                    <og-liga-resumo kicker="Resumo do ranking" [summary]="rankingView()" [ctaLabel]="asideCtaLabel()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case (5) {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card title="Calendário de etapas">
                      <button card-action type="button" class="og-mini-btn" (click)="addStage()"><og-icon name="plus" [size]="14" />Adicionar etapa</button>
                      <div class="og-step-stack">
                        <div class="og-liga-stages">
                          @for (s of draft().stages; track s.id) {
                            <article class="og-liga-stage" [class.defined]="stageIsDefined(s)">
                              <span class="og-liga-stage-n">{{ s.order }}</span>
                              <div class="og-liga-stage-body">
                                <div class="og-liga-stage-head">
                                  <h3 class="og-liga-stage-name">{{ stageName(s) }}</h3>
                                  @if (s.isGrandFinal) {
                                    <span class="og-liga-stage-tag">Final</span>
                                  }
                                </div>
                                <p class="og-liga-stage-meta">{{ stageMeta(s) }}</p>
                              </div>
                              <div class="og-liga-stage-actions">
                                <button type="button" class="og-mini-btn" (click)="openEtapa(s.id)"><og-icon name="edit" [size]="14" />Editar</button>
                                <button type="button" class="og-ghost-btn og-liga-stage-remove" (click)="removeStage(s.id)">Remover</button>
                              </div>
                            </article>
                          }
                          <og-add-tile label="Adicionar etapa" sub="Nome, local e data — dá pra definir depois também" (click)="addStage()" />
                        </div>
                        <div class="og-liga-info">
                          <og-icon name="info" [size]="16" />
                          <p>Etapas com <strong>local e data</strong> nascem como torneios publicados junto com a liga. As demais ficam planejadas.</p>
                        </div>
                      </div>
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Panorama do calendário">
                    <og-liga-resumo kicker="Panorama do calendário" [summary]="calendarView()" [ctaLabel]="asideCtaLabel()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case (6) {
                <og-card [title]="draft().name || 'Liga'">
                  <og-review-row label="Esporte" [value]="sportLabel[draft().sport]" />
                  <og-review-row label="Temporada" [value]="reviewSeason()" />
                  <og-review-row label="Categorias" [value]="draft().categories.length + ' categorias'" />
                  <og-review-row label="Ranking" [value]="reviewRanking()" />
                  <og-review-row label="Grande Final" [value]="draft().grandFinalEnabled ? draft().grandFinalSpots + ' vagas' : 'Sem grande final'" />
                  <og-review-row label="Etapas" [value]="reviewStages()" />
                </og-card>
                @if (!hasDefinedStage()) {
                  <div class="og-banner">Defina ao menos uma etapa (com local e data) antes de publicar o circuito.</div>
                }
              }
            }
          }
        }
      </og-wizard-shell>
    }

    @if (removePending(); as target) {
      <og-confirm-dialog
        [title]="target.kind === 'categoria' ? 'Remover categoria?' : 'Remover etapa?'"
        [message]="
          target.kind === 'categoria'
            ? 'A categoria ' + target.label + ' sai do rascunho da liga com tudo que foi configurado nela.'
            : 'A etapa ' + target.label + ' sai do rascunho e as seguintes são renumeradas.'
        "
        confirmLabel="Remover"
        [destructive]="true"
        (confirmed)="confirmRemove(target)"
        (cancelled)="removePending.set(null)"
      />
    }
  `,
  styles: `
    .og-wizard-hint {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
      margin: 10px 0 0;
    }
  `,
})
export class CriarLigaComponent {
  private readonly auth = inject(AuthService);
  protected readonly brLocations = inject(BrLocationsService);

  /** Regras padrão do organizador (`/painel/config`) — aqui só as de categoria são usadas; o
   *  rascunho da liga tem modelo próprio (`league-create.model.ts`) e não recebe defaults. */
  private organizerDefaults: OrganizerEventDefaults = DEFAULT_ORGANIZER_EVENT_DEFAULTS;

  protected readonly draft = signal<LeagueCreateDraft>(emptyLeagueDraft());
  protected readonly step = signal<Step>(1);
  /** Passo mais avançado já alcançado (1-based) — limita o clique direto no stepper. */
  private readonly maxStepReached = signal(1);
  protected readonly subView = signal<SubView>(null);
  protected readonly saving = signal(false);
  protected readonly publishedId = signal<string | null>(null);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);

  protected readonly cat = signal<TournamentCategoryDraft>(emptyCategoryDraft('tmp'));
  protected readonly stage = signal<LeagueStageDraft>(emptyStageDraft(1));

  protected readonly sportLabel = SPORT_LABEL;
  protected readonly genderLabel = GENDER_LABEL;
  protected readonly ageBandLabel = AGE_BAND_LABEL;
  protected readonly skillLabel = SKILL_LEVEL_LABEL;
  protected readonly bracketShortLabel = BRACKET_SYSTEM_SHORT_LABEL;
  protected readonly countingLabel = COUNTING_MODE_LABEL;
  protected readonly countingModes: LeagueCountingStagesMode[] = ['best4Of6', 'best3Of5', 'allStages'];
  protected readonly sportOptions = Object.values(SPORT_LABEL);
  protected readonly genderOptions = Object.values(GENDER_LABEL);
  protected readonly ageBandOptions = Object.values(AGE_BAND_LABEL);
  protected readonly pointKeys = LEAGUE_RANKING_POINT_KEYS;
  protected readonly pointLabel = LEAGUE_RANKING_POINT_LABEL;
  protected readonly isCustomTable = computed(() => isCustomRankingTable(this.draft()));
  protected readonly stepLabels = STEP_LABELS;
  protected readonly suggestCategoryName = suggestCategoryName;
  protected readonly tagsOf = categoryTags;
  protected readonly unitOf = categoryUnitLabel;
  protected readonly disputeLabel = DISPUTE_LABEL;
  /** Tipos de disputa do esporte (`allowedTeamSizes` do catálogo) — individual só onde existe. */
  protected readonly disputeOptions = computed(() =>
    disputeOptionsForSport(this.draft().sport).map((d) => DISPUTE_LABEL[d]),
  );

  // ── Categoria de equipe (trio/quarteto/quinteto) ──
  protected readonly catIsTeam = computed(() => isTeamDispute(this.cat().dispute));
  protected readonly catTeamSize = computed(() => categoryTeamSize(this.cat()));
  protected readonly catUnit = computed(() => categoryUnitLabel(this.cat()));
  protected readonly catGenderOptions = computed(() =>
    this.catIsTeam() ? [...Object.values(GENDER_LABEL), 'Livre'] : Object.values(GENDER_LABEL),
  );
  protected readonly catGenderActive = computed(() =>
    this.catIsTeam() && this.cat().genderFree ? 'Livre' : GENDER_LABEL[this.cat().gender],
  );

  protected readonly levelPresetOptions = CATEGORY_LEVEL_PRESETS.map((p) => p.label);

  /** Preset cujo (min,max) casa com o draft; `null` = faixa legada (sem preset — nenhum chip
   *  ativo, mostra a faixa gravada em texto). */
  protected readonly activeLevelPreset = computed(() => {
    const c = this.cat();
    const hit = CATEGORY_LEVEL_PRESETS.find((p) => p.min === c.minSkillLevel && p.max === c.skillLevel);
    return hit?.label ?? null;
  });

  /** Faixa gravada formatada pro aviso de legado ("Avançado 1–Open"; sem piso → só o teto). */
  protected readonly levelRangeLabel = computed(() => {
    const c = this.cat();
    const max = this.skillLabel[c.skillLevel];
    return c.minSkillLevel ? `${this.skillLabel[c.minSkillLevel]}–${max}` : max;
  });

  protected readonly flow = computed(() => (this.subView() === 'categoria' ? 'Categoria da liga' : this.subView() === 'etapa' ? 'Etapa' : 'Criar liga'));
  protected readonly title = computed(() => (this.subView() === 'categoria' ? 'Builder de categoria' : this.subView() === 'etapa' ? 'Editar etapa' : TITLES[this.step()]!));
  protected readonly subtitle = computed(() => (this.subView() ? '' : SUBTITLES[this.step()]!));

  protected readonly ctaLabel = computed(() => {
    if (this.subView() === 'categoria') return 'Salvar categoria';
    if (this.subView() === 'etapa') return 'Salvar etapa';
    if (this.step() === 6) return 'Publicar circuito';
    return 'Continuar';
  });

  /** Só volta/avança pra onde já passou; nas subviews (categoria/etapa) o stepper trava,
   *  porque ali o cabeçalho descreve a subview, não o passo. */
  protected readonly unlockedUpTo = computed(() => (this.subView() !== null ? 0 : this.maxStepReached()));

  protected readonly hasDefinedStage = computed(() => this.draft().stages.some(isStageDefined));

  // ── Colunas fixas dos passos ──
  protected readonly previewHead = PREVIEW_HEAD;
  protected readonly preview = computed(() => leaguePreview(this.draft()));
  protected readonly seasonView = computed(() => seasonSummary(this.draft()));
  protected readonly rankingView = computed(() => rankingSummary(this.draft()));
  protected readonly calendarView = computed(() => calendarSummary(this.draft()));
  protected readonly stageStatus = computed(() => stageStatusSummary(this.stage(), this.draft().name));
  /** Outra etapa do calendário já marcada como Grande Final (a em edição não conta). */
  protected readonly otherGrandFinal = computed(() => existingGrandFinalStage(this.draft().stages, this.stage().id));
  protected readonly grandFinalDesc = computed(() => grandFinalToggleDesc(this.otherGrandFinal()));
  /** CTA da coluna fixa: nomeia o passo seguinte ("Continuar para Temporada"). */
  protected readonly asideCtaLabel = computed(() => {
    const next = STEP_LABELS[this.step()];
    return next ? `Continuar para ${next}` : this.ctaLabel();
  });
  protected readonly stageIsDefined = isStageDefined;
  protected readonly stageName = stageDisplayName;
  protected readonly stageMeta = stageMetaLabel;

  constructor() {
    void this.loadOrganizerDefaults();
  }

  /** Sem gate de loading porque nada aqui é aplicado ao abrir a tela: os defaults só entram
   *  quando o organizador abre o builder de uma categoria nova, bem depois da leitura. */
  private async loadOrganizerDefaults(): Promise<void> {
    const uid = this.auth.user()?.uid;
    if (!uid) return;
    this.organizerDefaults = (await fetchOrganizerSettings(uid)).defaults;
  }

  // ── Helpers ──
  protected patch(partial: Partial<LeagueCreateDraft>): void {
    this.draft.update((d) => ({ ...d, ...partial }));
  }

  protected patchCat(partial: Partial<TournamentCategoryDraft>): void {
    this.cat.update((c) => ({ ...c, ...partial }));
  }

  protected patchStage(partial: Partial<LeagueStageDraft>): void {
    this.stage.update((s) => ({ ...s, ...partial }));
  }

  /** Colocações exatas levam "(pts)"; as faixas já dizem as posições ("Quartas (5º–8º)"). */
  protected pointFieldLabel(key: string): string {
    const label = this.pointLabel[key] ?? key;
    return /^\d+$/.test(key) ? `${label} (pts)` : label.replace('-', '–');
  }

  protected pointsOf(key: string): number {
    return effectiveRankingPoints(this.draft())[key] ?? 0;
  }

  protected setPoints(key: string, raw: string): void {
    this.patch({ rankingPointsByPlace: withRankingPoint(this.draft(), key, raw) });
  }

  protected resetPoints(): void {
    this.patch({ rankingPointsByPlace: {} });
  }

  protected reviewRanking(): string {
    return reviewRankingSummary(this.draft());
  }

  protected readonly citiesForState = computed(() => this.brLocations.citiesFor(this.draft().state));

  protected onStateChange(uf: string): void {
    this.patch({ state: uf, city: '' });
  }

  protected readonly stageEffectiveState = computed(() => this.stage().state || this.draft().state);
  protected readonly citiesForStageState = computed(() => this.brLocations.citiesFor(this.stageEffectiveState()));

  protected onStageStateChange(uf: string): void {
    this.patchStage({ state: uf, city: '' });
  }

  protected brl(cents: number): string {
    return BRL.format(cents / 100);
  }

  protected toCents(value: string): number {
    const n = Number(value);
    return Number.isFinite(n) && n >= 0 ? Math.round(n * 100) : 0;
  }

  protected dateVal = dateToInput;
  protected toDateVal = inputToDate;

  protected setSport(label: string): void {
    const sport = (Object.keys(SPORT_LABEL) as TournamentSport[]).find((s) => SPORT_LABEL[s] === label);
    // O placar das categorias acompanha o esporte (as etapas herdam o perfil da categoria).
    // Sugestão intacta do esporte anterior também é refeita (liga nova: o esporte é sempre conhecido).
    // Tipo de disputa que o novo esporte não aceita (ex.: individual fora do tênis) vira dupla.
    if (sport) {
      this.patch({
        sport,
        categories: withSportDisputes(withSportScoring(this.draft().categories, sport, this.draft().sport), sport),
      });
    }
  }

  protected setCatGender(label: string): void {
    if (label === 'Livre') {
      // Livre só existe em equipe: sem restrição, exibido como misto nos leitores legados.
      this.cat.update((c) => normalizeCategoryComposition({ ...c, gender: 'mixed', genderFree: true }));
      return;
    }
    const gender = (Object.keys(GENDER_LABEL) as CategoryGender[]).find((g) => GENDER_LABEL[g] === label);
    if (gender) this.cat.update((c) => normalizeCategoryComposition({ ...c, gender, genderFree: false }));
  }

  protected setCatDispute(label: string): void {
    const dispute = (Object.keys(DISPUTE_LABEL) as CategoryDispute[]).find((d) => DISPUTE_LABEL[d] === label);
    if (!dispute) return;
    this.cat.update((c) => {
      const genderFree = isTeamDispute(dispute) ? c.genderFree : false;
      return normalizeCategoryComposition({ ...c, dispute, genderFree });
    });
  }

  /** Homens/mulheres por equipe são vasos comunicantes: soma travada no tamanho. */
  protected bumpCatMen(delta: number): void {
    this.cat.update((c) => {
      const size = categoryTeamSize(c);
      const men = Math.min(Math.max(c.menCount + delta, 1), size - 1);
      return { ...c, menCount: men, womenCount: size - men };
    });
  }

  protected setCatAgeBand(label: string): void {
    const band = (Object.keys(AGE_BAND_LABEL) as AgeBand[]).find((b) => AGE_BAND_LABEL[b] === label);
    if (band) this.patchCat({ ageBand: band });
  }

  protected setCatLevelPreset(label: string): void {
    const preset = CATEGORY_LEVEL_PRESETS.find((p) => p.label === label);
    if (preset) this.patchCat({ minSkillLevel: preset.min, skillLevel: preset.max });
  }

  protected bumpCatSpots(delta: number): void {
    // Dupla anda de 2 em 2 (comportamento histórico); equipe de 1 em 1.
    const step = disputeSpotsStep(this.cat().dispute);
    this.patchCat({ spots: Math.min(Math.max(this.cat().spots + delta * step, 2), 64) });
  }

  protected bumpPlanned(delta: number): void {
    this.patch({ plannedStagesCount: Math.min(Math.max(this.draft().plannedStagesCount + delta, 1), 12) });
  }

  protected bumpGrandFinalSpots(delta: number): void {
    this.patch({ grandFinalSpots: Math.min(Math.max(this.draft().grandFinalSpots + delta * 4, 4), 64) });
  }

  protected bumpWildcardSpots(delta: number): void {
    this.patch({ wildcardSpots: Math.min(Math.max(this.draft().wildcardSpots + delta, 1), 8) });
  }

  // ── Categorias ──
  protected openCategoria(id: string | null): void {
    const existing = id ? this.draft().categories.find((c) => c.id === id) : null;
    // Categoria existente abre como está; só a NOVA nasce com as regras padrão do organizador.
    this.cat.set(
      existing
        ? { ...existing }
        : applyOrganizerCategoryDefaults(
            { ...emptyCategoryDraft(`${Date.now()}`), priceCents: this.draft().defaultPriceCents },
            this.organizerDefaults,
            this.draft().sport,
          ),
    );
    this.subView.set('categoria');
  }

  /** Categoria ou etapa aguardando confirmação de remoção; `null` = diálogo fechado. O rótulo
   *  vai junto porque, depois de remover, não há mais de onde tirá-lo. */
  protected readonly removePending = signal<RemoveTarget | null>(null);

  protected removeCategory(id: string): void {
    const label = this.draft().categories.find((c) => c.id === id)?.name || 'sem nome';
    this.removePending.set({ kind: 'categoria', id, label });
  }

  protected confirmRemove(target: RemoveTarget): void {
    if (target.kind === 'categoria') {
      this.draft.update((d) => ({ ...d, categories: d.categories.filter((c) => c.id !== target.id) }));
    } else {
      this.draft.update((d) => ({
        ...d,
        stages: d.stages.filter((s) => s.id !== target.id).map((s, i) => ({ ...s, order: i + 1 })),
      }));
    }
    this.removePending.set(null);
  }

  // ── Etapas ──
  protected addStage(): void {
    const order = this.draft().stages.length + 1;
    this.stage.set(emptyStageDraft(order));
    this.subView.set('etapa');
  }

  protected openEtapa(id: string): void {
    const existing = this.draft().stages.find((s) => s.id === id);
    if (!existing) return;
    this.stage.set({ ...existing });
    this.subView.set('etapa');
  }

  protected removeStage(id: string): void {
    const stage = this.draft().stages.find((s) => s.id === id);
    if (!stage) return;
    this.removePending.set({ kind: 'etapa', id, label: stageDisplayName(stage) });
  }

  private saveStageFromEditor(): void {
    const stage = this.stage();
    const defined = isStageDefined(stage);
    const next: LeagueStageDraft = { ...stage, status: defined ? 'defined' : 'pending' };
    this.draft.update((d) => {
      const exists = d.stages.some((s) => s.id === next.id);
      const stages = exists ? d.stages.map((s) => (s.id === next.id ? next : s)) : [...d.stages, next];
      return { ...d, stages: stages.map((s, i) => ({ ...s, order: i + 1 })) };
    });
  }

  // ── Navegação / publicação ──
  protected onCta(): void {
    this.feedback.set(null);
    if (this.subView() === 'categoria') {
      const cat = this.cat();
      this.draft.update((d) => {
        const exists = d.categories.some((c) => c.id === cat.id);
        return { ...d, categories: exists ? d.categories.map((c) => (c.id === cat.id ? cat : c)) : [...d.categories, cat] };
      });
      this.subView.set(null);
      return;
    }
    if (this.subView() === 'etapa') {
      if (this.stage().isGrandFinal && this.otherGrandFinal()) {
        this.feedback.set({ ok: false, message: 'Esta liga já tem uma Grande Final. Desmarque a opção na etapa.' });
        return;
      }
      this.saveStageFromEditor();
      this.subView.set(null);
      return;
    }
    const s = this.step();
    if (s === 6) {
      void this.publish();
      return;
    }
    const error = this.stepBlock(s);
    if (error) {
      this.feedback.set({ ok: false, message: error });
      return;
    }
    this.step.set((s + 1) as Step);
    this.maxStepReached.update((m) => Math.max(m, s + 1));
  }

  /** Pulo direto pelo stepper — só chega aqui pra passo já alcançado, que já passou por `stepBlock`. */
  protected goToStep(n: number): void {
    if (n === this.step()) return;
    this.feedback.set(null);
    this.step.set(n as Step);
  }

  protected onBack(): void {
    this.feedback.set(null);
    if (this.subView()) {
      this.subView.set(null);
      return;
    }
    if (this.step() > 1) this.step.set((this.step() - 1) as Step);
  }

  private stepBlock(s: Step): string | null {
    const d = this.draft();
    if (s === 1 && (!d.name.trim() || !d.city.trim())) return 'Preencha nome e cidade-sede da liga.';
    if (s === 2 && (!d.seasonStartAt || !d.seasonEndAt || d.seasonEndAt < d.seasonStartAt)) return 'Preencha o intervalo da temporada (fim depois do início).';
    if (s === 3 && d.categories.length === 0) return 'Adicione ao menos uma categoria.';
    if (s === 3) return leagueBracketError(d);
    return null;
  }

  private async publish(): Promise<void> {
    const uid = this.auth.user()?.uid;
    if (!uid || this.saving()) return;
    const draft = this.draft();
    if (!isValidLeagueForPublish(draft)) {
      this.feedback.set({ ok: false, message: leagueBracketError(draft) ?? 'Revise os passos anteriores — há campos obrigatórios faltando.' });
      return;
    }
    if (grandFinalStagesCount(draft.stages) > 1) {
      this.feedback.set({ ok: false, message: 'Só uma etapa pode ser a Grande Final. Desmarque as outras em Etapas.' });
      return;
    }
    if (!this.hasDefinedStage()) {
      this.feedback.set({ ok: false, message: 'Defina ao menos uma etapa (com local e data) antes de publicar.' });
      return;
    }
    this.saving.set(true);
    try {
      const id = await publishLeague({ draft, managerId: uid });
      this.publishedId.set(id);
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao publicar a liga.' });
    } finally {
      this.saving.set(false);
    }
  }

  protected reviewSeason(): string {
    const d = this.draft();
    if (!d.seasonStartAt) return 'Temporada a definir';
    return `${dateToInput(d.seasonStartAt)} a ${dateToInput(d.seasonEndAt)} · ${d.plannedStagesCount} etapas planejadas`;
  }

  protected reviewStages(): string {
    const total = this.draft().stages.length;
    const defined = this.draft().stages.filter(isStageDefined).length;
    return `${total} etapas no calendário · ${defined} definidas (viram torneio na publicação)`;
  }
}
