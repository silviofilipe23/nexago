import { ChangeDetectionStrategy, Component, ElementRef, computed, effect, inject, signal } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { toSignal } from '@angular/core/rxjs-interop';
import { AuthService } from '../../../auth/auth.service';
import { fetchOrganizerSettings } from '../../data/organizer-settings-repository';
import {
  DEFAULT_ORGANIZER_EVENT_DEFAULTS,
  applyOrganizerCategoryDefaults,
  applyOrganizerDefaults,
  applyOrganizerPaymentDefaults,
  type OrganizerEventDefaults,
} from '../../data/organizer-settings.model';
import { loadTournamentDraft, publishTournamentDraft } from '../../data/tournament-create-mapper';
import { formatCentsInputValue, parseBRLInputToCents } from '../../data/tournament-collected';
import { KOC_MAX_TEAMS_PER_ROUND_HARD, kocPlanTotals, kocProposePhasePlan } from '../../data/koc-phase-plan';
import {
  AGE_BAND_LABEL,
  BEST_OF_LABEL,
  BRACKET_SYSTEM_DESCRIPTION,
  BRACKET_SYSTEM_LABEL,
  BRACKET_SYSTEM_SHORT_LABEL,
  CATEGORY_LEVEL_PRESETS,
  DISPUTE_LABEL,
  LEVEL_UP_TO_CHIP_LABEL,
  SKILL_LEVEL_LADDER,
  disputeOptionsForSport,
  disputeSpotsStep,
  withSportDisputes,
  GENDER_LABEL,
  KOC_MAX_ROUND_DURATION_SEC,
  KOC_MIN_ROUND_DURATION_SEC,
  KOC_MIN_TEAMS_PER_ROUND,
  KOC_SHALLOW_ROUND_DURATION_SEC,
  SKILL_LEVEL_LABEL,
  SPORT_LABEL,
  SUPPORTED_BRACKET_SYSTEMS,
  bracketSystemsForSport,
  categoryScoringView,
  scoringSportOf,
  autoTechnicalTimeoutAvailable,
  patchCategoryScoring,
  withSportScoring,
  type CategoryScoringPatch,
  TOURNAMENT_CREATE_STEPS,
  type AgeBand,
  type CategoryDispute,
  type CategoryGender,
  type TournamentBestOf,
  QUALIFY_ELIGIBLE_SYSTEMS,
  qualifyDraftError,
  qualifyStartError,
  type TournamentBracketSystem,
  type KobDraftConfig,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
  type TournamentCreateStep,
  type TournamentVisibility,
  type TournamentSport,
  canContinueFromStep,
  categoryStartError,
  categoryStartWindow,
  categoryTags,
  categoryTeamSize,
  categoryUnitLabel,
  categoryUpToLevel,
  categoryUnitSingular,
  defaultCategoryPrizes,
  emptyCategoryDraft,
  emptyTournamentDraft,
  isTeamDispute,
  isValidForPublish,
  kobConfigError,
  normalizeCategoryComposition,
  publishBlockReasonForUnsupportedBrackets,
  registrationWindowError,
  suggestCategoryName,
  totalPrizeCents,
  REGISTRATION_HOLD_OPTIONS,
  registrationHoldLabel,
  upToLevelHint,
  ONLINE_PAYMENT_OPTIONS,
  onlinePaymentLabel,
  onlinePaymentMethodsForLabel,
  paymentSummaryLabel,
} from '../../data/tournament-create.model';
import {
  OVERALL_QUALIFIER_OPTIONS,
  QUALIFY_MODE_EXTRA,
  QUALIFY_MODE_OVERALL,
  QUALIFY_MODE_PER_GROUP,
  defaultOverallQualifiers,
  extraQualifierOptions,
  extraQualifiersLabel,
  extraQualifiersNote,
  overallQualifiersLabel,
  overallQualifiersNote,
  type ExtraQualifiersChoice,
} from '../../data/groups-knockout-plan';
import { dateToInput, datetimeToInput, inputToDate, inputToDatetime } from './datetime-input';
import { OgKobConfigCardComponent } from './kob-config-card.component';
import { isBracketSwitchLocked, kobSpotsLabel, selectBracketSystem, withCategoryGender, withKobConfig } from './kob-categoria';
import { OgQualifyCardComponent } from './qualify-card.component';
import { OgCategoriaResumoComponent, type CategorySummarySpec } from './categoria-resumo.component';
import { OgCategoriasPanoramaComponent } from './categorias-panorama.component';
import { OgIdentidadePreviaComponent } from './identidade-previa.component';
import { identityPreview as buildIdentityPreview, TOURNAMENT_DESCRIPTION_MAX } from './identidade-previa';
import { OgLocalResumoComponent } from './local-resumo.component';
import { locationSummary } from './local-resumo';
import { OgInscricoesResumoComponent } from './inscricoes-resumo.component';
import { registrationSummary } from './inscricoes-resumo';
import { OgPremiacaoResumoComponent } from './premiacao-resumo.component';
import { categoryPrizeCents, prizeSummary } from './premiacao-resumo';
import { OgRevisaoResumoComponent } from './revisao-resumo.component';
import { categoriesLabel, reviewDay, reviewDayTime, reviewSummary } from './revisao-resumo';
import {
  categoriesPanorama,
  categoryEffectivePriceCents,
  categoryGenderFilter,
  categoryGenderFilters,
  categoryHasCustomPrice,
  GENDER_FILTER_LABEL,
  type CategoryGenderFilter,
} from './categorias-panorama';
import { categoryMaxRevenueCents, categorySetRulesLabel, categoryStructureSummary, type CategoryStructureSummary } from './categoria-resumo';
import { OgCardComponent } from '../../ui/card.component';
import { OgCategoryCardComponent } from '../../ui/category-card.component';
import { OgFormFieldComponent } from '../../ui/form-field.component';
import { OgConfirmDialogComponent } from '../../ui/confirm-dialog.component';
import { OgIconComponent } from '../../ui/icon.component';
import { OgAddTileComponent } from '../../ui/add-tile.component';
import { OgRadioRowComponent } from '../../ui/radio-row.component';
import { OgReviewRowComponent } from '../../ui/review-row.component';
import { OgSelectChipsComponent } from '../../ui/select-chips.component';
import { OgStepperStaticComponent } from '../../ui/stepper-static.component';
import { OgToggleRowComponent } from '../../ui/toggle-row.component';
import { OgWizardShellComponent } from '../../ui/wizard-shell.component';
import { NxPageLoadingComponent } from '../../../shared/loading/nx-page-loading.component';
import { BrLocationsService } from '@nexago/br-locations';
import { sportLabel } from '@nexago/sports';

type SubView = 'categoria' | 'premio' | null;

const STEP_TITLE: Record<TournamentCreateStep, string> = {
  identity: 'Identidade do torneio',
  location: 'Local e datas',
  categories: 'Categorias',
  registration: 'Inscrições',
  rules: 'Premiação, regulamento & ranking',
  review: 'Tudo pronto?',
};

/** Rótulos curtos do stepper — o array segue a ordem de `TOURNAMENT_CREATE_STEPS`. */
const STEP_LABEL: Record<TournamentCreateStep, string> = {
  identity: 'Identidade',
  location: 'Local',
  categories: 'Categorias',
  registration: 'Inscrições',
  rules: 'Premiação',
  review: 'Revisão',
};

const STEP_LABELS = TOURNAMENT_CREATE_STEPS.map((s) => STEP_LABEL[s]);

const STEP_SUBTITLE: Record<TournamentCreateStep, string> = {
  identity: 'O básico que aparece para os atletas na busca.',
  location: 'Onde e quando o torneio acontece.',
  categories: 'Cada categoria roda sua própria chave, formato, vagas e preço.',
  registration: 'Janela de inscrição e como você recebe.',
  rules: 'Premiação, regras oficiais e quanto vale no ranking.',
  review: 'Revise antes de publicar. Dá pra editar qualquer parte depois.',
};

/** Rei/Rainha da Praia não troca de formato depois de gravado: o servidor desfaz a mudança. */
const KOB_FORMAT_NOTE = 'Depois de salvar, o formato não muda. Para mudar o formato, exclua a categoria e crie outra.';

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });

/** Opções de visibilidade do passo "Revisão" (cards lado a lado). */
const VISIBILITY_OPTIONS: readonly { value: TournamentVisibility; title: string; desc: string }[] = [
  { value: 'publicListing', title: 'Público', desc: 'Aparece na busca e no Competir para todos.' },
  { value: 'linkOnly', title: 'Por link', desc: 'Só quem tem o link consegue ver e se inscrever.' },
];

const CAT_START_DAY = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit' });
const CAT_START_LABEL = new Intl.DateTimeFormat('pt-BR', { weekday: 'short', day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

function sameDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

/** Wizard REAL de criação/edição de torneio — mesmos 6 passos e regras do app
 *  (`tournament_create_draft.dart`/`tournament_create_logic.dart`); o doc gravado é idêntico
 *  ao do app (ver `tournament-create-mapper.ts`). Edição via `?editar=<id>` carrega o doc
 *  existente (rascunho OU publicado — publicado preserva o `listingStatus`), "Salvar rascunho"
 *  grava com status draft a qualquer momento. Upload de capa/regulamento (Storage) fica de
 *  fora por ora — o app também trata capa como opcional. */
@Component({
  selector: 'og-criar-torneio',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    OgWizardShellComponent,
    NxPageLoadingComponent,
    OgCardComponent,
    OgQualifyCardComponent,
    OgKobConfigCardComponent,
    OgCategoriaResumoComponent,
    OgCategoriasPanoramaComponent,
    OgIdentidadePreviaComponent,
    OgLocalResumoComponent,
    OgInscricoesResumoComponent,
    OgPremiacaoResumoComponent,
    OgRevisaoResumoComponent,
    OgFormFieldComponent,
    OgSelectChipsComponent,
    OgStepperStaticComponent,
    OgToggleRowComponent,
    OgRadioRowComponent,
    OgCategoryCardComponent,
    OgAddTileComponent,
    OgReviewRowComponent,
    OgIconComponent,
    OgConfirmDialogComponent,
  ],
  template: `
    @if (publishedId(); as pubId) {
      <div class="og-wizard-done" style="background:radial-gradient(60% 50% at 50% 30%, rgba(43,209,126,0.14) 0%, transparent 65%)">
        <div class="og-wizard-done-badge" style="background:var(--nx-win);box-shadow:0 0 0 1px rgba(43,209,126,0.4),0 16px 48px rgba(43,209,126,0.30)">
          <og-icon name="check" [size]="44" style="color:#0a0a0a" />
        </div>
        <div>
          <div class="og-wizard-done-kicker" style="color:var(--nx-win)">No ar · inscrições abertas</div>
          <h1>{{ draft().name }} está publicado!</h1>
          <p>Os atletas já podem encontrar e se inscrever. Compartilhe para lotar mais rápido.</p>
        </div>
        <div class="og-wizard-done-actions">
          <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', pubId]">Ver página do torneio</a>
          <a class="og-ghost-btn" routerLink="/painel/inicio">Voltar ao painel</a>
        </div>
      </div>
    } @else {
      <og-wizard-shell
        [flow]="flow()"
        [steps]="stepLabels"
        [step]="stepNumber()"
        [unlockedUpTo]="unlockedUpTo()"
        [title]="title()"
        [subtitle]="subtitle()"
        [ctaLabel]="ctaLabel()"
        [ctaDisabled]="saving() || catQualifyBlocked() || catKobBlocked()"
        [ctaBusy]="saving()"
        busyTitle="Salvando torneio…"
        busyDescription="Enviando os dados do torneio e a arte de capa."
        [showDraft]="subView() === null"
        (cta)="onCta()"
        (back)="onBack()"
        (saveDraft)="saveDraft()"
        (stepSelected)="goToStep($event)"
      >
        @if (feedback(); as fb) {
          <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
        }
        @if (editLoading()) {
          <app-nx-page-loading title="Carregando torneio…" subtitle="Preenchendo o rascunho para edição" />
        } @else if (defaultsLoading()) {
          <app-nx-page-loading title="Preparando o rascunho…" subtitle="Aplicando suas regras padrão de evento" />
        } @else {

        @switch (subView()) {
          @case ('categoria') {
            <div class="og-cat-builder">
              <div class="og-cat-builder-form">
                <og-card title="Identidade">
                  @if (catDisputeLocked()) {
                    <span card-action class="og-cat-badge">Categoria publicada</span>
                  }
                  <div class="og-cat-stack">
                    <og-form-field label="Nome da categoria (vazio = sugere pelo gênero/faixa/nível)">
                      <input class="og-input-el" [value]="cat().name" (input)="patchCat({ name: $any($event.target).value })" [placeholder]="suggestCategoryName(cat())" />
                      @if (catIsKob() && !cat().name.trim()) {
                        <p class="og-wizard-hint og-cat-field-note">Sugerido pelo formato e pelo gênero.</p>
                      }
                    </og-form-field>
                    <div class="og-field-grid">
                      <og-form-field label="Disputa">
                        @if (catIsKob()) {
                          <div class="og-kob-dispute">
                            <span class="og-kob-dispute-icon"><og-icon name="users" [size]="18" /></span>
                            <div>
                              <div class="og-kob-dispute-title">Individual</div>
                              <p>Definida pelo formato. A inscrição é de uma pessoa só.</p>
                            </div>
                          </div>
                        } @else {
                          <og-select-chips [options]="disputeOptions()" [active]="disputeLabel[cat().dispute]" (changed)="setCatDispute($event)" />
                          @if (catDisputeLocked()) {
                            <p class="og-wizard-hint og-cat-field-note">Categoria já publicada: o tipo de disputa não muda (as inscrições foram feitas nele).</p>
                          }
                        }
                      </og-form-field>
                      <og-form-field label="Gênero">
                        <og-select-chips [options]="catGenderOptions()" [active]="catGenderActive()" [disabledOptions]="catGenderDisabled()" (changed)="setCatGender($event)" />
                        @if (catIsKob()) {
                          <p class="og-wizard-hint og-cat-field-note">Rei/Rainha da Praia não tem categoria mista.</p>
                        }
                      </og-form-field>
                    </div>
                    @if (catIsTeam() && cat().gender === 'mixed' && !cat().genderFree) {
                      <div>
                        <div class="og-field-grid">
                          <og-stepper-static label="Homens por equipe" [value]="'' + cat().menCount" (bump)="bumpCatMen($event)" />
                          <og-stepper-static label="Mulheres por equipe" [value]="'' + cat().womenCount" (bump)="bumpCatMen(-$event)" />
                        </div>
                        <p class="og-wizard-hint">Cada equipe terá exatamente {{ cat().menCount }} homem{{ cat().menCount > 1 ? 's' : '' }} e {{ cat().womenCount }} mulher{{ cat().womenCount > 1 ? 'es' : '' }}.</p>
                      </div>
                    } @else if (catIsTeam() && cat().genderFree) {
                      <p class="og-wizard-hint og-cat-field-note">Sem restrição de gênero — qualquer composição de {{ catTeamSize() }} atletas.</p>
                    }
                    <og-form-field label="Faixa etária">
                      <og-select-chips [options]="ageBandOptions" [active]="ageBandLabel[cat().ageBand]" (changed)="setCatAgeBand($event)" />
                    </og-form-field>
                    <div>
                      <og-form-field label="Faixa de nível">
                        <og-select-chips [options]="levelChipOptions" [active]="levelChipActive()" (changed)="setCatLevelPreset($event)" />
                      </og-form-field>
                      @if (levelUpToActive()) {
                        <div style="margin-top:12px">
                          <og-form-field label="Até o nível">
                            <og-select-chips [options]="upToLevelOptions" [active]="skillLabel[cat().skillLevel]" (changed)="setCatUpToLevel($event)" />
                          </og-form-field>
                          <p class="og-wizard-hint">{{ upToLevelHint(cat().skillLevel) }}</p>
                        </div>
                      }
                      @if (cat().minSkillLevel != null && cat().minSkillLevel !== 'iniciante1') {
                        <p class="og-wizard-hint">Piso de nível: atletas sem nível declarado não conseguem se inscrever nesta categoria.</p>
                      }
                      @if (activeLevelPreset() === null && !levelUpToActive()) {
                        <p class="og-wizard-hint">Faixa personalizada (legado): {{ levelRangeLabel() }} — escolha um preset para alterar.</p>
                      }
                    </div>
                  </div>
                </og-card>

                <div class="og-cat-pair">
                  <og-card kicker="Agenda" title="Início da categoria">
                    <div class="og-cat-card-body">
                      @if (catStartWindow(); as win) {
                        <og-form-field label="Data e hora (opcional)">
                          <input
                            class="og-input-el"
                            type="datetime-local"
                            [min]="datetimeVal(win.min)"
                            [max]="datetimeVal(win.max)"
                            [value]="datetimeVal(cat().startsAt)"
                            aria-describedby="cat-start-help"
                            [attr.aria-invalid]="catStartError() ? 'true' : null"
                            (input)="patchCat({ startsAt: toDatetimeVal($any($event.target).value) })"
                          />
                        </og-form-field>
                        @if (catStartError(); as msg) {
                          <p id="cat-start-help" class="og-wizard-error" role="alert">{{ msg }}</p>
                        } @else {
                          <p id="cat-start-help" class="og-wizard-hint">{{ catStartHint() }}</p>
                        }
                      } @else {
                        <p class="og-wizard-hint og-cat-field-note">Defina o início e o fim do torneio no passo "Local e data" para escolher quando esta categoria começa.</p>
                      }
                    </div>
                    @if (catStartWindow() && cat().startsAt) {
                      <div class="og-cat-card-foot">
                        <button type="button" class="og-ghost-btn og-cat-clear-btn" (click)="patchCat({ startsAt: null })">
                          <og-icon name="close" [size]="13" />Remover horário
                        </button>
                      </div>
                    }
                  </og-card>

                  <og-card kicker="Vagas & preço" title="Configuração">
                    <div class="og-cat-card-body">
                      <div class="og-field-grid">
                        @if (catIsKob()) {
                          <og-form-field label="Vagas">
                            <div class="og-input og-kob-spots"><span>{{ catKobSpots() }}</span></div>
                            <p class="og-wizard-hint og-cat-field-note">Grupos × atletas por grupo. Ajuste em "Sistema de disputa".</p>
                          </og-form-field>
                        } @else {
                          <og-stepper-static [label]="cat().qualify ? 'Vagas diretas' : 'Vagas'" [value]="'' + cat().spots" [suffix]="catUnit()" (bump)="bumpCatSpots($event)" />
                        }
                        <og-form-field label="Preço desta categoria">
                          <div class="og-input og-brl-input">
                            <span class="og-brl-prefix">R$</span>
                            <input
                              type="text"
                              inputmode="decimal"
                              placeholder="0,00"
                              [disabled]="cat().useDefaultPrice"
                              [value]="catPriceInput()"
                              (input)="onCatPriceInput($any($event.target).value)"
                            />
                          </div>
                        </og-form-field>
                      </div>
                      @if (catIsTeam()) {
                        <p class="og-wizard-hint">Preço por equipe — cada atleta paga a própria cota (≈ {{ brl(catPricePerAthlete()) }}) ou um atleta paga o valor cheio.</p>
                      }
                    </div>
                    <div class="og-cat-card-foot">
                      <og-toggle-row
                        title="Usar preço padrão do torneio"
                        [desc]="brl(draft().defaultPriceCents) + ' por ' + catUnitSingular()"
                        [on]="cat().useDefaultPrice"
                        (toggled)="onCatUseDefaultPrice($event)"
                      />
                    </div>
                  </og-card>
                </div>

                <og-card kicker="Formato" title="Sistema de disputa da categoria">
                  <div class="og-cat-format-grid" role="radiogroup" aria-label="Sistema de disputa">
                    @for (bs of bracketOptions(); track bs) {
                      <og-radio-row
                        role="radio"
                        [class.og-cat-format-off]="!bracketSelectable(bs)"
                        [attr.aria-checked]="cat().bracketSystem === bs"
                        [attr.aria-disabled]="!bracketSelectable(bs) || null"
                        [attr.tabindex]="bracketSelectable(bs) ? 0 : -1"
                        [selected]="cat().bracketSystem === bs"
                        [title]="bracketLabel[bs]"
                        [desc]="bracketDesc[bs]"
                        [right]="bracketHint(bs)"
                        (click)="selectBracket(bs)"
                        (keydown.enter)="selectBracket(bs)"
                        (keydown.space)="selectBracket(bs); $event.preventDefault()"
                      />
                    }
                  </div>
                  @if (catQualifyProtected()) {
                    <p class="og-wizard-hint">O qualify já tem inscritos.</p>
                  }
                  @if (catSavedBracketIsKob()) {
                    <p class="og-wizard-hint" role="note">{{ kobFormatNote }}</p>
                  }

                  <div class="og-cat-rules">
                    @if (cat().bracketSystem === 'groupsThenKnockout') {
                      <og-form-field label="Classificação para o mata-mata">
                        <og-select-chips [options]="qualifyModes" [active]="catQualifyModeLabel()" (changed)="setCatQualifyMode($event)" />
                      </og-form-field>
                      <div>
                        <div class="og-field-grid">
                          <og-stepper-static [label]="catGroupUnitLabel() + ' por grupo'" [value]="'' + cat().teamsPerGroup" (bump)="bumpCat('teamsPerGroup', $event, 2, 8)" />
                          @if (catQualifyMode() === 'extra') {
                            @if (catExtraOptionLabels().length > 0) {
                              <og-form-field label="Vagas no mata-mata">
                                <og-select-chips [options]="catExtraOptionLabels()" [active]="catExtraActiveLabel()" (changed)="setCatExtraChoice($event)" />
                              </og-form-field>
                            }
                          } @else if (cat().overallQualifiers > 0) {
                            <og-form-field label="Classificam no total">
                              <og-select-chips [options]="overallOptions" [active]="'' + cat().overallQualifiers" (changed)="setCatOverallQualifiers($event)" />
                            </og-form-field>
                          } @else {
                            <og-stepper-static label="Classificam" [value]="'' + cat().qualifiersPerGroup" (bump)="bumpCat('qualifiersPerGroup', $event, 1, 4)" />
                          }
                        </div>
                        @if (catQualifyMode() === 'extra') {
                          <p class="og-wizard-hint">{{ catExtraHint() }}</p>
                        }
                        @if (cat().overallQualifiers > 0) {
                          <p class="og-wizard-hint">{{ overallNote(cat().overallQualifiers) }}</p>
                          @if (cat().overallQualifiers > cat().spots) {
                            <p class="og-wizard-hint">A categoria tem {{ cat().spots }} vagas, menos que as {{ overallLabel(cat().overallQualifiers) }}: aumente as vagas ou escolha um total menor.</p>
                          }
                        }
                      </div>
                      <hr class="og-cat-rules-sep" />
                    }
                    @if (catIsKob()) {
                      <og-kob-config-card [config]="cat().kob" [gender]="cat().gender" [scoring]="catPointsScoring()" (configChange)="setCatKob($event)" />
                      <hr class="og-cat-rules-sep" />
                    }
                    @if (cat().bracketSystem === 'kingOfCourt') {
                      <!-- Baterias e classificadas não moram aqui: quem decide é a tela de
                           gerar chave, que conhece as inscritas de verdade. O wizard só
                           conhece as VAGAS. -->
                      <div class="og-field-grid">
                        <og-stepper-static label="Máximo por bateria" [value]="'' + cat().kocMaxTeamsPerRound" (bump)="bumpCat('kocMaxTeamsPerRound', $event, kocMinTeams, kocMaxTeams)" />
                        <og-stepper-static label="Duração da rodada" [value]="kocDurationLabel()" (bump)="bumpKocDuration($event)" />
                      </div>
                      <!-- O número que decide a publicação não é nenhum stepper: é o tempo
                           TOTAL de quadra. Duração de rodada isolada não responde "cabe na
                           minha reserva?"; o total responde. -->
                      <div class="og-radio-row og-cat-note-row">
                        <div class="og-radio-body">
                          <div class="og-radio-title">{{ kocPlanTitle() }}</div>
                          <div class="og-radio-desc">{{ kocPlanDesc() }}</div>
                        </div>
                      </div>
                      @if (cat().kocRoundDurationSec < kocShallowSec) {
                        <div class="og-radio-row og-cat-note-row">
                          <div class="og-radio-body">
                            <div class="og-radio-title">Rodada curta</div>
                            <div class="og-radio-desc">Abaixo de 10 min dá cerca de 12 rallies por dupla — raso para uma classificatória.</div>
                          </div>
                        </div>
                      }
                      <hr class="og-cat-rules-sep" />
                    }

                    <og-form-field label="Melhor de">
                      <og-select-chips [options]="['Set único', 'MD3', 'MD5']" [active]="bestOfLabel[cat().bestOf]" (changed)="setCatBestOf($event)" />
                    </og-form-field>
                    <!-- No Rei/Rainha da Praia o placar próprio de cada fase fica no cartão do formato. -->
                    @if (!catIsKob()) {
                      <div class="og-field-grid og-cat-toggle-grid">
                        @if (cat().bestOf === 'singleSet') {
                          <og-toggle-row title="Mata-mata em MD3" desc="Quartas, semifinais e final já nascem em melhor de 3 sets; a fase de grupos segue em set único." [on]="cat().knockoutBestOf3" (toggled)="patchCat({ knockoutBestOf3: $event })" />
                        }
                        <og-toggle-row title="Final em MD5" desc="A decisão do título usa melhor de 5 sets." [on]="cat().finalBestOf5" (toggled)="patchCat({ finalBestOf5: $event })" />
                        @if (catScoring()?.kind === 'sets_games') {
                          <og-toggle-row title="Sem vantagem" desc="No 40-40, o próximo ponto fecha o game." [on]="catNoAd()" (toggled)="patchCatScoring({ noAd: $event })" />
                        }
                      </div>
                    }
                    <!-- Placar da categoria (spec multiesporte 2d2a): os campos do tipo do esporte. -->
                    <div class="og-field-grid">
                      @if (catScoring(); as sc) {
                        @if (sc.kind === 'sets_points') {
                          <og-stepper-static label="Set até" [value]="'' + sc.setTarget" suffix="pontos" (bump)="bumpCatScoring('setTarget', $event)" />
                          @if (cat().bestOf !== 'singleSet') {
                            <og-stepper-static label="Set decisivo até" [value]="'' + sc.decidingSetTarget" suffix="pontos" (bump)="bumpCatScoring('decidingSetTarget', $event)" />
                          }
                        } @else if (cat().bestOf !== 'singleSet') {
                          <og-form-field label="Set decisivo">
                            <og-select-chips [options]="decidingSetOptions" [active]="sc.decidingSet === 'super_tiebreak' ? decidingSetOptions[0] : decidingSetOptions[1]" (changed)="setCatDecidingSet($event)" />
                          </og-form-field>
                        }
                      }
                      <og-stepper-static label="Limite de inscrições por atleta" [value]="'' + cat().maxRegistrationsPerAthlete" suffix="categorias" (bump)="bumpCat('maxRegistrationsPerAthlete', $event, 1, 5)" />
                    </div>
                  </div>
                </og-card>

                @if (qualifyEligible()) {
                  <og-qualify-card
                    [category]="cat()"
                    [protectedIds]="draft().protectedQualifyCategoryIds"
                    [mainPriceCents]="catEffectivePriceCents()"
                    [startWindow]="catStartWindow()"
                    [startError]="catQualifyStartError()"
                    (qualifyChange)="patchCat({ qualify: $event })"
                  />
                }
              </div>

              <aside class="og-cat-builder-aside" aria-label="Resumo da categoria">
                <og-categoria-resumo
                  [name]="catDisplayName()"
                  [tags]="catSummaryTags()"
                  [formatLabel]="bracketShortLabel[cat().bracketSystem]"
                  [structure]="catStructure()"
                  [specs]="catSummarySpecs()"
                  [saveDisabled]="saving() || catQualifyBlocked() || catKobBlocked()"
                  [icon]="catIsKob() ? 'crown' : null"
                  [note]="catIsKob() ? kobFormatNote : ''"
                  (save)="onCta()"
                  (saveAndNew)="saveCategoryAndNew()"
                />
              </aside>
            </div>
          }
          @case ('premio') {
            <og-card title="Categoria">
              <og-select-chips [options]="categoryNames()" [active]="premioCategoryName()" (changed)="setPremioCategory($event)" />
            </og-card>
            <og-card kicker="Total" title="Premiação total da categoria (R$)">
              <input class="og-input-el" type="number" min="0" step="100" [value]="premioTotalReais()" (input)="setPremioTotal($any($event.target).value)" />
              <p class="og-wizard-hint">Distribui automaticamente 50% / 31% / 19% entre 1º, 2º e 3º — ajuste abaixo.</p>
            </og-card>
            <og-card title="Distribuição por colocação">
              @for (p of premioCat()?.prizes ?? []; track p.position; let i = $index) {
                <div class="og-premio-place-row">
                  <div class="og-premio-place-badge" [style.background]="premioColor(i)">{{ p.position }}º</div>
                  <span class="og-premio-place-label">{{ p.label ?? 'Colocação' }}</span>
                  <input class="og-input-el" style="max-width:160px" type="number" min="0" step="50" [value]="p.valueCents / 100" (input)="setPremioValue(i, $any($event.target).value)" />
                </div>
              }
            </og-card>
            <og-card title="Aplicar">
              <og-toggle-row title="Aplicar a todas as categorias" desc="Usa esta mesma distribuição nas outras categorias." [on]="false" (toggled)="applyPremioToAll()" />
            </og-card>
          }
          @default {
            @switch (step()) {
              @case ('identity') {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card title="Detalhes" icon="trophy">
                      <div class="og-step-stack">
                        <og-form-field label="Esporte">
                          @if (draft().sportRaw; as sportRaw) {
                            <div class="og-config-row"><span class="val">{{ lockedSportLabel(sportRaw) }}</span><span class="lbl">Não pode ser alterado nesta versão do painel.</span></div>
                          } @else {
                            <og-select-chips [options]="sportOptions" [active]="sportLabel[draft().sport]" (changed)="setSport($event)" />
                          }
                        </og-form-field>
                        <og-form-field label="Nome do torneio" forId="og-tournament-name">
                          <input id="og-tournament-name" class="og-input-el" [value]="draft().name" (input)="patch({ name: $any($event.target).value })" placeholder="Ex.: Open Goiânia Beach" />
                        </og-form-field>
                        <div class="og-field">
                          <div class="og-field-label-row">
                            <label class="og-field-label" for="og-tournament-desc">Descrição (opcional)</label>
                            <span class="og-field-counter" aria-live="polite">{{ draft().description.length }} / {{ descriptionMax }}</span>
                          </div>
                          <textarea
                            id="og-tournament-desc"
                            class="og-textarea-el"
                            rows="4"
                            [attr.maxlength]="descriptionMax"
                            placeholder="Conte o formato, diferenciais da arena, estrutura de premiação e regras gerais para os atletas."
                            [value]="draft().description"
                            (input)="patch({ description: $any($event.target).value })"
                          ></textarea>
                        </div>
                      </div>
                    </og-card>
                    <og-card kicker="Capa" title="Imagem de capa (opcional)" icon="image">
                      @if (coverPreviewUrl()) {
                        <div card-action class="og-cover-actions">
                          <button type="button" class="og-mini-btn" (click)="coverInput.click()"><og-icon name="image" [size]="14" />Trocar</button>
                          <button type="button" class="og-mini-btn og-mini-btn-danger" (click)="clearCover()"><og-icon name="trash" [size]="14" />Remover</button>
                        </div>
                      }
                      <p class="og-cover-hint">Proporção 16:9 recomendada (1600 × 900 px), JPG, PNG ou WebP até {{ maxCoverMb }} MB. Aparece no card da busca e no topo da página do torneio.</p>
                      <input #coverInput type="file" accept="image/jpeg,image/png,image/webp" hidden (change)="onCoverPicked($event)" />
                      @if (coverPreviewUrl(); as preview) {
                        <div class="og-cover-preview" role="img" aria-label="Capa do torneio" [style.background-image]="'url(&quot;' + preview + '&quot;)'"></div>
                      } @else {
                        <button type="button" class="og-dropzone og-cover-dropzone" (click)="coverInput.click()">
                          <og-icon name="image" [size]="20" />
                          Escolher imagem de capa
                        </button>
                      }
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Prévia do torneio na busca">
                    <og-identidade-previa [preview]="identityPreview()" [ctaLabel]="asideCtaLabel()" [ctaDisabled]="saving()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case ('location') {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card kicker="Local" title="Onde acontece" icon="pin">
                      <div class="og-step-stack">
                        <div class="og-field-grid">
                          <og-form-field label="Arena / clube" forId="og-arena-name">
                            <input id="og-arena-name" class="og-input-el" [value]="draft().locationName" (input)="patch({ locationName: $any($event.target).value })" placeholder="Ex.: Arena ErreJota" />
                          </og-form-field>
                          <og-form-field label="Endereço" forId="og-arena-address">
                            <input id="og-arena-address" class="og-input-el" [value]="draft().locationAddress" (input)="patch({ locationAddress: $any($event.target).value })" placeholder="Av. ou rua, número e bairro" />
                          </og-form-field>
                        </div>
                        <div class="og-field-grid">
                          <og-form-field label="UF" forId="og-arena-uf">
                            <select id="og-arena-uf" class="og-select-el" (change)="onStateChange($any($event.target).value)">
                              <option value="">Selecione</option>
                              @for (s of brLocations.states; track s.sigla) {
                                <option [value]="s.sigla" [selected]="s.sigla === draft().state">{{ s.name }} ({{ s.sigla }})</option>
                              }
                            </select>
                          </og-form-field>
                          <og-form-field label="Cidade" forId="og-arena-city">
                            <select id="og-arena-city" class="og-select-el" [disabled]="!draft().state" (change)="patch({ city: $any($event.target).value })">
                              <option value="">{{ !draft().state ? 'Selecione a UF primeiro' : (brLocations.loaded() ? 'Selecione' : 'Carregando…') }}</option>
                              @for (c of citiesForState(); track c) {
                                <option [value]="c" [selected]="c === draft().city">{{ c }}</option>
                              }
                            </select>
                          </og-form-field>
                        </div>
                        <div class="og-field-grid og-loc-courts">
                          <og-stepper-static label="Quadras disponíveis" [value]="'' + draft().courtsCount" suffix="quadras" (bump)="bumpCourts($event)" />
                          <p class="og-loc-courts-hint">Usado para distribuir os horários das partidas e evitar conflitos simultâneos na operação ao vivo.</p>
                        </div>
                      </div>
                    </og-card>
                    <og-card kicker="Quando" title="Data e horário" icon="calendar">
                      <div class="og-field-grid og-field-grid-3">
                        <og-form-field label="Início" forId="og-date-start">
                          <input id="og-date-start" class="og-input-el og-input-mono" type="date" [value]="dateVal(draft().startAt)" (input)="patch({ startAt: toDateVal($any($event.target).value) })" />
                        </og-form-field>
                        <og-form-field label="Fim" forId="og-date-end">
                          <input id="og-date-end" class="og-input-el og-input-mono" type="date" [value]="dateVal(draft().endAt)" (input)="patch({ endAt: toDateVal($any($event.target).value) })" />
                        </og-form-field>
                        <og-form-field label="1º jogo (opcional)" forId="og-first-match">
                          <input id="og-first-match" class="og-input-el og-input-mono" type="datetime-local" [value]="datetimeVal(draft().firstMatchAt)" (input)="patch({ firstMatchAt: toDatetimeVal($any($event.target).value) })" />
                        </og-form-field>
                      </div>
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo de local e agenda">
                    <og-local-resumo [summary]="locSummary()" [ctaLabel]="asideCtaLabel()" [ctaDisabled]="saving()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case ('categories') {
                <div class="og-cat-step">
                  <section class="og-card og-cat-step-list" aria-labelledby="og-cat-step-title">
                    <header class="og-cat-step-head">
                      <div class="og-cat-step-head-main">
                        <h2 id="og-cat-step-title" class="og-cat-step-title">Categorias do torneio ({{ draft().categories.length }})</h2>
                        @if (genderFilters().length > 1) {
                          <div class="og-cat-step-filters" role="group" aria-label="Filtrar categorias por gênero">
                            <button type="button" class="og-cat-filter" [class.active]="activeGenderFilter() === 'all'" [attr.aria-pressed]="activeGenderFilter() === 'all'" (click)="genderFilter.set('all')">Todas</button>
                            @for (g of genderFilters(); track g) {
                              <button type="button" class="og-cat-filter" [class.active]="activeGenderFilter() === g" [attr.aria-pressed]="activeGenderFilter() === g" (click)="genderFilter.set(g)">{{ genderFilterLabel[g] }}</button>
                            }
                          </div>
                        }
                      </div>
                      <button type="button" class="og-mini-btn" (click)="openCategoriaBuilder(null)"><og-icon name="plus" [size]="14" />Adicionar categoria</button>
                    </header>
                    <div class="og-cat-step-items">
                      @for (c of visibleCategories(); track c.id) {
                        <og-category-card
                          [name]="c.name.trim() || suggestCategoryName(c)"
                          [tags]="tagsOf(c)"
                          [vagas]="c.spots + ' ' + unitOf(c)"
                          [price]="brl(effectivePriceOf(c, draft().defaultPriceCents))"
                          [customPrice]="hasCustomPrice(c, draft().defaultPriceCents)"
                          [format]="bracketShortLabel[c.bracketSystem]"
                          [start]="startLabelOf(c)"
                          [startError]="categoryStartError(c, draft())"
                          [removable]="!bracketCategoryIds().has(c.id)"
                          (edit)="openCategoriaBuilder(c.id)"
                          (remove)="removeCategory(c.id)"
                        />
                      }
                      @if (hasBracketCategory()) {
                        <p class="og-wizard-hint">Categoria com chave publicada não pode ser removida: os jogos e as inscrições dela ficariam sem categoria.</p>
                      }
                      <og-add-tile label="Adicionar categoria" sub="Gênero, idade, nível, vagas e preço" (click)="openCategoriaBuilder(null)" />
                    </div>
                  </section>
                  <aside class="og-cat-step-aside" aria-label="Resumo das categorias">
                    <og-categorias-panorama
                      [panorama]="catPanorama()"
                      [defaultPriceCents]="draft().defaultPriceCents"
                      [ctaLabel]="ctaLabel()"
                      [ctaDisabled]="saving()"
                      (cta)="onCta()"
                      (defaultPriceChange)="setDefaultPrice($event)"
                    />
                  </aside>
                </div>
              }
              @case ('registration') {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <og-card kicker="Período" title="Janela de inscrição" icon="calendar">
                      <div class="og-field-grid">
                        <og-form-field label="Abrem em" forId="og-reg-open">
                          <input id="og-reg-open" class="og-input-el og-input-mono" type="datetime-local" [value]="datetimeVal(draft().registrationOpensAt)" (input)="patch({ registrationOpensAt: toDatetimeVal($any($event.target).value) })" />
                        </og-form-field>
                        <og-form-field label="Fecham em" forId="og-reg-close">
                          <input id="og-reg-close" class="og-input-el og-input-mono" type="datetime-local" [value]="datetimeVal(draft().registrationClosesAt)" (input)="patch({ registrationClosesAt: toDatetimeVal($any($event.target).value) })" />
                        </og-form-field>
                      </div>
                      @if (windowError(); as msg) {
                        <p class="og-wizard-error">{{ msg }}</p>
                      }
                    </og-card>
                    <og-card kicker="Pagamento" title="Como o organizador recebe" icon="cash">
                      <div class="og-step-stack">
                        <og-radio-row
                          class="og-reg-pay-option"
                          style="cursor:pointer"
                          [selected]="draft().paymentMode === 'appPixCard'"
                          title="Pelo app — Pix e cartão"
                          desc="O atleta paga na inscrição. Repasse automático em D+2."
                          right="Recomendado"
                          (click)="patch({ paymentMode: 'appPixCard' })"
                        />
                        <!-- <og-radio-row
                          style="cursor:pointer"
                          [selected]="draft().paymentMode === 'directWithOrganizer'"
                          title="Direto com o organizador"
                          desc="Você combina e recebe por fora. O app só reserva a vaga."
                          (click)="patch({ paymentMode: 'directWithOrganizer' })"
                        /> -->
                        @if (draft().paymentMode === 'appPixCard') {
                          <og-form-field label="Formas aceitas">
                            <og-select-chips
                              [options]="onlinePaymentOptions"
                              [active]="onlinePaymentActive()"
                              (changed)="patch({ onlinePaymentMethods: onlinePaymentMethodsForLabel($event) })"
                            />
                            <p class="og-wizard-hint">No cartão o atleta paga as taxas do cartão por cima do valor. Seu repasse fica igual ao do Pix.</p>
                          </og-form-field>
                        }
                        @if (draft().paymentMode === 'directWithOrganizer') {
                          <div class="og-field-grid">
                            <og-form-field label="Chave PIX" forId="og-pix-key">
                              <input id="og-pix-key" class="og-input-el og-input-mono" [value]="draft().organizerPixKey" (input)="patch({ organizerPixKey: $any($event.target).value })" />
                            </og-form-field>
                            <og-form-field label="Nome do recebedor" forId="og-pix-receiver">
                              <input id="og-pix-receiver" class="og-input-el" [value]="draft().organizerPixRecipientName" (input)="patch({ organizerPixRecipientName: $any($event.target).value })" />
                            </og-form-field>
                          </div>
                        }
                      </div>
                    </og-card>
                    <og-card kicker="Vagas" title="Regras de vagas" icon="users">
                      <div class="og-step-toggles">
                        <og-toggle-row title="Lista de espera" desc="Quando lotar, as novas inscrições entram na fila automaticamente." [on]="draft().waitlistEnabled" (toggled)="patch({ waitlistEnabled: $event })" />
                        @if (!isAllKob()) {
                          <og-toggle-row title="Exigir dupla já formada" desc="Sem inscrição individual: a vaga só é criada quando o parceiro aceita o convite." [on]="draft().requireFormedPair" (toggled)="patch({ requireFormedPair: $event })" />
                        }
                        <og-toggle-row
                          title="Prazo para pagar"
                          [desc]="holdDesc()"
                          [on]="draft().registrationHoldEnabled"
                          (toggled)="patch({ registrationHoldEnabled: $event })"
                        />
                      </div>
                      @if (draft().registrationHoldEnabled) {
                        <div class="og-field-grid og-reg-hold">
                          <og-form-field label="Tempo de garantia da vaga" forId="og-reg-hold">
                            <select id="og-reg-hold" class="og-select-el" (change)="patch({ registrationHoldMinutes: +$any($event.target).value })">
                              @for (o of holdOptions; track o.minutes) {
                                <option [value]="o.minutes" [selected]="o.minutes === draft().registrationHoldMinutes">{{ o.label }}</option>
                              }
                            </select>
                          </og-form-field>
                          <p class="og-reg-hold-hint">Sem o Pix ou o cartão confirmado nesse prazo, a inscrição expira sozinha e a vaga volta pro público.</p>
                        </div>
                      }
                    </og-card>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo de inscrições">
                    <og-inscricoes-resumo [summary]="regSummary()" [ctaLabel]="asideCtaLabel()" [ctaDisabled]="saving()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case ('rules') {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    <section class="og-card og-rules-prize" aria-labelledby="og-rules-prize-title">
                      <header class="og-rules-prize-head">
                        <og-icon class="og-card-head-icon" name="trophy" [size]="20" />
                        <div class="og-rules-prize-head-text">
                          <h2 id="og-rules-prize-title" class="og-card-title">Premiação em dinheiro</h2>
                          <p class="og-rules-prize-desc">Desligue para premiar só com troféus e brindes.</p>
                        </div>
                        <button
                          type="button"
                          role="switch"
                          class="og-toggle"
                          [class.on]="draft().cashPrizesEnabled"
                          [attr.aria-checked]="draft().cashPrizesEnabled"
                          aria-labelledby="og-rules-prize-title"
                          (click)="patch({ cashPrizesEnabled: !draft().cashPrizesEnabled })"
                        ></button>
                      </header>
                      @if (draft().cashPrizesEnabled) {
                        <div class="og-rules-prize-list">
                          <div class="og-rules-prize-list-head">
                            <h3>Por categoria</h3>
                            <span class="og-rules-prize-total">{{ brl(totalPrize()) }} no total</span>
                          </div>
                          @for (c of draft().categories; track c.id) {
                            <div class="og-premio-mini">
                              <span class="name">{{ c.name.trim() || suggestCategoryName(c) }}</span>
                              <span class="total">{{ brl(prizeTotalOf(c)) }}</span>
                              <button type="button" class="og-mini-btn" (click)="openPremioEditor(c.id)"><og-icon name="edit" [size]="13" />Editar premiação</button>
                            </div>
                          } @empty {
                            <p class="og-wizard-hint">Cadastre as categorias no passo Categorias para definir a premiação de cada uma.</p>
                          }
                        </div>
                      }
                    </section>
                    <og-card kicker="Documento" title="Regulamento" icon="flag">
                      <og-form-field label="Observações / regulamento (opcional)" forId="og-rules-notes">
                        <textarea id="og-rules-notes" class="og-textarea-el" rows="3" [value]="draft().regulationNotes" (input)="patch({ regulationNotes: $any($event.target).value })" placeholder="Súmula digital obrigatória. Bola Mikasa VLS300…"></textarea>
                      </og-form-field>
                    </og-card>
                    <div class="og-rules-pair">
                      <og-card kicker="Uniforme" title="Regras de uniforme" icon="shirt">
                        <div class="og-step-toggles">
                          <og-toggle-row title="Uniforme obrigatório" desc="Camisa padronizada para todos os atletas." [on]="draft().uniformRequired" (toggled)="patch({ uniformRequired: $event })" />
                          <og-toggle-row title="Número na camisa" desc="Identificação numérica por atleta." [on]="draft().uniformRequired && draft().uniformNumberOnShirt" [disabled]="!draft().uniformRequired" (toggled)="patch({ uniformNumberOnShirt: $event })" />
                          <og-toggle-row title="Nome do atleta" desc="Sobrenome impresso na camisa." [on]="draft().uniformRequired && draft().uniformNameOnShirt" [disabled]="!draft().uniformRequired" (toggled)="patch({ uniformNameOnShirt: $event })" />
                        </div>
                      </og-card>
                      <section class="og-card og-rules-pair-stack">
                        @if (autoTechnicalTimeoutOffered()) {
                          <div class="og-rules-pair-part">
                            <div class="og-card-head">
                              <og-icon class="og-card-head-icon" name="clock" [size]="20" />
                              <div class="og-card-head-text">
                                <div class="og-card-kicker">Mesa</div>
                                <h2 class="og-card-title">Tempo técnico</h2>
                              </div>
                            </div>
                            <div class="og-step-toggles">
                              <og-toggle-row
                                title="Tempo técnico no 21º ponto"
                                desc="Abre 1 min automático quando a soma do set chega a 21, sem gastar os tempos das duplas (exceto tie-break de 15)."
                                [on]="draft().autoTechnicalTimeout"
                                (toggled)="patch({ autoTechnicalTimeout: $event })"
                              />
                            </div>
                          </div>
                        }
                        <div class="og-rules-pair-part">
                          <div class="og-card-head">
                            <og-icon class="og-card-head-icon" name="star" [size]="20" />
                            <div class="og-card-head-text">
                              <div class="og-card-kicker">Ranking NexaGO</div>
                              <h2 class="og-card-title">Pontuação</h2>
                            </div>
                          </div>
                          <div class="og-step-toggles">
                            <og-toggle-row title="Vale pontos no ranking" desc="Resultados contam para o ranking oficial. Categorias com menos de 10 duplas pagas não pontuam (desafio)." [on]="draft().rankingEnabled" (toggled)="patch({ rankingEnabled: $event })" />
                          </div>
                        </div>
                      </section>
                    </div>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo de premiação">
                    <og-premiacao-resumo [summary]="prizeSummaryView()" [ctaLabel]="asideCtaLabel()" [ctaDisabled]="saving()" (cta)="onCta()" />
                  </aside>
                </div>
              }
              @case ('review') {
                <div class="og-step-split">
                  <div class="og-step-split-main">
                    @if (publishBlock(); as msg) {
                      <div class="og-banner">{{ msg }}</div>
                    }
                    <section class="og-card og-review-checklist" aria-labelledby="og-review-checklist-title">
                      <header class="og-review-checklist-head">
                        <div class="og-review-checklist-head-text">
                          <div class="og-step-aside-kicker">Checklist do torneio</div>
                          <h2 id="og-review-checklist-title" class="og-card-title">{{ reviewView().title }}</h2>
                        </div>
                        <span class="og-review-steps-badge" [class.done]="reviewView().stepsDone === reviewView().stepsTotal">
                          {{ reviewView().stepsDone }} de {{ reviewView().stepsTotal }} etapas completas
                        </span>
                      </header>
                      <div class="og-review-rows">
                        <og-review-row label="Esporte & formato" [value]="reviewSport()" (edit)="goToStep(1)" />
                        <og-review-row label="Local & datas" [value]="reviewLocation()" (edit)="goToStep(2)" />
                        <og-review-row label="Categorias" [value]="reviewCategories()" (edit)="goToStep(3)" />
                        <og-review-row label="Inscrições" [value]="reviewRegistration()" (edit)="goToStep(4)" />
                        <og-review-row label="Premiação" [value]="reviewPrizes()" [tone]="draft().cashPrizesEnabled ? 'win' : null" (edit)="goToStep(5)" />
                        <og-review-row label="Uniforme" [value]="reviewUniform()" (edit)="goToStep(5)" />
                        @if (autoTechnicalTimeoutOffered()) {
                          <og-review-row label="Tempo técnico" [value]="draft().autoTechnicalTimeout ? 'Automático no 21º ponto' : 'Só quando a dupla pede'" (edit)="goToStep(5)" />
                        }
                        <og-review-row label="Ranking" [value]="draft().rankingEnabled ? 'Vale pontos · tabela padrão nexaGO' : 'Não vale pontos no ranking'" (edit)="goToStep(5)" />
                      </div>
                    </section>
                    <section class="og-card og-review-visibility" aria-labelledby="og-review-visibility-title">
                      <header class="og-card-head">
                        <og-icon class="og-card-head-icon" name="eye" [size]="20" />
                        <div class="og-card-head-text">
                          <h2 id="og-review-visibility-title" class="og-card-title">Visibilidade</h2>
                        </div>
                      </header>
                      <div class="og-review-visibility-options" role="radiogroup" aria-labelledby="og-review-visibility-title">
                        @for (opt of visibilityOptions; track opt.value) {
                          <button
                            type="button"
                            role="radio"
                            class="og-radio-row"
                            [class.selected]="draft().visibility === opt.value"
                            [attr.aria-checked]="draft().visibility === opt.value"
                            (click)="patch({ visibility: opt.value })"
                          >
                            <span class="og-radio-dot">
                              @if (draft().visibility === opt.value) {
                                <span></span>
                              }
                            </span>
                            <span class="og-radio-body">
                              <span class="og-radio-title">{{ opt.title }}</span>
                              <span class="og-radio-desc">{{ opt.desc }}</span>
                            </span>
                          </button>
                        }
                      </div>
                      <div class="og-step-toggles">
                        <og-toggle-row
                          title="Mostrar equipes inscritas"
                          [desc]="enrolledDesc()"
                          [on]="draft().enrolledTeamsVisible"
                          (toggled)="patch({ enrolledTeamsVisible: $event })"
                        />
                      </div>
                    </section>
                  </div>
                  <aside class="og-step-split-aside" aria-label="Resumo da publicação">
                    <og-revisao-resumo [summary]="reviewView()" [ctaLabel]="ctaLabel()" [ctaDisabled]="saving()" (cta)="onCta()" (saveDraft)="saveDraft()" />
                  </aside>
                </div>
              }
            }
          }
        }
        }
      </og-wizard-shell>
    }

    @if (removeCatPending(); as id) {
      <og-confirm-dialog
        title="Remover categoria?"
        [message]="
          'A categoria ' +
          categoryNameOf(id) +
          ' sai do rascunho com tudo que foi configurado nela — formato, vagas e valor.'
        "
        confirmLabel="Remover"
        [destructive]="true"
        (confirmed)="confirmRemoveCategory(id)"
        (cancelled)="removeCatPending.set(null)"
      />
    }
  `,
  styles: `
    .og-cat-format-grid .og-radio-row:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }
    .og-kob-dispute {
      display: flex;
      align-items: center;
      gap: 12px;
    }
    .og-kob-dispute-icon {
      flex: none;
      display: grid;
      place-items: center;
      width: 40px;
      height: 40px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-2);
      color: var(--nx-text);
    }
    .og-kob-dispute-title {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 14px;
      color: var(--nx-text);
    }
    .og-kob-dispute p {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.4;
      color: var(--nx-text-mute);
    }
    .og-kob-spots {
      background: var(--nx-bg);
      font-family: var(--nx-font-mono);
      font-weight: 600;
      font-size: 15px;
      font-variant-numeric: tabular-nums;
    }
    .og-premio-place-row {
      display: flex;
      align-items: center;
      gap: 14px;
      padding: 12px 0;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-premio-place-row:last-of-type {
      border-bottom: none;
    }
    .og-premio-place-badge {
      width: 34px;
      height: 34px;
      border-radius: 9px;
      flex: none;
      color: #0a0a0a;
      display: grid;
      place-items: center;
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 13px;
    }
    .og-premio-place-label {
      flex: 1;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-premio-mini {
      display: flex;
      align-items: center;
      gap: 14px;
      padding: 12px 16px;
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
    }
    .og-premio-mini .name {
      flex: 1;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13.5px;
      color: var(--nx-text);
    }
    .og-premio-mini .total {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-wizard-error {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-live);
      margin: 10px 0 0;
    }
    .og-wizard-hint {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
      margin: 8px 0 0;
    }
    .og-brl-input {
      gap: 8px;
    }
    .og-brl-prefix {
      flex: none;
      font-family: var(--nx-font-mono);
      font-size: 13px;
      color: var(--nx-text-dim);
    }
    .og-brl-input input {
      flex: 1;
      min-width: 0;
      border: none;
      outline: none;
      background: transparent;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      color: var(--nx-text);
    }
    .og-brl-input input:disabled {
      opacity: 0.55;
      cursor: not-allowed;
    }
  `,
})
export class CriarTorneioComponent {
  private readonly auth = inject(AuthService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  protected readonly brLocations = inject(BrLocationsService);
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  protected readonly draft = signal<TournamentCreateDraft>(emptyTournamentDraft());
  /** Regras padrão do organizador (`/painel/config`), carregadas uma vez na criação. Só as
   *  de categoria sobrevivem depois disso — as de torneio já foram aplicadas no rascunho. */
  private organizerDefaults: OrganizerEventDefaults = DEFAULT_ORGANIZER_EVENT_DEFAULTS;
  protected readonly step = signal<TournamentCreateStep>('identity');
  /** Passo mais avançado já alcançado (1-based) — limita o clique direto na criação. */
  private readonly maxStepReached = signal(1);
  /** A tela abriu por `?editar=` e o doc carregou — libera o stepper inteiro. */
  private readonly editEntry = signal(false);
  protected readonly subView = signal<SubView>(null);
  protected readonly saving = signal(false);
  /** Carga do doc no modo edição (`?editar=`) — sem isso o form pisca vazio até popular. */
  protected readonly editLoading = signal(false);
  /** Carga das regras padrão na criação — segura o primeiro passo pra o organizador não digitar
   *  em cima de um campo que está prestes a ser preenchido. */
  protected readonly defaultsLoading = signal(false);
  protected readonly publishedId = signal<string | null>(null);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  private existingListingStatus: string | null = null;

  /** Capa escolhida localmente (ainda não enviada) + URL de preview (object URL do arquivo,
   *  ou a `coverImageUrl` já salva no doc em modo edição). */
  protected readonly holdOptions = REGISTRATION_HOLD_OPTIONS;
  /** "Pix e cartão" (padrão), "Só Pix", "Só cartão" — `onlinePaymentMethods` do torneio. */
  protected readonly onlinePaymentOptions = ONLINE_PAYMENT_OPTIONS.map((o) => o.label);
  protected readonly onlinePaymentActive = computed(() => onlinePaymentLabel(this.draft().onlinePaymentMethods));
  protected readonly onlinePaymentMethodsForLabel = onlinePaymentMethodsForLabel;
  protected readonly maxCoverMb = 5;
  protected readonly coverFile = signal<File | null>(null);
  private coverObjectUrl: string | null = null;
  protected readonly coverPreviewUrl = computed(() => {
    const file = this.coverFile();
    if (file) return this.coverObjectUrl;
    return this.draft().coverImageUrl;
  });

  /** Categoria em edição no builder (cópia de trabalho). */
  protected readonly cat = signal<TournamentCategoryDraft>(emptyCategoryDraft('tmp'));
  protected readonly catPriceInput = signal('0,00');
  protected readonly premioCategoryId = signal<string | null>(null);

  private readonly queryParams = toSignal(this.route.queryParamMap);

  // Rótulos / opções
  protected readonly sportLabel = SPORT_LABEL;
  protected readonly genderLabel = GENDER_LABEL;
  protected readonly ageBandLabel = AGE_BAND_LABEL;
  protected readonly skillLabel = SKILL_LEVEL_LABEL;
  protected readonly bestOfLabel = BEST_OF_LABEL;
  /** "Classificação para o mata-mata" do grupos + mata-mata: por grupo ou as K
   *  melhores campanhas da classificação geral (`overallQualifiers`). */
  protected readonly qualifyModePerGroup = QUALIFY_MODE_PER_GROUP;
  protected readonly qualifyModeOverall = QUALIFY_MODE_OVERALL;
  protected readonly qualifyModes = [QUALIFY_MODE_PER_GROUP, QUALIFY_MODE_OVERALL, QUALIFY_MODE_EXTRA];
  /** Modo "N por grupo + os melhores X-ésimos" escolhido sem combinação que
   *  feche para as vagas atuais (`extraQualifiers` fica 0): só segura o chip
   *  ativo e o aviso. Volta a `false` a cada categoria aberta. */
  private readonly catExtraModeWanted = signal(false);

  protected readonly catQualifyMode = computed<'per_group' | 'overall' | 'extra'>(() => {
    const c = this.cat();
    if (c.overallQualifiers > 0) return 'overall';
    return c.extraQualifiers > 0 || this.catExtraModeWanted() ? 'extra' : 'per_group';
  });

  protected readonly catQualifyModeLabel = computed(() => {
    const mode = this.catQualifyMode();
    return mode === 'overall' ? QUALIFY_MODE_OVERALL : mode === 'extra' ? QUALIFY_MODE_EXTRA : QUALIFY_MODE_PER_GROUP;
  });

  /** Combinações que fecham a chave com a CAPACIDADE da categoria, nos grupos
   *  que o sorteio monta (`groupCapacities` no servidor: ⌈vagas ÷ por grupo⌉).
   *  Com as duplas confirmadas o servidor confere de novo. */
  protected readonly catExtraOptions = computed<ExtraQualifiersChoice[]>(() => {
    const c = this.cat();
    const groups = Math.max(1, Math.ceil(c.spots / Math.max(2, c.teamsPerGroup)));
    return extraQualifierOptions(c.spots, groups);
  });

  protected readonly catExtraOptionLabels = computed(() =>
    this.catExtraOptions().map((o) => extraQualifiersLabel(o.qualifiersPerGroup, o.extraQualifiers)),
  );

  protected readonly catExtraActiveLabel = computed(() => {
    const c = this.cat();
    return c.extraQualifiers > 0 ? extraQualifiersLabel(c.qualifiersPerGroup, c.extraQualifiers) : '';
  });

  protected readonly catExtraHint = computed(() => {
    const c = this.cat();
    const options = this.catExtraOptions();
    if (options.length === 0) {
      return `Com ${c.spots} vagas em grupos de ${c.teamsPerGroup}, nenhuma combinação fecha o mata-mata sem folgas (4, 8, 16 ou 32 classificados): ajuste as vagas ou o tamanho dos grupos.`;
    }
    if (c.extraQualifiers === 0) return 'Escolha quantos passam por grupo e quantas vagas extras.';
    const note = extraQualifiersNote(c.qualifiersPerGroup, c.extraQualifiers);
    const fits = options.some((o) => o.qualifiersPerGroup === c.qualifiersPerGroup && o.extraQualifiers === c.extraQualifiers);
    if (!fits) return `${note} Essa combinação não fecha o mata-mata com ${c.spots} vagas em grupos de ${c.teamsPerGroup}: escolha outra.`;
    return `${note} Conferido de novo com as duplas confirmadas no sorteio.`;
  });
  protected readonly overallOptions = OVERALL_QUALIFIER_OPTIONS.map(String);
  protected readonly overallNote = overallQualifiersNote;
  protected readonly overallLabel = overallQualifiersLabel;
  protected readonly bracketLabel = BRACKET_SYSTEM_LABEL;
  protected readonly bracketShortLabel = BRACKET_SYSTEM_SHORT_LABEL;
  protected readonly bracketDesc = BRACKET_SYSTEM_DESCRIPTION;
  /** Tempo técnico automático no 21º ponto: só vôlei de praia. */
  protected readonly autoTechnicalTimeoutOffered = computed(() => autoTechnicalTimeoutAvailable(this.draft()));
  /** KOTC só aparece em vôlei de praia (`bracketSystemsForSport`). */
  protected readonly bracketOptions = computed<TournamentBracketSystem[]>(() => {
    const options = bracketSystemsForSport(this.draft().sport);
    // Esporte que esta versão não conhece cai em vôlei de praia só na tela: lá o formato não existe.
    return scoringSportOf(this.draft()) ? options : options.filter((bs) => bs !== 'kingOfBeach');
  });
  protected readonly sportOptions = Object.values(SPORT_LABEL);
  protected readonly genderOptions = Object.values(GENDER_LABEL);
  protected readonly ageBandOptions = Object.values(AGE_BAND_LABEL);
  protected readonly disputeLabel = DISPUTE_LABEL;
  /** Categorias que já existiam no torneio publicado: o tipo de disputa delas não muda (trocar
   *  o tamanho da equipe com inscrições prenderia reservas ou anexaria parceiro a individual). */
  private readonly publishedCategoryIds = signal<ReadonlySet<string>>(new Set());
  protected readonly catDisputeLocked = computed(() => this.publishedCategoryIds().has(this.cat().id));
  /** Formato gravado no banco de cada categoria do torneio, rascunho ou publicado. É o que o
   *  servidor compara para desfazer a troca de formato do Rei/Rainha da Praia; por isso não serve
   *  `publishedCategoryIds`, que só enxerga torneio publicado. */
  private readonly savedBracketSystems = signal<ReadonlyMap<string, TournamentBracketSystem>>(new Map());
  protected readonly catIsKob = computed(() => this.cat().bracketSystem === 'kingOfBeach');
  /** Torneio só de Rei/Rainha da Praia: a inscrição é de uma pessoa, e os textos de dupla saem. */
  protected readonly isAllKob = computed(() => {
    const categories = this.draft().categories;
    return categories.length > 0 && categories.every((c) => c.bracketSystem === 'kingOfBeach');
  });
  protected readonly holdDesc = computed(
    () => `Sem pagamento no prazo, a vaga volta pro público. ${this.isAllKob() ? 'O relógio começa na inscrição.' : 'O relógio começa quando a dupla fecha — convite pendente não conta.'}`,
  );
  protected readonly enrolledDesc = computed(
    () =>
      `O atleta vê quem já confirmou vaga, ${this.isAllKob() ? 'atleta por atleta' : 'dupla por dupla'}. Desligado, a lista some do app e do portal — a contagem de inscritos continua aparecendo.`,
  );
  /** Categorias com chave publicada no torneio em edição: remover deixaria jogos e inscrições órfãos. */
  protected readonly bracketCategoryIds = signal<ReadonlySet<string>>(new Set());
  protected readonly hasBracketCategory = computed(() => this.draft().categories.some((c) => this.bracketCategoryIds().has(c.id)));
  protected readonly catKobBlocked = computed(
    () => this.subView() === 'categoria' && this.catIsKob() && kobConfigError(this.cat().kob) !== null,
  );
  protected readonly catKobSpots = computed(() => kobSpotsLabel(this.cat()));
  protected readonly catSavedBracketIsKob = computed(() => this.catSavedBracket() === 'kingOfBeach');
  protected readonly kobFormatNote = KOB_FORMAT_NOTE;
  private readonly catSavedBracket = computed(() => this.savedBracketSystems().get(this.cat().id));
  /** Tipos de disputa do esporte (`allowedTeamSizes` do catálogo) — individual só onde existe. */
  protected readonly disputeOptions = computed(() =>
    this.catDisputeLocked()
      ? [DISPUTE_LABEL[this.cat().dispute]]
      : disputeOptionsForSport(this.draft().sport).map((d) => DISPUTE_LABEL[d]),
  );
  protected readonly catGroupUnitLabel = computed(() => {
    const unit = categoryUnitLabel(this.cat());
    return unit.charAt(0).toUpperCase() + unit.slice(1);
  });
  protected readonly suggestCategoryName = suggestCategoryName;
  protected readonly tagsOf = categoryTags;
  protected readonly effectivePriceOf = categoryEffectivePriceCents;
  protected readonly hasCustomPrice = categoryHasCustomPrice;

  // ── Lista do passo de categorias ──
  protected readonly genderFilterLabel = GENDER_FILTER_LABEL;
  /** Pílula escolhida; o filtro efetivo volta pra "Todas" se o gênero sumir da lista. */
  protected readonly genderFilter = signal<CategoryGenderFilter | 'all'>('all');
  protected readonly genderFilters = computed(() => categoryGenderFilters(this.draft().categories));
  protected readonly activeGenderFilter = computed(() => {
    const f = this.genderFilter();
    return f !== 'all' && this.genderFilters().includes(f) ? f : 'all';
  });
  protected readonly visibleCategories = computed(() => {
    const f = this.activeGenderFilter();
    const cats = this.draft().categories;
    return f === 'all' ? cats : cats.filter((c) => categoryGenderFilter(c) === f);
  });
  protected readonly catPanorama = computed(() => categoriesPanorama(this.draft()));
  protected readonly unitOf = categoryUnitLabel;

  // ── Categoria de equipe (trio/quarteto/quinteto) ──
  protected readonly catIsTeam = computed(() => isTeamDispute(this.cat().dispute));
  protected readonly catTeamSize = computed(() => categoryTeamSize(this.cat()));
  protected readonly catUnit = computed(() => categoryUnitLabel(this.cat()));
  protected readonly catUnitSingular = computed(() => categoryUnitSingular(this.cat()));
  /** Gênero da categoria: equipe ganha a opção "Livre" (sem restrição). */
  protected readonly catGenderOptions = computed(() =>
    this.catIsTeam() ? [...Object.values(GENDER_LABEL), 'Livre'] : Object.values(GENDER_LABEL),
  );
  protected readonly catGenderActive = computed(() =>
    this.catIsTeam() && this.cat().genderFree ? 'Livre' : GENDER_LABEL[this.cat().gender],
  );
  protected readonly catGenderDisabled = computed(() => (this.catIsKob() ? [GENDER_LABEL.mixed] : []));
  protected readonly qualifyEligible = computed(() => QUALIFY_ELIGIBLE_SYSTEMS.includes(this.cat().bracketSystem));
  protected readonly catEffectivePriceCents = computed(() =>
    this.cat().useDefaultPrice ? this.draft().defaultPriceCents : this.cat().priceCents,
  );
  /** Salvar a categoria fica bloqueado enquanto o qualify dela tem problema. */
  protected readonly catQualifyBlocked = computed(
    () =>
      this.subView() === 'categoria' &&
      (qualifyDraftError(this.cat()) !== null || this.catQualifyStartError() !== null),
  );
  protected readonly catQualifyStartError = computed(() => qualifyStartError(this.cat().qualify, this.draft()));
  /** O qualify desta categoria já tem inscritos/chave: não pode sair trocando o formato. */
  protected readonly catQualifyProtected = computed(() => {
    const q = this.cat().qualify;
    return !!q && this.draft().protectedQualifyCategoryIds.includes(q.categoryId);
  });
  protected bracketBlocked(bs: TournamentBracketSystem): boolean {
    return this.catQualifyProtected() && !QUALIFY_ELIGIBLE_SYSTEMS.includes(bs);
  }
  /** Formato "em breve" aparece, mas só fica marcado se a categoria já vinha nele (legado). */
  protected bracketSelectable(bs: TournamentBracketSystem): boolean {
    if (this.cat().bracketSystem === bs) return true;
    if (isBracketSwitchLocked(this.catSavedBracket(), bs)) return false;
    return SUPPORTED_BRACKET_SYSTEMS.includes(bs) && !this.bracketBlocked(bs);
  }
  /** Motivo curto ao lado do formato que não dá para escolher. */
  protected bracketHint(bs: TournamentBracketSystem): string {
    if (!SUPPORTED_BRACKET_SYSTEMS.includes(bs)) return 'em breve';
    return bs === 'kingOfBeach' && isBracketSwitchLocked(this.catSavedBracket(), bs) ? 'só em categoria nova' : '';
  }
  protected selectBracket(bs: TournamentBracketSystem): void {
    if (!this.bracketSelectable(bs)) return;
    this.cat.update((c) => selectBracketSystem(c, bs));
  }

  protected setCatKob(patch: Partial<KobDraftConfig>): void {
    this.cat.update((c) => withKobConfig(c, patch));
  }

  private rememberSavedBrackets(categories: readonly TournamentCategoryDraft[]): void {
    this.savedBracketSystems.set(new Map(categories.map((c) => [c.id, c.bracketSystem])));
  }

  protected readonly catPricePerAthlete = computed(() => {
    const c = this.cat();
    const cents = c.useDefaultPrice ? this.draft().defaultPriceCents : c.priceCents;
    return Math.round(cents / categoryTeamSize(c));
  });

  protected readonly levelChipOptions = [...CATEGORY_LEVEL_PRESETS.map((p) => p.label), LEVEL_UP_TO_CHIP_LABEL];
  protected readonly upToLevelOptions = SKILL_LEVEL_LADDER.map((level) => SKILL_LEVEL_LABEL[level]);
  protected readonly upToLevelHint = upToLevelHint;

  /** "Até um nível" escolhido nesta edição; `null` = deriva da faixa gravada. Sem isso,
   *  escolher Iniciante 2 ou Open na escada faria o chip pular para Iniciante/Livre no
   *  meio da edição — as faixas 0–1 e 0–6 são esses presets. */
  private readonly levelUpToChoice = signal<boolean | null>(null);

  protected readonly levelUpToActive = computed(
    () => this.levelUpToChoice() ?? categoryUpToLevel(this.cat()) !== null,
  );

  protected readonly levelChipActive = computed(() =>
    this.levelUpToActive() ? LEVEL_UP_TO_CHIP_LABEL : (this.activeLevelPreset() ?? ''),
  );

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

  protected readonly stepLabels = STEP_LABELS;

  protected readonly stepNumber = computed(() => TOURNAMENT_CREATE_STEPS.indexOf(this.step()) + 1);

  /** Editando um torneio existente todos os passos já têm conteúdo, então liberam de cara.
   *  Criando do zero, só até onde o organizador já chegou — e nas subviews (categoria/premiação)
   *  o stepper trava, porque ali o cabeçalho descreve a subview, não o passo. */
  protected readonly unlockedUpTo = computed(() => {
    if (this.subView() !== null) return 0;
    return this.editEntry() ? TOURNAMENT_CREATE_STEPS.length : this.maxStepReached();
  });

  protected readonly isEdit = computed(() => this.draft().tournamentId != null);

  /** Editando torneio que já saiu do rascunho: o CTA final salva e preserva o status. */
  private isPublishedEdit(): boolean {
    const status = this.existingListingStatus?.toLowerCase();
    return this.isEdit() && !!status && !['draft', 'rascunho'].includes(status);
  }

  protected readonly flow = computed(() => {
    if (this.subView() === 'categoria') return 'Categoria';
    if (this.subView() === 'premio') return 'Premiação';
    return this.isEdit() ? 'Editar torneio' : 'Criar torneio';
  });

  protected readonly title = computed(() => {
    if (this.subView() === 'categoria') return 'Builder de categoria';
    if (this.subView() === 'premio') return `Premiação · ${this.premioCategoryName()}`;
    return STEP_TITLE[this.step()];
  });

  protected readonly subtitle = computed(() => {
    if (this.subView() === 'categoria') return 'Configuração avançada — gênero, faixa, vagas e formato próprio.';
    if (this.subView() === 'premio') return 'Distribuição por colocação para esta categoria.';
    return STEP_SUBTITLE[this.step()];
  });

  protected readonly ctaLabel = computed(() => {
    if (this.subView() === 'categoria') return 'Salvar categoria';
    if (this.subView() === 'premio') return 'Salvar premiação';
    if (this.step() === 'categories') {
      const n = this.draft().categories.length;
      return n > 0 ? `Continuar · ${n} categoria${n > 1 ? 's' : ''}` : 'Continuar';
    }
    if (this.step() === 'review') {
      if (this.isPublishedEdit()) return 'Salvar alterações';
      return 'Publicar torneio';
    }
    return 'Continuar';
  });

  /** CTA da coluna fixa dos passos: nomeia o passo seguinte ("Continuar para Local"). */
  protected readonly asideCtaLabel = computed(() => {
    const next = TOURNAMENT_CREATE_STEPS[TOURNAMENT_CREATE_STEPS.indexOf(this.step()) + 1];
    return next ? `Continuar para ${STEP_LABEL[next]}` : this.ctaLabel();
  });
  protected readonly descriptionMax = TOURNAMENT_DESCRIPTION_MAX;
  protected readonly identityPreview = computed(() => buildIdentityPreview(this.draft(), this.coverPreviewUrl(), this.reviewSport()));
  protected readonly locSummary = computed(() => locationSummary(this.draft()));
  protected readonly regSummary = computed(() => registrationSummary(this.draft()));
  protected readonly prizeSummaryView = computed(() => prizeSummary(this.draft()));
  protected readonly reviewView = computed(() => reviewSummary(this.draft(), this.coverPreviewUrl(), this.isPublishedEdit()));
  protected readonly visibilityOptions = VISIBILITY_OPTIONS;

  protected readonly windowError = computed(() => registrationWindowError(this.draft()));
  protected readonly categoryStartError = categoryStartError;
  protected readonly catStartWindow = computed(() => categoryStartWindow(this.draft()));
  protected readonly catStartError = computed(() => categoryStartError(this.cat(), this.draft()));
  protected readonly catStartHint = computed(() => {
    const win = this.catStartWindow();
    if (!win) return '';
    const range = sameDay(win.min, win.max) ? `em ${CAT_START_DAY.format(win.min)}` : `entre ${CAT_START_DAY.format(win.min)} e ${CAT_START_DAY.format(win.max)}`;
    return this.cat().startsAt
      ? `Os atletas veem esse horário na página do torneio. Precisa cair ${range}.`
      : `Sem horário, a categoria segue a agenda geral do torneio. Se definir, precisa cair ${range}.`;
  });

  protected startLabelOf(c: TournamentCategoryDraft): string {
    return c.startsAt ? CAT_START_LABEL.format(c.startsAt).replace(',', '') : '';
  }
  protected readonly publishBlock = computed(() => publishBlockReasonForUnsupportedBrackets(this.draft()) || null);
  protected readonly totalPrize = computed(() => totalPrizeCents(this.draft()));

  constructor() {
    void this.loadOrganizerDefaults();
    effect(() => {
      const editId = this.queryParams()?.get('editar');
      if (!editId || this.draft().tournamentId === editId) return;
      void this.loadForEdit(editId);
    });
  }

  /** Preenche o rascunho NOVO com as regras padrão do organizador (`/painel/config`).
   *
   *  Nunca roda no modo edição: aplicar defaults sobre um torneio já carregado sobrescreveria
   *  dados reais. Daí as duas guardas — `?editar=` na rota antes de começar, e de novo depois do
   *  await, porque a query param pode chegar durante a leitura. `fetchOrganizerSettings` não
   *  lança: sem configuração (ou sem rede) segue com os defaults de fábrica, que são exatamente
   *  os que o wizard usava antes desta tela existir. */
  private async loadOrganizerDefaults(): Promise<void> {
    if (this.route.snapshot.queryParamMap.get('editar')) return;
    const uid = this.auth.user()?.uid;
    if (!uid) return;

    this.defaultsLoading.set(true);
    try {
      const settings = await fetchOrganizerSettings(uid);
      this.organizerDefaults = settings.defaults;
      if (this.draft().tournamentId != null || this.route.snapshot.queryParamMap.get('editar')) return;
      this.draft.update((d) =>
        applyOrganizerPaymentDefaults(applyOrganizerDefaults(d, settings.defaults), settings.payments),
      );
    } finally {
      this.defaultsLoading.set(false);
    }
  }

  private async loadForEdit(id: string): Promise<void> {
    this.editLoading.set(true);
    try {
      const loaded = await loadTournamentDraft(id);
      if (!loaded) {
        this.feedback.set({ ok: false, message: 'Torneio não encontrado pra edição.' });
        return;
      }
      this.draft.set(loaded.draft);
      this.rememberSavedBrackets(loaded.draft.categories);
      this.existingListingStatus = loaded.existingListingStatus;
      this.bracketCategoryIds.set(new Set(loaded.bracketCategoryIds));
      const published = !!loaded.existingListingStatus && !['draft', 'rascunho'].includes(loaded.existingListingStatus.toLowerCase());
      this.publishedCategoryIds.set(published ? new Set(loaded.draft.categories.map((c) => c.id)) : new Set());
      this.editEntry.set(true);
      this.applyDeepLink();
    } finally {
      this.editLoading.set(false);
    }
  }

  /** Entrada direta num passo (`?passo=`) e, opcionalmente, no builder de uma categoria
   *  (`?categoria=`). É por aqui que o "Editar" da tela de Equipes cai na categoria certa em
   *  vez de largar o organizador no primeiro passo do wizard. Só roda depois do doc carregado
   *  — `openCategoriaBuilder` precisa das categorias já no rascunho. */
  private applyDeepLink(): void {
    const params = this.route.snapshot.queryParamMap;
    const step = params.get('passo');
    if (step && (TOURNAMENT_CREATE_STEPS as readonly string[]).includes(step)) {
      this.step.set(step as TournamentCreateStep);
    }
    const catId = params.get('categoria');
    // Categoria removida (ou id inválido no link) abre o passo sem builder, em vez de um
    // formulário de categoria nova que o organizador não pediu.
    if (catId && this.draft().categories.some((c) => c.id === catId)) {
      this.openCategoriaBuilder(catId);
    }
  }

  // ── Helpers de template ──
  protected patch(partial: Partial<TournamentCreateDraft>): void {
    this.draft.update((d) => ({ ...d, ...partial }));
  }

  protected readonly citiesForState = computed(() => this.brLocations.citiesFor(this.draft().state));

  protected onStateChange(uf: string): void {
    this.patch({ state: uf, city: '' });
  }

  protected patchCat(partial: Partial<TournamentCategoryDraft>): void {
    this.cat.update((c) => ({ ...c, ...partial }));
  }

  protected onCatPriceInput(value: string): void {
    this.catPriceInput.set(value);
    this.patchCat({ priceCents: parseBRLInputToCents(value) });
  }

  protected onCatUseDefaultPrice(on: boolean): void {
    const priceCents = on ? this.draft().defaultPriceCents : this.cat().priceCents;
    this.catPriceInput.set(formatCentsInputValue(priceCents));
    this.patchCat({ useDefaultPrice: on, priceCents });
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
  protected datetimeVal = datetimeToInput;
  protected toDatetimeVal = inputToDatetime;

  protected setSport(label: string): void {
    const sport = (Object.keys(SPORT_LABEL) as TournamentSport[]).find((s) => SPORT_LABEL[s] === label);
    // O placar das categorias acompanha o esporte (o perfil antigo seria de outro tipo).
    // Sugestão intacta do esporte anterior também é refeita (esporte desconhecido não sugere nada).
    const previous = this.draft().sportRaw ? undefined : this.draft().sport;
    // Tipo de disputa que o novo esporte não aceita (ex.: individual fora do tênis) vira dupla.
    if (sport) {
      this.patch({
        sport,
        categories: withSportDisputes(withSportScoring(this.draft().categories, sport, previous), sport, this.publishedCategoryIds()),
      });
    }
  }

  /** O placar que a categoria em edição vai carimbar (explícito ou o do servidor sem perfil). */
  protected readonly catScoring = computed(() => {
    // Esporte desconhecido (`sportRaw`): sem bloco de placar — o servidor usa o padrão dele.
    const sport = scoringSportOf(this.draft());
    return sport ? categoryScoringView(this.cat(), sport) : null;
  });
  /** Só sets por pontos têm alvo para trocar por fase. */
  protected readonly catPointsScoring = computed(() => {
    const scoring = this.catScoring();
    return scoring?.kind === 'sets_points' ? scoring : null;
  });
  protected readonly decidingSetOptions = ['Super tie-break', 'Set completo'];
  protected readonly catNoAd = computed(() => {
    const sc = this.catScoring();
    return sc?.kind === 'sets_games' && sc.noAd;
  });

  // ── Resumo do construtor ──
  protected readonly catDisplayName = computed(() => this.cat().name.trim() || suggestCategoryName(this.cat()));
  protected readonly catSummaryTags = computed(() => categoryTags(this.cat()));
  protected readonly catStructure = computed<CategoryStructureSummary>(() => {
    const c = this.cat();
    return (
      categoryStructureSummary(c) ?? {
        title: `${c.spots} ${categoryUnitLabel(c)} · até ${c.kocMaxTeamsPerRound} por bateria`,
        detail: this.kocPlanTitle(),
      }
    );
  });
  protected readonly catSummarySpecs = computed<CategorySummarySpec[]>(() => {
    const c = this.cat();
    const unit = categoryUnitLabel(c);
    const price = this.catEffectivePriceCents();
    const start = this.startLabelOf(c);
    const specs: CategorySummarySpec[] = [
      {
        label: 'Início',
        value: start || 'Agenda geral do torneio',
        tone: this.catStartError() ? 'error' : start ? 'mono' : 'dim',
      },
      { label: 'Vagas', value: this.catIsKob() ? kobSpotsLabel(c) : `${c.spots} ${unit}${c.qualify ? ` + ${c.qualify.spots} via qualify` : ''}` },
      { label: this.catIsKob() ? 'Preço por atleta' : 'Inscrição', value: this.brl(price), tone: 'mono' },
      { label: 'Receita máx. estimada', value: this.brl(categoryMaxRevenueCents(c, price)), tone: 'win' },
      { label: 'Regras de set', value: categorySetRulesLabel(c, this.catScoring()) },
    ];
    if (this.catIsKob()) specs.push({ label: 'Ranking', value: 'Não pontua' });
    if (this.qualifyEligible()) {
      specs.push(
        c.qualify
          ? { label: 'Qualify', value: `${c.qualify.spots} vagas · até ${c.qualify.capacity} inscritos` }
          : { label: 'Qualify', value: 'Desativado', tone: 'dim' },
      );
    }
    return specs;
  });

  protected patchCatScoring(patch: CategoryScoringPatch): void {
    const sport = scoringSportOf(this.draft());
    if (sport) this.cat.update((c) => patchCategoryScoring(c, sport, patch));
  }

  protected bumpCatScoring(field: 'setTarget' | 'decidingSetTarget', delta: number): void {
    const sc = this.catScoring();
    if (!sc || sc.kind !== 'sets_points') return;
    // Alvo do set entre 5 e 50; o decisivo nunca passa do alvo do set.
    const next = field === 'setTarget' ? Math.min(Math.max(sc.setTarget + delta, 5), 50) : Math.min(Math.max(sc.decidingSetTarget + delta, 5), sc.setTarget);
    this.patchCatScoring({ [field]: next });
  }

  protected setCatDecidingSet(label: string): void {
    this.patchCatScoring({ decidingSet: label === this.decidingSetOptions[0] ? 'super_tiebreak' : 'full' });
  }

  protected setCatGender(label: string): void {
    if (label === 'Livre') {
      // Livre só existe em equipe: sem restrição, exibido como misto nos leitores legados.
      this.cat.update((c) => normalizeCategoryComposition({ ...c, gender: 'mixed', genderFree: true }));
      return;
    }
    const gender = (Object.keys(GENDER_LABEL) as CategoryGender[]).find((g) => GENDER_LABEL[g] === label);
    if (gender) this.cat.update((c) => withCategoryGender(c, gender));
  }

  protected setCatDispute(label: string): void {
    if (this.catDisputeLocked()) return;
    const dispute = (Object.keys(DISPUTE_LABEL) as CategoryDispute[]).find((d) => DISPUTE_LABEL[d] === label);
    if (!dispute) return;
    this.cat.update((c) => {
      // Voltando para dupla, "Livre" deixa de existir — cai em misto explícito.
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
    if (label === LEVEL_UP_TO_CHIP_LABEL) {
      // Mantém o teto atual; teto legado (fora da escada de 7) vira Open.
      const current = this.cat().skillLevel;
      const max = SKILL_LEVEL_LADDER.includes(current) ? current : 'open';
      this.levelUpToChoice.set(true);
      this.patchCat({ minSkillLevel: 'iniciante1', skillLevel: max });
      return;
    }
    const preset = CATEGORY_LEVEL_PRESETS.find((p) => p.label === label);
    if (!preset) return;
    this.levelUpToChoice.set(false);
    this.patchCat({ minSkillLevel: preset.min, skillLevel: preset.max });
  }

  protected setCatUpToLevel(label: string): void {
    const level = SKILL_LEVEL_LADDER.find((l) => SKILL_LEVEL_LABEL[l] === label);
    if (!level) return;
    // Fixa o modo: numa categoria reaberta ele vinha só da faixa, e Iniciante 2/Open
    // (faixas dos presets Iniciante/Livre) fariam a escada sumir no meio da edição.
    this.levelUpToChoice.set(true);
    this.patchCat({ minSkillLevel: 'iniciante1', skillLevel: level });
  }

  protected setCatBestOf(label: string): void {
    const bestOf = (Object.keys(BEST_OF_LABEL) as TournamentBestOf[]).find((b) => BEST_OF_LABEL[b] === label);
    if (bestOf) this.patchCat({ bestOf });
  }

  /** Ao ligar "Melhores campanhas" o total parte da metade das vagas; ligar de
   *  novo não desfaz o total já escolhido. "Por grupo + melhores colocados"
   *  parte da combinação com o mesmo N do stepper (senão a primeira que fecha);
   *  sair dele devolve ao stepper o N (Q − 1). */
  protected setCatQualifyMode(label: string): void {
    const c = this.cat();
    const current = this.catQualifyMode();
    const target = label === QUALIFY_MODE_OVERALL ? 'overall' : label === QUALIFY_MODE_EXTRA ? 'extra' : 'per_group';
    if (target === current) return;
    this.catExtraModeWanted.set(target === 'extra');
    // Saindo das vagas extras, `qualifiersPerGroup` (que era Q) volta a ser N.
    const perGroup = c.extraQualifiers > 0 ? Math.max(1, c.qualifiersPerGroup - 1) : c.qualifiersPerGroup;
    if (target === 'extra') {
      const options = this.catExtraOptions();
      const choice = options.find((o) => o.qualifiersPerGroup - 1 === perGroup) ?? options[0];
      this.patchCat({
        overallQualifiers: 0,
        qualifiersPerGroup: choice?.qualifiersPerGroup ?? perGroup,
        extraQualifiers: choice?.extraQualifiers ?? 0,
      });
      return;
    }
    this.patchCat({
      qualifiersPerGroup: perGroup,
      extraQualifiers: 0,
      overallQualifiers: target === 'overall' ? defaultOverallQualifiers(c.spots) : 0,
    });
  }

  protected setCatExtraChoice(label: string): void {
    const choice = this.catExtraOptions().find((o) => extraQualifiersLabel(o.qualifiersPerGroup, o.extraQualifiers) === label);
    if (choice) this.patchCat({ qualifiersPerGroup: choice.qualifiersPerGroup, extraQualifiers: choice.extraQualifiers });
  }

  /** Vagas ou tamanho de grupo mudaram: o X que fecha a chave muda junto.
   *  Mantém o mesmo Q se ainda houver combinação para ele, senão a primeira;
   *  sem nenhuma, deixa como está e o aviso diz por quê. */
  private refitCatExtraQualifiers(): void {
    const c = this.cat();
    if (c.extraQualifiers === 0) return;
    const options = this.catExtraOptions();
    if (options.some((o) => o.qualifiersPerGroup === c.qualifiersPerGroup && o.extraQualifiers === c.extraQualifiers)) return;
    const choice = options.find((o) => o.qualifiersPerGroup === c.qualifiersPerGroup) ?? options[0];
    if (choice) this.patchCat({ qualifiersPerGroup: choice.qualifiersPerGroup, extraQualifiers: choice.extraQualifiers });
  }

  protected setCatOverallQualifiers(label: string): void {
    const total = Number(label);
    if (OVERALL_QUALIFIER_OPTIONS.includes(total)) this.patchCat({ overallQualifiers: total });
  }

  protected bumpCatSpots(delta: number): void {
    // Dupla anda de 2 em 2 (comportamento histórico); individual e equipe de 1 em 1.
    const step = disputeSpotsStep(this.cat().dispute);
    this.patchCat({ spots: Math.min(Math.max(this.cat().spots + delta * step, 2), 64) });
    this.refitCatExtraQualifiers();
  }

  protected bumpCat(field: 'teamsPerGroup' | 'qualifiersPerGroup' | 'maxRegistrationsPerAthlete' | 'kocMaxTeamsPerRound', delta: number, min: number, max: number): void {
    this.patchCat({ [field]: Math.min(Math.max(this.cat()[field] + delta, min), max) } as Partial<TournamentCategoryDraft>);
    if (field === 'teamsPerGroup') this.refitCatExtraQualifiers();
  }

  // ── King of the Court ──────────────────────────────────────────────────────

  protected readonly kocMinTeams = KOC_MIN_TEAMS_PER_ROUND;
  protected readonly kocMaxTeams = KOC_MAX_TEAMS_PER_ROUND_HARD;
  protected readonly kocShallowSec = KOC_SHALLOW_ROUND_DURATION_SEC;

  /**
   * Plano estimado pela CAPACIDADE (`spots`), que é o que existe no wizard —
   * as duplas pagas só existem no dia da geração da chave, e lá a tela de
   * publicação (`kocProposePhasePlan` com o elenco real) refaz a conta e pode
   * chegar num plano diferente deste.
   */
  protected readonly kocPlan = computed(() => {
    const c = this.cat();
    return kocProposePhasePlan(c.spots, c.kocMaxTeamsPerRound, c.kocRoundDurationSec);
  });

  protected kocDurationLabel(): string {
    return `${Math.round(this.cat().kocRoundDurationSec / 60)} min`;
  }

  protected bumpKocDuration(delta: number): void {
    const step = 300;
    const next = this.cat().kocRoundDurationSec + delta * step;
    this.patchCat({
      kocRoundDurationSec: Math.min(KOC_MAX_ROUND_DURATION_SEC, Math.max(KOC_MIN_ROUND_DURATION_SEC, next)),
    });
  }

  protected kocPlanTitle(): string {
    const plan = this.kocPlan();
    if (plan.length === 0) return 'Configuração não fecha';
    const totals = kocPlanTotals(plan, 1);
    return `${totals.label} de quadra`;
  }

  protected kocPlanDesc(): string {
    const c = this.cat();
    const plan = this.kocPlan();
    if (c.spots < KOC_MIN_TEAMS_PER_ROUND) {
      return `King of the Court precisa de pelo menos ${KOC_MIN_TEAMS_PER_ROUND} duplas.`;
    }
    if (plan.length === 0) {
      return `Com ${c.spots} duplas, não dá para montar uma chave dentro do teto de ${c.kocMaxTeamsPerRound} por bateria. Aumente "Máximo por bateria".`;
    }
    const totals = kocPlanTotals(plan, 1);
    const sixFunnelHint = c.spots === 6 && c.kocMaxTeamsPerRound >= 6
      ? ' Com 6 vagas e teto 6, a proposta é 6→5→4→final (elimina 1 por fase).'
      : c.spots >= 6
        ? ' Com 6 duplas na chave, a tela de gerar chave deixa subir até 5 baterias.'
        : '';
    return `${c.spots} duplas · ${totals.rounds} rodadas em 1 quadra (estimativa pelas vagas) — a tela de gerar chave decide o plano final (baterias e classificadas) pelas inscritas de verdade.${sixFunnelHint}`;
  }

  protected bumpCourts(delta: number): void {
    this.patch({ courtsCount: Math.min(Math.max(this.draft().courtsCount + delta, 1), 20) });
  }

  protected setDefaultPrice(value: string): void {
    const cents = this.toCents(value);
    this.draft.update((d) => ({
      ...d,
      defaultPriceCents: cents,
      categories: d.categories.map((c) => (c.useDefaultPrice ? { ...c, priceCents: cents } : c)),
    }));
  }

  // ── Capa ──
  protected onCoverPicked(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0] ?? null;
    input.value = ''; // permite escolher o mesmo arquivo de novo
    if (!file) return;
    if (!/^image\/(jpeg|png|webp)$/.test(file.type)) {
      this.feedback.set({ ok: false, message: 'Formato inválido — use JPG, PNG ou WebP.' });
      return;
    }
    if (file.size > this.maxCoverMb * 1024 * 1024) {
      this.feedback.set({ ok: false, message: `Imagem muito grande — máximo ${this.maxCoverMb} MB.` });
      return;
    }
    if (this.coverObjectUrl) URL.revokeObjectURL(this.coverObjectUrl);
    this.coverObjectUrl = URL.createObjectURL(file);
    this.coverFile.set(file);
    this.feedback.set(null);
  }

  protected clearCover(): void {
    if (this.coverObjectUrl) {
      URL.revokeObjectURL(this.coverObjectUrl);
      this.coverObjectUrl = null;
    }
    this.coverFile.set(null);
    this.patch({ coverImageUrl: null });
  }

  // ── Categorias ──
  protected openCategoriaBuilder(id: string | null): void {
    // Cada categoria reabre pelo que está gravado — o modo "até" da anterior não vaza.
    this.levelUpToChoice.set(null);
    this.catExtraModeWanted.set(false);
    const existing = id ? this.draft().categories.find((c) => c.id === id) : null;
    // Categoria existente abre como está; só a NOVA nasce com as regras padrão do organizador.
    this.cat.set(
      existing
        ? { ...existing }
        : applyOrganizerCategoryDefaults(
            { ...emptyCategoryDraft(`${Date.now()}`), priceCents: this.draft().defaultPriceCents },
            this.organizerDefaults,
            scoringSportOf(this.draft()) ?? undefined,
          ),
    );
    this.catPriceInput.set(formatCentsInputValue(this.cat().priceCents));
    this.subView.set('categoria');
  }

  /** Id da categoria aguardando confirmação de remoção; `null` = diálogo fechado. */
  protected readonly removeCatPending = signal<string | null>(null);

  protected removeCategory(id: string): void {
    if (this.bracketCategoryIds().has(id)) return;
    this.removeCatPending.set(id);
  }

  protected categoryNameOf(id: string): string {
    return this.draft().categories.find((c) => c.id === id)?.name || 'sem nome';
  }

  protected confirmRemoveCategory(id: string): void {
    this.draft.update((d) => ({ ...d, categories: d.categories.filter((c) => c.id !== id) }));
    this.removeCatPending.set(null);
  }

  /** Valida e grava a categoria do construtor no rascunho; `false` = ficou na tela (erro no banner). */
  private commitCategory(): boolean {
    if (this.catQualifyBlocked() || this.catKobBlocked()) return false;
    const startError = this.catStartError();
    if (startError) {
      this.feedback.set({ ok: false, message: startError });
      return false;
    }
    this.saveCategoryFromBuilder();
    return true;
  }

  /** "Salvar e criar outra": grava esta e reabre o construtor zerado, com as regras padrão. */
  protected saveCategoryAndNew(): void {
    this.feedback.set(null);
    if (this.commitCategory()) {
      const saved = this.catDisplayName();
      this.openCategoriaBuilder(null);
      this.feedback.set({ ok: true, message: `Categoria "${saved}" salva. Configure a próxima.` });
    }
    // O botão mora no rodapé da coluna fixa: volta ao topo pra mostrar o banner e o form novo.
    this.host.nativeElement.querySelector('.og-wizard-body')?.scrollTo({ top: 0 });
  }

  private saveCategoryFromBuilder(): void {
    const cat = this.cat();
    this.draft.update((d) => {
      const exists = d.categories.some((c) => c.id === cat.id);
      return { ...d, categories: exists ? d.categories.map((c) => (c.id === cat.id ? cat : c)) : [...d.categories, cat] };
    });
  }

  // ── Premiação ──
  protected categoryNames(): string[] {
    return this.draft().categories.map((c) => c.name.trim() || suggestCategoryName(c));
  }

  protected premioCat(): TournamentCategoryDraft | null {
    return this.draft().categories.find((c) => c.id === this.premioCategoryId()) ?? null;
  }

  protected premioCategoryName(): string {
    const c = this.premioCat();
    return c ? c.name.trim() || suggestCategoryName(c) : '';
  }

  protected premioTotalReais(): number {
    const c = this.premioCat();
    return c ? c.prizes.reduce((sum, p) => sum + p.valueCents, 0) / 100 : 0;
  }

  protected prizeTotalOf(c: TournamentCategoryDraft): number {
    return categoryPrizeCents(c);
  }

  protected premioColor(index: number): string {
    return ['#FF6A1A', '#D7D7D7', '#CD7F32'][index] ?? '#555';
  }

  protected openPremioEditor(categoryId: string): void {
    this.premioCategoryId.set(categoryId);
    const c = this.draft().categories.find((x) => x.id === categoryId);
    if (c && c.prizes.length === 0) this.updateCategory(categoryId, { prizes: defaultCategoryPrizes(100000) });
    this.subView.set('premio');
  }

  protected setPremioCategory(label: string): void {
    const c = this.draft().categories.find((x) => (x.name.trim() || suggestCategoryName(x)) === label);
    if (c) this.openPremioEditor(c.id);
  }

  protected setPremioTotal(value: string): void {
    const cents = this.toCents(value);
    const id = this.premioCategoryId();
    if (id) this.updateCategory(id, { prizes: defaultCategoryPrizes(cents) });
  }

  protected setPremioValue(index: number, value: string): void {
    const id = this.premioCategoryId();
    const c = this.premioCat();
    if (!id || !c) return;
    const cents = this.toCents(value);
    this.updateCategory(id, { prizes: c.prizes.map((p, i) => (i === index ? { ...p, valueCents: cents } : p)) });
  }

  protected applyPremioToAll(): void {
    const c = this.premioCat();
    if (!c) return;
    const prizes = c.prizes;
    this.draft.update((d) => ({ ...d, categories: d.categories.map((x) => ({ ...x, prizes: prizes.map((p) => ({ ...p })) })) }));
    this.feedback.set({ ok: true, message: 'Premiação aplicada a todas as categorias.' });
  }

  private updateCategory(id: string, partial: Partial<TournamentCategoryDraft>): void {
    this.draft.update((d) => ({ ...d, categories: d.categories.map((c) => (c.id === id ? { ...c, ...partial } : c)) }));
  }

  // ── Navegação / persistência ──
  protected onCta(): void {
    this.feedback.set(null);
    if (this.subView() === 'categoria') {
      if (this.commitCategory()) this.subView.set(null);
      return;
    }
    if (this.subView() === 'premio') {
      this.subView.set(null);
      return;
    }
    const current = this.step();
    if (current === 'review') {
      void this.publish();
      return;
    }
    if (!canContinueFromStep(this.draft(), current)) {
      this.feedback.set({ ok: false, message: this.stepBlockMessage(current) });
      return;
    }
    const idx = TOURNAMENT_CREATE_STEPS.indexOf(current);
    this.step.set(TOURNAMENT_CREATE_STEPS[idx + 1]!);
    this.maxStepReached.update((m) => Math.max(m, idx + 2));
  }

  /** Pulo direto pelo stepper. Não revalida: os passos liberados ou já passaram por
   *  `canContinueFromStep` (criação) ou vêm de um torneio existente (edição). */
  protected goToStep(n: number): void {
    const target = TOURNAMENT_CREATE_STEPS[n - 1];
    if (!target || target === this.step()) return;
    this.feedback.set(null);
    this.step.set(target);
  }

  protected onBack(): void {
    this.feedback.set(null);
    if (this.subView()) {
      this.subView.set(null);
      return;
    }
    const idx = TOURNAMENT_CREATE_STEPS.indexOf(this.step());
    if (idx > 0) this.step.set(TOURNAMENT_CREATE_STEPS[idx - 1]!);
  }

  private stepBlockMessage(step: TournamentCreateStep): string {
    switch (step) {
      case 'identity':
        return 'Dê um nome ao torneio pra continuar.';
      case 'location':
        return 'Preencha arena, cidade e as datas (fim não pode ser antes do início).';
      case 'categories': {
        const draft = this.draft();
        const offending = draft.categories.find((c) => categoryStartError(c, draft) != null);
        if (offending) {
          const label = offending.name.trim() || suggestCategoryName(offending);
          return `O início da categoria "${label}" está fora do período do torneio. Ajuste o horário dela ou as datas do torneio.`;
        }
        return 'Adicione ao menos uma categoria.';
      }
      case 'registration':
        return this.windowError() ?? 'Preencha a janela de inscrição (e os dados PIX, no modo direto).';
      case 'rules':
        return 'Com premiação em dinheiro ligada, toda categoria precisa ter valores definidos.';
      default:
        return 'Revise os passos anteriores.';
    }
  }

  protected async saveDraft(): Promise<void> {
    const uid = this.auth.user()?.uid;
    if (!uid || this.saving()) return;
    if (!this.draft().name.trim()) {
      this.feedback.set({ ok: false, message: 'Dê um nome ao torneio antes de salvar o rascunho.' });
      return;
    }
    if (!this.draft().startAt || !this.draft().endAt) {
      this.feedback.set({ ok: false, message: 'Preencha as datas de início e fim antes de salvar o rascunho.' });
      return;
    }
    this.saving.set(true);
    try {
      const draft = this.draft();
      const id = await publishTournamentDraft({
        draft,
        managerId: uid,
        publish: false,
        existingListingStatus: this.existingListingStatus,
        coverFile: this.coverFile(),
      });
      this.patch({ tournamentId: id });
      this.rememberSavedBrackets(draft.categories);
      this.afterCoverUploaded();
      this.feedback.set({ ok: true, message: 'Rascunho salvo — você pode continuar depois.' });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao salvar o rascunho.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Depois que a capa subiu junto com uma gravação, o arquivo local deixa de ser "pendente" —
   *  recarrega o preview a partir do doc não é necessário; só troca o estado local. */
  private afterCoverUploaded(): void {
    if (!this.coverFile()) return;
    this.patch({ coverImageUrl: this.coverObjectUrl });
    this.coverObjectUrl = null;
    this.coverFile.set(null);
  }

  private async publish(): Promise<void> {
    const uid = this.auth.user()?.uid;
    if (!uid || this.saving()) return;
    const draft = this.draft();
    if (!isValidForPublish(draft)) {
      this.feedback.set({ ok: false, message: this.publishBlock() ?? 'Revise os passos anteriores — há campos obrigatórios faltando.' });
      return;
    }
    this.saving.set(true);
    try {
      const isPublishedEdit = this.isPublishedEdit();
      const id = await publishTournamentDraft({
        draft,
        managerId: uid,
        // Edição de torneio já publicado preserva o status atual (publish=false + isUpdate);
        // rascunho/criação publica com 'open'.
        publish: !isPublishedEdit,
        existingListingStatus: this.existingListingStatus,
        coverFile: this.coverFile(),
      });
      this.rememberSavedBrackets(draft.categories);
      this.afterCoverUploaded();
      if (isPublishedEdit) {
        this.feedback.set({ ok: true, message: 'Alterações salvas.' });
        setTimeout(() => void this.router.navigate(['/painel/eventos', id]), 700);
      } else {
        this.publishedId.set(id);
      }
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao publicar o torneio.' });
    } finally {
      this.saving.set(false);
    }
  }

  // Resumos da revisão (espelham `review*Summary` do app)
  protected lockedSportLabel(raw: string): string {
    return sportLabel(raw) ?? raw;
  }

  protected reviewSport(): string {
    const raw = this.draft().sportRaw;
    return raw ? this.lockedSportLabel(raw) : SPORT_LABEL[this.draft().sport];
  }

  protected reviewLocation(): string {
    const d = this.draft();
    const dates = d.startAt ? `${reviewDay(d.startAt)} a ${reviewDay(d.endAt)}` : 'Data a confirmar';
    return `${d.locationName.trim()}, ${d.city.trim()} · ${dates} · ${d.courtsCount} quadras`;
  }

  protected reviewCategories(): string {
    return `${categoriesLabel(this.draft())} no total`;
  }

  protected reviewRegistration(): string {
    const d = this.draft();
    const period = `${reviewDayTime(d.registrationOpensAt)} → ${reviewDayTime(d.registrationClosesAt)}`;
    const payment = paymentSummaryLabel(d.paymentMode, d.onlinePaymentMethods);
    const waitlist = d.waitlistEnabled ? 'lista de espera ativa' : 'sem lista de espera';
    const hold = d.registrationHoldEnabled
      ? `garantia de ${registrationHoldLabel(d.registrationHoldMinutes)}`
      : 'sem prazo para pagar';
    return `${period} · ${payment} · ${waitlist} · ${hold}`;
  }

  protected reviewPrizes(): string {
    const d = this.draft();
    if (!d.cashPrizesEnabled) return 'Troféus/brindes (sem premiação em dinheiro)';
    return `Por categoria · ${this.brl(totalPrizeCents(d))} no total`;
  }

  protected reviewUniform(): string {
    const d = this.draft();
    if (!d.uniformRequired) return 'Sem kit na inscrição';
    const parts = ['Kit na inscrição'];
    if (d.uniformNumberOnShirt) parts.push('número');
    if (d.uniformNameOnShirt) parts.push('nome na camisa');
    return parts.join(' · ');
  }
}
