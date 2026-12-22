import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal, untracked } from '@angular/core';
import { Title } from '@angular/platform-browser';
import { Router } from '@angular/router';
import { tournamentSportToLevelSportCode } from '@nexago/levels';
import { initialsOf, truncateName } from '../data/mock-data';
import { MIN_TEAMS_FOR_BRACKET, isBracketEligible } from '../data/bracket-eligibility';
import { listInscriptions, type TournamentInscription } from '../data/inscriptions-repository';
import { fetchAthleteRatings } from '../data/athlete-ratings-repository';
import {
  compareTeamLevelDesc,
  teamLevelScore,
  teamLevelsSummary,
  teamScoreLabel,
  type AthleteRatingLite,
  type TeamLevelScore,
} from '../data/team-level-score';
import {
  DE_TEAM_COUNTS,
  KOC_DEFAULT_ROUND_DURATION_SEC,
  KOC_MAX_ROUND_DURATION_SEC,
  KOC_MIN_ROUND_DURATION_SEC,
} from '../data/tournament-create.model';
import {
  KOC_LEGACY_MAX_TEAMS_PER_ROUND,
  kocApplyPhaseEdit,
  kocBracketCountOptions,
  kocCanSplitFinal,
  kocClampMaxPerRound,
  kocMaxRoundsPerBracketFor,
  kocPhaseLabelAt,
  kocPlanTotals,
  kocProposePhasePlan,
  kocSplitFinalMinRounds,
  kocSplitFinalQualifiers,
  type KocPhasePatch,
  type KocPhaseSpec,
} from '../data/koc-phase-plan';
import { generateCategoryBracket, promoteQualifiers } from '../data/organizer-ops.service';
import { QUALIFY_BRACKET_FORMAT, qualifyLinkOfMain, qualifyLinkOfQualifier } from '../data/qualify-link';
import { QUALIFY_ALL_CLASSIFIED_MESSAGE, QUALIFY_ALL_FIT_MESSAGE, planQualify, qualifyPlanLabel } from '../data/qualify-plan';
import { QUALIFY_PENDING_MESSAGE, mainDrawGate } from './qualify-category-view';
import { KobGruposEditorComponent } from './kob-grupos-editor.component';
import { QualifySeedsCardComponent } from './qualify-seeds-card.component';
import { isKingOfBeachCategory } from '../data/kob-category';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { effectiveExtraQualifiers, effectiveQualifiersPerGroup, getTournament, saveKocPhasePlan } from '../data/tournaments-repository';
import { ChaveamentoContextService } from '../chaveamento/chaveamento-context.service';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import {
  OVERALL_QUALIFIER_OPTIONS,
  QUALIFY_MODE_EXTRA,
  QUALIFY_MODE_OVERALL,
  QUALIFY_MODE_PER_GROUP,
  defaultOverallQualifiers,
  describeGroupSizes,
  extraQualifierOptions,
  extraQualifiersErrorMessage,
  extraQualifiersIssueMessage,
  extraQualifiersLabel,
  extraQualifiersNote,
  type ExtraQualifiersChoice,
  groupSizesFor,
  maxGroupCount,
  maxQualifiersPerGroup,
  overallQualifiersLabel,
  overallQualifiersNote,
  planGroupsKnockout,
} from '../data/groups-knockout-plan';
import { GroupsKnockoutSummaryComponent, type GroupFormatChoice } from './groups-knockout-summary.component';
import { NxProcessingOverlayComponent } from '../../shared/loading/nx-processing-overlay.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';

export type BracketFormat = 'groups_knockout' | 'single_elimination' | 'double_elimination' | 'king_of_court' | 'round_robin';

const FORMAT_LABEL: Record<BracketFormat, string> = {
  groups_knockout: 'Grupos + mata-mata',
  single_elimination: 'Eliminatória simples',
  double_elimination: 'Dupla eliminatória',
  king_of_court: 'King of the Court',
  round_robin: 'Todos contra todos',
};

/**
 * Formato salvo na categoria → formato da tela. Deriva de `FORMAT_LABEL` de
 * propósito: a lista literal que existia aqui precisava ser lembrada a cada
 * formato novo, e um formato ausente dela reabria a categoria como
 * "grupos + mata-mata" em silêncio — com os steppers de grupo por cima.
 */
export function bracketFormatFromSaved(raw: string | null | undefined): BracketFormat | null {
  const key = (raw ?? '').trim();
  return key in FORMAT_LABEL ? (key as BracketFormat) : null;
}

/** Piso do "todos contra todos": com 2 duplas a final repetiria o único jogo da tabela. */
const RR_MIN_TEAMS = 3;

/** Só há 3º lugar a disputar quando a tabela tem 4º colocado. */
const RR_MIN_TEAMS_FOR_THIRD_PLACE = 4;

/** Acima de 8 duplas (C(8,2) = 28) a tabela passa a não caber num dia de quadra. */
const RR_LONG_TABLE_MATCHES = 28;

/** Piso do King of the Court: com 2 duplas não há fila nem trono. */
const KOC_MIN_TEAMS = 3;

/** Faixas contíguas agrupadas, para a mensagem não mentir: hoje "4 a 32". */
function describeTeamCounts(counts: readonly number[]): string {
  const ranges: string[] = [];
  for (let i = 0; i < counts.length; ) {
    let end = i;
    while (end + 1 < counts.length && counts[end + 1] === counts[end] + 1) end++;
    ranges.push(end === i ? `${counts[i]}` : `${counts[i]} a ${counts[end]}`);
    i = end + 1;
  }
  if (ranges.length <= 1) return ranges[0] ?? '';
  return `${ranges.slice(0, -1).join(', ')} ou ${ranges[ranges.length - 1]}`;
}

interface GroupPreview {
  id: string;
  teamIds: string[];
}

/** Um rosto do stack de avatares da inscrição. As iniciais vêm prontas porque o separador
 *  muda: nome de atleta quebra por espaço ("Ana Paula" → AP), rótulo de dupla por " / "
 *  ("Ana Paula / Beatriz" → AB). */
interface SeedAthlete {
  name: string;
  initials: string;
  photoUrl: string | null;
}

/** Fisher–Yates — sorteio uniforme (o antigo `sort(() => Math.random() - 0.5)`
 *  é enviesado: depende da implementação do sort e não dá chance igual a todas
 *  as permutações). */
function shuffled<T>(items: readonly T[]): T[] {
  const arr = [...items];
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [arr[i], arr[j]] = [arr[j]!, arr[i]!];
  }
  return arr;
}

/** Teto de sorteios no "Embaralhar" para garantir uma ordem diferente da atual. */
const SHUFFLE_MAX_ATTEMPTS = 20;

function sameOrder<T>(a: readonly T[], b: readonly T[]): boolean {
  return a.length === b.length && a.every((item, i) => item === b[i]);
}

/** Geração de chave real — espelha `organizer_category_generate_*` (Flutter): duplas elegíveis
 *  (pagas, fora da fila, dupla completa — o servidor re-filtra), ordem de seeds ajustável,
 *  formato (dos 3 suportados; default = `bracketFormat` salvo na categoria), prévia de grupos
 *  em snake draft (`distributeTeamsIntoGroups`) pra grupos+mata-mata, e publicação via
 *  `generateCategoryBracket`. Se a chave já tem resultados o servidor devolve
 *  `bracket_has_results` — regenerar exige confirmação explícita e reenvio com `force`. */
@Component({
  selector: 'og-seeds',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgAvatarComponent, OgToggleRowComponent, NxProcessingOverlayComponent, NxSpinnerComponent, OgConfirmDialogComponent, GroupsKnockoutSummaryComponent, QualifySeedsCardComponent, KobGruposEditorComponent],
  template: `
    @if (kobReady(); as ready) {
      <og-kob-grupos-editor [tournament]="ready.tournament" [category]="ready.category" [inscriptions]="eligible()" />
    } @else {
    <og-page-header [title]="isKob() ? 'Gerar grupos e jogos' : 'Gerar chave'" [subtitle]="headerSubtitle()">
      <button type="button" class="og-ghost-btn og-seeds-hdr-act" (click)="cancel()">Cancelar</button>
      @if (!isKob()) {
      <button type="button" class="og-mini-btn og-mini-btn-primary og-seeds-hdr-act" [disabled]="publishing() || !canPublish()" (click)="primaryAction()">
        @if (publishing()) {
          <app-nx-spinner [size]="14" tone="dark" />
        } @else {
          <og-icon name="bracket" [size]="14" />
        }
        {{ primaryLabel() }}
      </button>
      }
    </og-page-header>

    <div class="og-wizard-body">
      <div class="og-wizard-col">
        @if (loading()) {
          <og-card><p class="og-seeds-empty">Carregando inscrições…</p></og-card>
        } @else if (loadFailed()) {
          <og-card>
            <p class="og-seeds-empty" role="alert">Não foi possível carregar as inscrições. Confira a internet e tente de novo.</p>
            <div style="margin-top:14px"><button type="button" class="og-mini-btn" (click)="retryLoad()">Tentar de novo</button></div>
          </og-card>
        } @else if (!category()) {
          <og-card><p class="og-seeds-empty">Categoria não encontrada.</p></og-card>
        } @else {
          @if (mainGateWaiting()) {
            <div class="og-banner" role="status" data-testid="qualify-pending">{{ qualifyPendingMessage }}</div>
          }
          @if (qualifyLink()) {
            <og-qualify-seeds-card [plan]="qualifyPlan()" [classified]="qualifyClassified()" />
          } @else {
          <og-card kicker="Formato" title="Sistema de disputa">
            <div class="og-filter-bar og-seeds-formats" role="group" aria-label="Sistema de disputa">
              @for (f of formats; track f) {
                <button type="button" class="og-chip" [class.active]="format() === f" [attr.aria-pressed]="format() === f" (click)="setFormat(f)">
                  {{ formatLabel[f] }}
                </button>
              }
            </div>
            @if (format() === 'double_elimination' && !deCountOk()) {
              <p class="og-seeds-error">Dupla eliminação está disponível para {{ deCounts }} duplas (há {{ eligible().length }}).</p>
            }
            @if (format() === 'groups_knockout') {
              <div class="og-seeds-stepper" style="margin-top:14px">
                <span class="lbl">Classificação para o mata-mata</span>
                <div class="og-filter-bar" role="group" aria-label="Classificação para o mata-mata" data-testid="qualify-mode">
                  <button type="button" class="og-chip" [class.active]="qualifyMode() === 'per_group'" [attr.aria-pressed]="qualifyMode() === 'per_group'" (click)="setOverallMode(false)">
                    {{ qualifyModePerGroup }}
                  </button>
                  <button type="button" class="og-chip" [class.active]="qualifyMode() === 'overall'" [attr.aria-pressed]="qualifyMode() === 'overall'" (click)="setOverallMode(true)">
                    {{ qualifyModeOverall }}
                  </button>
                  <button type="button" class="og-chip" [class.active]="qualifyMode() === 'extra'" [attr.aria-pressed]="qualifyMode() === 'extra'" (click)="setExtraMode()">
                    {{ qualifyModeExtra }}
                  </button>
                </div>
              </div>
              <div class="og-field-grid" style="margin-top:14px">
                <div class="og-seeds-stepper">
                  <span class="lbl">Grupos</span>
                  <div class="ctrl">
                    <button type="button" [disabled]="groupCount() <= 1" (click)="bumpGroupCount(-1)" aria-label="Menos grupos">−</button>
                    <span>{{ groupCount() }}</span>
                    <button type="button" [disabled]="groupCount() >= maxGroups()" (click)="bumpGroupCount(1)" aria-label="Mais grupos">+</button>
                  </div>
                  <small class="og-seeds-stepper-note">{{ groupSizesLabel() }}</small>
                </div>
                @if (qualifyMode() === 'extra') {
                  <div class="og-seeds-stepper">
                    <span class="lbl">Classificam</span>
                    @if (extraOptions().length > 0) {
                      <div class="og-filter-bar og-seeds-overall" role="group" aria-label="Classificados por grupo e vagas extras" data-testid="extra-options">
                        @for (o of extraOptions(); track o.qualifiersPerGroup) {
                          <button
                            type="button"
                            class="og-chip"
                            [class.active]="isExtraChoice(o)"
                            [attr.aria-pressed]="isExtraChoice(o)"
                            (click)="setExtraChoice(o)"
                          >
                            {{ extraLabel(o.qualifiersPerGroup, o.extraQualifiers) }}
                          </button>
                        }
                      </div>
                    }
                    <small class="og-seeds-stepper-note">{{ extraNote() }}</small>
                  </div>
                } @else if (overallQualifiers() === 0) {
                  <div class="og-seeds-stepper">
                    <span class="lbl">Classificam por grupo</span>
                    <div class="ctrl">
                      <button type="button" [disabled]="qualifiersPerGroup() <= 1" (click)="bumpQualifiers(-1)" aria-label="Menos classificados por grupo">−</button>
                      <span>{{ qualifiersPerGroup() }}</span>
                      <button type="button" [disabled]="qualifiersPerGroup() >= maxQualifiers()" (click)="bumpQualifiers(1)" aria-label="Mais classificados por grupo">+</button>
                    </div>
                    <small class="og-seeds-stepper-note">{{ qualifiersTotalLabel() }}</small>
                  </div>
                } @else {
                  <div class="og-seeds-stepper">
                    <span class="lbl">Classificam no total</span>
                    <div class="og-filter-bar og-seeds-overall" role="group" aria-label="Total de classificados" data-testid="overall-options">
                      @for (k of overallOptions; track k) {
                        <button
                          type="button"
                          class="og-chip"
                          [class.active]="overallQualifiers() === k"
                          [attr.aria-pressed]="overallQualifiers() === k"
                          [disabled]="k > eligible().length"
                          [attr.aria-label]="overallLabel(k)"
                          (click)="setOverallQualifiers(k)"
                        >
                          {{ k }}
                        </button>
                      }
                    </div>
                    <small class="og-seeds-stepper-note">{{ overallNote() }}</small>
                  </div>
                }
              </div>
              @if (!extraUnavailable()) {
                <og-groups-knockout-summary
                  [teams]="eligible().length"
                  [groupCount]="groupCount()"
                  [qualifiersPerGroup]="planQualifiersPerGroup()"
                  [overallQualifiers]="overallQualifiers()"
                  [extraQualifiers]="planExtraQualifiers()"
                  [courts]="courtsCount()"
                  [matchDurationMin]="matchDurationMin()"
                  (formatChosen)="applyGroupFormat($event)"
                />
              }
            }
            @if (format() === 'round_robin') {
              @if (eligible().length < rrMinTeams) {
                <p class="og-seeds-error">
                  Todos contra todos precisa de ao menos {{ rrMinTeams }} duplas — com 2 a tabela é um jogo só e a final
                  repetiria o mesmo confronto.
                </p>
              } @else {
                <p class="og-seeds-hint og-seeds-rr-summary">{{ rrSummary() }}</p>
              }
              @if (rrTableTooLong()) {
                <p class="og-seeds-error og-seeds-rr-warning">
                  São {{ rrMatchCount() }} jogos só nesta categoria — com poucas quadras a tabela não fecha no dia.
                  Grupos + mata-mata chega no mesmo campeão com bem menos jogos.
                </p>
              }
            }
            @if (format() === 'king_of_court') {
              <!-- O plano é a config: o que esta tabela mostra é o que vai em
                   bracketConfig e o que fica gravado na categoria (o sorteio ao
                   vivo lê de lá). Os três números soltos de antes viraram as
                   colunas, uma linha por fase. -->
              <div class="og-field-grid" style="margin-top:14px">
                <div class="og-seeds-stepper">
                  <span class="lbl">Máximo por bateria</span>
                  <div class="ctrl">
                    <button type="button" (click)="bumpKocMaxPerRound(-1)">−</button>
                    <span>{{ kocMaxTeamsPerRound() }}</span>
                    <button type="button" (click)="bumpKocMaxPerRound(1)">+</button>
                  </div>
                </div>
                <div class="og-seeds-stepper">
                  <span class="lbl">Duração padrão</span>
                  <div class="ctrl">
                    <button type="button" (click)="bumpKocDuration(-1)">−</button>
                    <span>{{ kocDurationLabel() }}</span>
                    <button type="button" (click)="bumpKocDuration(1)">+</button>
                  </div>
                </div>
              </div>

              @if (kocPlanChanged()) {
                <p class="og-seeds-hint">
                  As inscritas mudaram para {{ eligible().length }} — a proposta foi refeita.
                </p>
              }

              @if (kocPhases().length === 0) {
                <p class="og-seeds-error">
                  Com {{ eligible().length }} duplas não dá para montar uma rodada de
                  King of the Court.
                </p>
                <p class="og-seeds-hint">
                  <button type="button" class="og-koc-plan-redo" (click)="reproposeKocPlan()">
                    Refazer proposta
                  </button>
                </p>
              } @else {
                <div class="og-koc-plan" style="margin-top:14px">
                  @for (phase of kocPhases(); track $index) {
                    <div class="og-koc-plan-row">
                      <span class="og-koc-plan-phase">{{ kocPhaseTitle($index) }}</span>

                      <label class="og-koc-plan-field">
                        <span class="lbl">Chaves</span>
                        @if (kocPhasePasses($index) === null) {
                          <!-- A final é UMA quadra por definição — nada de seletor aqui.
                               kocBracketOptions não sabe que este índice é o último
                               (só olha tamanho de campo e teto), então ele ofereceria
                               "2 chaves" pra um campo de 6 com teto 6: dois pódios
                               desconectados. assertPlan no servidor recusa isso desde
                               o fix round 1 da Task 7, mas a tela nem deveria oferecer. -->
                          <span class="og-koc-plan-final-value">{{ phase.bracketSizes.length }}</span>
                        } @else {
                          <!-- Só [selected] no option — [value] no select junto de
                               opções geradas por @for não seleciona de forma
                               confiável (armadilha documentada dos portais Angular). -->
                          <select (change)="editKocPhase($index, { bracketCount: +$any($event.target).value })">
                            @for (n of kocBracketOptions($index); track n) {
                              <option [selected]="n === phase.bracketSizes.length">{{ n }}</option>
                            }
                          </select>
                        }
                        <small>{{ phase.bracketSizes.join(', ') }}</small>
                      </label>

                      <div class="og-seeds-stepper">
                        <span class="lbl">Baterias</span>
                        <div class="ctrl">
                          <button type="button" (click)="bumpKocPhaseRounds($index, -1)">−</button>
                          <span>{{ phase.roundsPerBracket }}</span>
                          <button type="button" (click)="bumpKocPhaseRounds($index, 1)">+</button>
                        </div>
                      </div>

                      <div class="og-seeds-stepper">
                        <span class="lbl">Classificam</span>
                        <div class="ctrl">
                          <!-- A final mostra "pódio" e nada mais — SALVO quando o
                               campo dela ainda comporta uma final embaixo (regra em
                               kocCanSplitFinal). Campo de 5/6: dá pra partir via
                               Classificam OU via Baterias (os dois saltam o colapso
                               de next < 3 que fazia o botão parecer quebrado). -->
                          @if (kocPhasePasses($index) === null && !kocFinalIsSplittable($index)) {
                            <span>pódio</span>
                          } @else {
                            <button type="button" [disabled]="phase.qualifiersPerRound === 0"
                              (click)="bumpKocPhaseQualifiers($index, -1)">−</button>
                            <span>{{ phase.qualifiersPerRound || 'pódio' }}</span>
                            <button type="button"
                              (click)="bumpKocPhaseQualifiers($index, 1)">+</button>
                          }
                        </div>
                      </div>

                      <div class="og-seeds-stepper">
                        <span class="lbl">Duração</span>
                        <div class="ctrl">
                          <button type="button" (click)="bumpKocPhaseDuration($index, -1)">−</button>
                          <span>{{ kocPhaseDurationLabel($index) }}</span>
                          <button type="button" (click)="bumpKocPhaseDuration($index, 1)">+</button>
                        </div>
                      </div>

                      <span class="og-koc-plan-passes">
                        @if (kocPhasePasses($index); as passes) { Passam {{ passes }} }
                        @else { Pódio }
                      </span>
                    </div>
                  }
                </div>

                <p class="og-seeds-hint">
                  {{ kocTotals().rounds }} rodadas · {{ kocTotals().label }} em 1 quadra
                  <button type="button" class="og-koc-plan-redo" (click)="reproposeKocPlan()">
                    Refazer proposta
                  </button>
                </p>
              }
            }
          </og-card>
          }

          <og-card kicker="Semeadura" title="Critério">
            <og-toggle-row
              title="Respeitar ordem de seeds"
              [desc]="seedCriteriaDesc()"
              [on]="useSeeds()"
              (toggled)="useSeeds.set($event)"
            />
          </og-card>

          <og-card [kicker]="'Duplas elegíveis (' + eligible().length + ')'" title="Ordem de semeadura">
            <div card-action class="og-seeds-list-actions">
              <button
                type="button"
                class="og-mini-btn og-seeds-sort-btn"
                aria-label="Embaralhar duplas"
                [disabled]="!canShuffle()"
                [title]="shuffleHint()"
                (click)="shuffleTeams()"
              >
                <og-icon name="shuffle" [size]="14" /><span class="og-seeds-shuffle-label">Embaralhar</span>
              </button>
              <button
                type="button"
                class="og-mini-btn og-seeds-sort-btn"
                aria-label="Ordenar por nível"
                [disabled]="!canSortByLevel()"
                [title]="sortByLevelHint()"
                (click)="sortByLevel()"
              >
                <og-icon name="trophy" [size]="14" /><span class="og-seeds-sort-long">Ordenar por nível</span
                ><span class="og-seeds-sort-short">Por nível</span>
              </button>
            </div>
            @if (eligible().length < minTeams) {
              <p class="og-seeds-empty">É necessário ao menos {{ minTeams }} duplas pagas (e completas) pra gerar a chave.</p>
            }
            <div
              class="og-seed-list"
              [class.reorderable]="useSeeds()"
              (dragover)="onListDragOver($event)"
            >
              @for (t of eligible(); track t.teamId; let i = $index; let last = $last) {
                <div
                  class="og-seed-row"
                  [class.top]="useSeeds() && i < headCount()"
                  [class.dragging]="dragFrom() === i"
                  [class.drag-over]="dragOver() === i && dragFrom() !== i"
                  (dragover)="onRowDragOver(i, $event)"
                  (dragleave)="onRowDragLeave(i, $event)"
                  (drop)="onDrop(i, $event)"
                >
                  @if (useSeeds()) {
                    <span
                      class="og-seed-handle"
                      draggable="true"
                      title="Arrastar para reordenar"
                      aria-label="Arrastar para reordenar"
                      (dragstart)="onDragStart(i, $event)"
                      (dragend)="onDragEnd()"
                    >
                      <og-icon name="grip" [size]="14" />
                    </span>
                  }
                  <span class="og-seed-pos" [class.top]="useSeeds() && i < headCount()">{{ i + 1 }}</span>
                  <span class="og-seed-avatars">
                    @for (p of athletesOf(t); track $index; let ai = $index; let n = $count) {
                      <og-avatar
                        zoomable
                        [initials]="p.initials"
                        [personName]="p.name"
                        [meta]="athleteMeta(t)"
                        [photoUrl]="p.photoUrl"
                        [size]="36"
                        [style.z-index]="n - ai"
                      />
                    }
                  </span>
                  <span class="og-seed-info">
                    <div class="og-seed-name" [title]="t.teamName">{{ truncate(t.teamName, 32) }}</div>
                    <div class="og-seed-levels">{{ levelsOf(t) }}</div>
                  </span>
                  <span class="og-seed-score" [title]="scoreHint(t)">{{ scoreLabel(t) }}</span>
                  @if (useSeeds()) {
                    <button
                      type="button"
                      class="og-ghost-btn og-seed-move up"
                      [attr.aria-label]="'Subir ' + t.teamName"
                      [disabled]="i === 0"
                      (click)="move(i, -1)"
                    >
                      ↑
                    </button>
                    <button
                      type="button"
                      class="og-ghost-btn og-seed-move down"
                      [attr.aria-label]="'Descer ' + t.teamName"
                      [disabled]="last"
                      (click)="move(i, 1)"
                    >
                      ↓
                    </button>
                  }
                </div>
              }
            </div>
          </og-card>

          @if (!qualifyLink() && format() === 'groups_knockout' && groups().length > 0) {
            <og-card kicker="Prévia" title="Grupos">
              <div style="display:flex;justify-content:flex-end;margin-bottom:10px">
                <button type="button" class="og-mini-btn" (click)="redraw()"><og-icon name="whistle" [size]="14" />Sortear de novo</button>
              </div>
              <div class="og-seeds-groups">
                @for (g of groups(); track g.id) {
                  <div class="og-seeds-group">
                    <div class="og-seeds-group-title">Grupo {{ g.id }}</div>
                    @for (teamId of g.teamIds; track teamId) {
                      <div class="og-seeds-group-team">
                        @if (teamOf(teamId); as t) {
                          <span class="og-seed-avatars sm">
                            @for (p of athletesOf(t); track $index; let ai = $index; let n = $count) {
                              <og-avatar
                                zoomable
                                [initials]="p.initials"
                                [personName]="p.name"
                                [meta]="athleteMeta(t)"
                                [photoUrl]="p.photoUrl"
                                [size]="24"
                                [style.z-index]="n - ai"
                              />
                            }
                          </span>
                        }
                        <span class="og-seeds-group-team-name" [title]="teamNameOf(teamId)">{{ teamNameOf(teamId) }}</span>
                      </div>
                    }
                  </div>
                }
              </div>
            </og-card>
          }

          @if (feedback(); as fb) {
            <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
          }
        }
      </div>
    </div>

    <!-- Só no telefone (o CSS acende): irmão do .og-wizard-body, que é quem rola — então fica
         preso embaixo sem position:fixed. Leva o "Publicar chave" do cabeçalho pra perto do
         polegar e diz POR QUE ele está travado, o que o botão desabilitado sozinho não diz. -->
    @if (!loading() && category()) {
      <div class="og-seeds-bar">
        <p class="og-seeds-bar-summary" [class.blocked]="!canPublish()" aria-live="polite">{{ publishSummary() }}</p>
        <div class="og-seeds-bar-actions">
          <button type="button" class="og-seeds-bar-btn" (click)="cancel()">Cancelar</button>
          <button type="button" class="og-seeds-bar-btn primary" [disabled]="publishing() || !canPublish()" (click)="primaryAction()">
            @if (publishing()) {
              <app-nx-spinner [size]="16" tone="dark" />
            } @else {
              <og-icon name="bracket" [size]="18" />
            }
            {{ primaryLabel() }}
          </button>
        </div>
      </div>
    }
    @if (publishing()) {
      @if (promoteAllMode()) {
        <app-nx-processing-overlay title="Classificando…" description="Levando as duplas para a chave principal." />
      } @else {
        <app-nx-processing-overlay title="Sorteando a chave…" description="Distribuindo as cabeças de chave e sorteando as demais duplas nos grupos." />
      }
    }

    @if (regenPending()) {
      <og-confirm-dialog
        title="A chave já tem resultados"
        message="Esta categoria já tem partidas em andamento ou concluídas. Regerar a chave APAGA os placares e a classificação que saíram delas — não há como recuperar."
        confirmLabel="Regerar e apagar"
        [destructive]="true"
        (confirmed)="confirmRegen()"
        (cancelled)="regenPending.set(false)"
      />
    }
    }
  `,
  styles: `
    :host {
      display: block;
      position: relative;
    }

    .og-seed-list {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .og-seed-row {
      display: flex;
      align-items: center;
      gap: 14px;
      padding: 11px 14px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      transition: border-color 120ms ease, opacity 120ms ease, box-shadow 120ms ease;
    }
    .og-seed-row.top {
      border-color: rgba(255, 106, 26, 0.3);
    }
    .og-seed-row.dragging {
      opacity: 0.45;
    }
    .og-seed-row.drag-over {
      border-color: var(--nx-orange-500);
      box-shadow: inset 0 0 0 1px rgba(255, 106, 26, 0.35);
    }
    .og-seed-handle {
      flex: none;
      display: grid;
      place-items: center;
      width: 22px;
      height: 28px;
      margin: 0 -4px 0 -2px;
      color: var(--nx-text-mute);
      cursor: grab;
      touch-action: none;
      user-select: none;
    }
    .og-seed-handle:active {
      cursor: grabbing;
    }
    .og-seed-handle:hover {
      color: var(--nx-text);
    }
    .og-seed-pos {
      width: 28px;
      height: 28px;
      border-radius: 8px;
      flex: none;
      display: grid;
      place-items: center;
      background: var(--nx-surface-1);
      font-family: var(--nx-font-mono);
      font-weight: 800;
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-seed-pos.top {
      background: var(--nx-orange-500);
      color: #0a0a0a;
    }
    /* Avatares da dupla/equipe sobrepostos, como na listagem de duplas da categoria. O anel é
       da cor do fundo da linha (surface-0) pra separar um rosto do outro na pilha. */
    .og-seed-avatars {
      display: flex;
      align-items: center;
      flex: none;
    }
    .og-seed-avatars .og-avatar {
      flex-shrink: 0;
      box-shadow: 0 0 0 2px var(--nx-surface-0);
    }
    .og-seed-avatars .og-avatar + .og-avatar {
      margin-left: -12px;
    }
    .og-seed-avatars.sm .og-avatar + .og-avatar {
      margin-left: -9px;
    }
    .og-seed-name {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13.5px;
      color: var(--nx-text);
    }
    .og-seed-levels {
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      color: var(--nx-text-dim);
      margin-top: 2px;
    }
    .og-seed-score {
      flex: none;
      padding: 3px 9px;
      border-radius: 999px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 11.5px;
      color: var(--nx-text-dim);
      white-space: nowrap;
    }
    .og-seeds-empty {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
      margin: 0;
    }
    .og-seeds-error {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-live);
      margin: 10px 0 0;
    }
    .og-seeds-hint {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-dim);
      margin: 10px 0 0;
    }
    .og-koc-plan-row {
      display: grid;
      grid-template-columns: 1.2fr repeat(4, 1fr) 0.8fr;
      gap: 10px;
      align-items: end;
      padding: 10px 0;
      border-bottom: 1px solid var(--nx-line);
    }
    // Grid explícito, não flex: a tabela precisa das colunas ALINHADAS entre as
    // linhas, e flex alinha cada linha por conta própria.
    @media (max-width: 720px) {
      .og-koc-plan-row { grid-template-columns: 1fr 1fr; }
    }
    .og-koc-plan-phase { font-weight: 600; }
    .og-koc-plan-passes { font-variant-numeric: tabular-nums; opacity: .8; }
    .og-koc-plan-field {
      display: flex;
      flex-direction: column;
    }
    .og-koc-plan-field .lbl {
      display: block;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      margin-bottom: 8px;
    }
    .og-koc-plan-field select {
      height: 30px;
      border-radius: 8px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line-strong);
      color: var(--nx-text);
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      padding: 0 8px;
    }
    .og-koc-plan-final-value {
      height: 30px;
      display: flex;
      align-items: center;
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-koc-plan-field small {
      display: block;
      margin-top: 4px;
      font-family: var(--nx-font-ui);
      font-size: 10.5px;
      color: var(--nx-text-mute);
    }
    .og-koc-plan-redo {
      margin-left: 6px;
      padding: 0;
      border: none;
      background: none;
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 12.5px;
      color: var(--nx-orange-500);
      cursor: pointer;
    }
    .og-seeds-stepper .lbl {
      display: block;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      margin-bottom: 8px;
    }
    .og-seeds-stepper .ctrl {
      display: flex;
      align-items: center;
      gap: 14px;
    }
    .og-seeds-stepper .ctrl button {
      width: 30px;
      height: 30px;
      border-radius: 8px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line-strong);
      color: var(--nx-text);
      font-size: 15px;
      cursor: pointer;
    }
    /* O − do "Classificam" fica travado enquanto a fase é a final (ninguém
       classifica, não há o que descer). Sem esta regra ele ficaria idêntico ao
       botão vivo — clicável aos olhos, inerte no clique. Mesma opacidade do
       .og-mini-btn:disabled do portal. */
    .og-seeds-stepper .ctrl button:disabled {
      opacity: 0.5;
      cursor: default;
    }
    /* Total acima do nº de duplas: o chip fica apagado — mesma opacidade dos
       botões travados do stepper. */
    .og-seeds-overall .og-chip:disabled {
      opacity: 0.5;
      cursor: default;
    }
    .og-seeds-stepper-note {
      display: block;
      margin-top: 6px;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }
    .og-seeds-stepper .ctrl span {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 15px;
      color: var(--nx-text);
      min-width: 24px;
      text-align: center;
    }
    .og-seeds-groups {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(180px, 1fr));
      gap: 12px;
    }
    .og-seeds-group {
      padding: 12px 14px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
    }
    .og-seeds-group-title {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 700;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
      margin-bottom: 8px;
    }
    .og-seeds-group-team {
      display: flex;
      align-items: center;
      gap: 8px;
      font-family: var(--nx-font-display);
      font-weight: 500;
      font-size: 12.5px;
      color: var(--nx-text);
      padding: 5px 0;
      border-bottom: 1px solid var(--nx-line);
    }
    /* min-width zerado porque o item flex tem min-width auto por padrão — sem isso um nome
       longo estoura o card do grupo em vez de truncar. */
    .og-seeds-group-team-name {
      flex: 1;
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-seeds-group-team:last-child {
      border-bottom: none;
    }
    .og-seed-info {
      flex: 1;
      min-width: 0;
    }
    .og-seeds-list-actions {
      display: flex;
      gap: 8px;
    }
    .og-seeds-bar,
    .og-seeds-sort-short {
      display: none;
    }

    /* ── Telefone ──
       Publicar vai pra uma barra presa embaixo; a linha da dupla vira grade (posição ·
       fotos · nome/nota · ↑ ↓) pra o nome não ser espremido pelas setas de 44px; a alça de
       arrastar some porque drag do HTML5 não dispara no toque — as setas fazem o trabalho. */
    @media (max-width: 640px) {
      :host {
        display: flex;
        flex-direction: column;
        min-height: 0;
      }
      .og-seeds-hdr-act,
      .og-seed-handle {
        display: none;
      }
      .og-seeds-formats {
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
      }
      .og-seeds-formats .og-chip {
        height: 44px;
        padding: 0 10px;
        border-radius: 12px;
        text-align: center;
        line-height: 1.2;
      }
      .og-field-grid {
        gap: 12px;
      }
      .og-seeds-stepper .ctrl {
        gap: 4px;
      }
      .og-seeds-stepper .ctrl button {
        width: 44px;
        height: 44px;
        flex: none;
        font-size: 18px;
      }
      .og-seeds-stepper .ctrl span {
        flex: 1;
        min-width: 0;
        font-size: 14px;
      }
      .og-koc-plan-field select {
        height: 44px;
      }
      .og-koc-plan-phase {
        grid-column: 1 / -1;
        font-family: var(--nx-font-display);
        font-size: 15px;
        color: var(--nx-text);
      }
      .og-koc-plan-passes {
        align-self: center;
      }
      .og-koc-plan-redo {
        min-height: 44px;
        padding: 0 4px;
      }
      .og-seed-row {
        display: grid;
        grid-template-columns: 28px auto minmax(0, 1fr) 44px 44px;
        grid-template-areas:
          'pos av info up down'
          'pos av score up down';
        column-gap: 10px;
        row-gap: 4px;
        padding: 8px 6px 8px 10px;
      }
      .og-seed-list:not(.reorderable) .og-seed-row {
        grid-template-columns: 28px auto minmax(0, 1fr);
        grid-template-areas:
          'pos av info'
          'pos av score';
      }
      .og-seed-pos {
        grid-area: pos;
      }
      .og-seed-avatars {
        grid-area: av;
      }
      .og-seed-info {
        grid-area: info;
      }
      .og-seed-score {
        grid-area: score;
        justify-self: start;
        padding: 1px 7px;
        font-size: 11px;
      }
      .og-seed-move {
        width: 44px;
        padding: 0;
        justify-content: center;
        border: 1px solid var(--nx-line-strong);
        background: var(--nx-surface-1);
        color: var(--nx-text);
        font-size: 17px;
      }
      .og-seed-move.up {
        grid-area: up;
      }
      .og-seed-move.down {
        grid-area: down;
      }
      .og-seed-name {
        font-size: 14px;
        line-height: 1.3;
      }
      /* O og-avatar grava o tamanho em style inline (input size=36); só !important
         reduz sem passar um tamanho por breakpoint pelo template. */
      .og-seed-avatars:not(.sm) .og-avatar {
        width: 28px !important;
        height: 28px !important;
        font-size: 10px !important;
      }
      .og-seed-avatars:not(.sm) .og-avatar + .og-avatar {
        margin-left: -6px;
      }
      .og-seed-move:disabled {
        opacity: 0.35;
      }
      .og-seeds-sort-btn {
        white-space: nowrap;
      }
      .og-seeds-sort-long,
      .og-seeds-shuffle-label {
        display: none;
      }
      .og-seeds-sort-short {
        display: inline;
      }
      .og-seeds-groups {
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 10px;
      }
      .og-seeds-group {
        padding: 10px 12px;
        min-width: 0;
      }
      /* Duas colunas estreitas: as fotos já estão na lista de semeadura acima — aqui o
         espaço vai todo pro nome, que quebra em vez de virar "Ana Souza …". */
      .og-seed-avatars.sm {
        display: none;
      }
      .og-seeds-group-team-name {
        white-space: normal;
        overflow-wrap: anywhere;
        line-height: 1.3;
      }
      .og-seeds-bar {
        display: flex;
        flex-direction: column;
        gap: 8px;
        flex: none;
        padding: 10px 16px calc(12px + env(safe-area-inset-bottom));
        background: var(--nx-surface-0);
        border-top: 1px solid var(--nx-line-strong);
      }
      .og-seeds-bar-summary {
        margin: 0;
        font-family: var(--nx-font-ui);
        font-size: 12.5px;
        line-height: 1.4;
        color: var(--nx-text-mute);
      }
      .og-seeds-bar-summary.blocked {
        color: var(--nx-live);
      }
      .og-seeds-bar-actions {
        display: flex;
        gap: 8px;
      }
      .og-seeds-bar-btn {
        height: 48px;
        padding: 0 18px;
        display: inline-flex;
        align-items: center;
        justify-content: center;
        gap: 8px;
        border-radius: 12px;
        border: 1px solid var(--nx-line-strong);
        background: var(--nx-surface-1);
        color: var(--nx-text);
        font-family: var(--nx-font-display);
        font-weight: 600;
        font-size: 15px;
        cursor: pointer;
      }
      .og-seeds-bar-btn.primary {
        flex: 1;
        border: none;
        background: var(--nx-orange-500);
        color: var(--nx-text-on-orange);
        font-weight: 700;
      }
      .og-seeds-bar-btn:disabled {
        opacity: 0.45;
        cursor: default;
      }
    }
  `,
})
export class SeedsComponent {
  readonly id = input<string>('');
  readonly catId = input<string>('');

  private readonly router = inject(Router);
  private readonly ctx = inject(ChaveamentoContextService);

  protected readonly truncate = truncateName;
  protected readonly formats: BracketFormat[] = ['groups_knockout', 'single_elimination', 'double_elimination', 'king_of_court', 'round_robin'];
  protected readonly formatLabel = FORMAT_LABEL;
  protected readonly deCounts = describeTeamCounts(DE_TEAM_COUNTS);
  protected readonly minTeams = MIN_TEAMS_FOR_BRACKET;
  protected readonly rrMinTeams = RR_MIN_TEAMS;

  protected readonly loading = signal(true);
  protected readonly loadFailed = signal(false);
  protected readonly publishing = signal(false);
  /** Confirmação extra de regerar chave por cima de resultados já lançados. */
  protected readonly regenPending = signal(false);
  protected readonly tournament = signal<OrganizerTournament | null>(null);
  protected readonly eligible = signal<TournamentInscription[]>([]);
  protected readonly format = signal<BracketFormat>('groups_knockout');
  protected readonly useSeeds = signal(true);
  /** Quantos grupos o organizador pediu. O que vale é `groupCount`, que prende
   *  este número ao que as inscritas comportam. */
  private readonly groupCountChoice = signal(2);
  protected readonly qualifiersPerGroup = signal(2);
  /** Modo "melhores campanhas": quantas duplas da classificação geral vão ao
   *  mata-mata. 0 = por grupo, e aí vale `qualifiersPerGroup`. */
  protected readonly overallQualifiers = signal(0);
  protected readonly overallOptions = OVERALL_QUALIFIER_OPTIONS;
  protected readonly overallLabel = overallQualifiersLabel;
  protected readonly qualifyModePerGroup = QUALIFY_MODE_PER_GROUP;
  protected readonly qualifyModeOverall = QUALIFY_MODE_OVERALL;
  protected readonly qualifyModeExtra = QUALIFY_MODE_EXTRA;
  protected readonly extraLabel = extraQualifiersLabel;
  /** Modo "N por grupo + os melhores X-ésimos" ligado. Fica separado do par
   *  abaixo porque o modo pode estar ligado sem combinação que feche a chave
   *  para os grupos atuais (aí a tela diz por quê e não publica). */
  private readonly extraMode = signal(false);
  /** A combinação do modo de vagas extras, no formato do servidor: Q (a
   *  colocação das vagas extras, N + 1) e X. `qualifiersPerGroup` continua
   *  sendo o stepper do modo por grupo, intacto ao alternar. */
  protected readonly extraChoice = signal<ExtraQualifiersChoice>({ qualifiersPerGroup: 0, extraQualifiers: 0 });
  protected readonly kocMaxTeamsPerRound = signal(KOC_LEGACY_MAX_TEAMS_PER_ROUND);
  protected readonly kocRoundDurationSec = signal(KOC_DEFAULT_ROUND_DURATION_SEC);
  /** Plano em edição. Reproposto sempre que a contagem de inscritas muda. */
  protected readonly kocPhases = signal<KocPhaseSpec[]>([]);
  /** Contagem de inscritas para a qual o plano atual foi montado. Signal, não
   *  campo: é lido por um computed, e campo simples não dispara recálculo. */
  private readonly kocPlanFor = signal(0);
  protected readonly groups = signal<GroupPreview[]>([]);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  /** Índice da dupla sendo arrastada na lista de seeds — null fora do drag. */
  protected readonly dragFrom = signal<number | null>(null);
  /** Índice sob o cursor durante o drag — feedback visual de onde a linha cai. */
  protected readonly dragOver = signal<number | null>(null);
  /** Rating técnico por uid — vazio nos esportes sem engine de rating. */
  private readonly ratings = signal<Map<string, AthleteRatingLite>>(new Map());

  private readonly sportCode = computed(() => tournamentSportToLevelSportCode(this.tournament()?.sportId));

  /** Pontuação de nível por inscrição — base da ordenação sugerida de cabeças de chave. */
  private readonly scores = computed(() => {
    const sportCode = this.sportCode();
    const ratings = this.ratings();
    return new Map<string, TeamLevelScore>(
      this.eligible().map((t) => [
        t.id,
        teamLevelScore(t.participants, sportCode, t.participants.map((p) => ratings.get(p.uid))),
      ]),
    );
  });

  /** Só faz sentido reordenar quando a ordem importa (seeds ligados), há o que ordenar e
   *  ao menos uma dupla tem nível — senão o clique não mudaria nada. */
  protected readonly canSortByLevel = computed(
    () => this.useSeeds() && this.eligible().length > 1 && [...this.scores().values()].some((s) => s.points != null),
  );

  protected readonly sortByLevelHint = computed(() => {
    if (!this.useSeeds()) return 'Ligue "Respeitar ordem de seeds" para ordenar pela pontuação de nível.';
    if (!this.canSortByLevel()) return 'Nenhuma dupla tem nível informado.';
    return 'Ordena da maior para a menor pontuação de nível — você ainda pode ajustar arrastando ou com as setas.';
  });

  /** Embaralhar só muda algo quando a ordem da tela vale (seeds ligados) e há ao menos
   *  duas duplas — sem seeds o publish já sorteia tudo sozinho. */
  protected readonly canShuffle = computed(() => this.useSeeds() && this.eligible().length > 1);

  protected readonly shuffleHint = computed(() => {
    if (!this.useSeeds()) return 'Sem "Respeitar ordem de seeds" a chave já é sorteada ao publicar.';
    if (!this.canShuffle()) return 'É preciso ao menos duas duplas para embaralhar.';
    return 'Sorteia uma nova ordem para a lista — você ainda pode ajustar arrastando ou com as setas.';
  });

  protected readonly category = computed<OrganizerTournamentCategory | null>(
    () => this.tournament()?.categories.find((c) => c.id === this.catId()) ?? null,
  );

  /** Rei/Rainha da Praia tem tela própria. Enquanto o torneio daqui carrega, vale o que o
   *  contexto do painel já sabe, para o cabeçalho não nascer como "Gerar chave". */
  protected readonly isKob = computed(() =>
    isKingOfBeachCategory(this.category() ?? this.ctx.categories().find((c) => c.id === this.catId())),
  );

  /** Tudo o que o editor de grupos precisa; `null` enquanto carrega ou em outro formato. */
  protected readonly kobReady = computed(() => {
    const tournament = this.tournament();
    const category = this.category();
    if (this.loading() || this.loadFailed() || !tournament || !category || !this.isKob()) return null;
    return { tournament, category };
  });

  protected readonly headerSubtitle = computed(() => {
    const t = this.tournament();
    const cat = this.category();
    if (!t || !cat || this.isKob()) return '';
    return `${t.name} · ${cat.name} · ${this.eligible().length} duplas confirmadas`;
  });

  protected readonly maxGroups = computed(() => maxGroupCount(this.eligible().length));

  protected readonly groupCount = computed(() => Math.min(Math.max(this.groupCountChoice(), 1), this.maxGroups()));

  /** Cabeças de chave: uma por grupo — no qualify, uma por seção (`spots`). */
  protected readonly headCount = computed(() => this.qualifyLink()?.spots ?? this.groupCount());

  /** Vínculo desta categoria como QUALIFY: formato fixo, prévia própria. */
  protected readonly qualifyLink = computed(() => {
    const t = this.tournament();
    return t ? qualifyLinkOfQualifier(t, this.catId()) : null;
  });

  protected readonly qualifyPlan = computed(() => {
    const link = this.qualifyLink();
    return link ? planQualify(this.eligible().length, link.spots) : null;
  });

  /** Qualify sem jogo a fazer: o botão vira "Classificar todos". */
  protected readonly promoteAllMode = computed(() => this.qualifyLink() != null && this.qualifyPlan() == null);

  /** Este qualify já foi concluído: "Classificar todos" não tem mais o que levar. */
  protected readonly qualifyClassified = computed(
    () => this.qualifyLink() != null && this.category()?.bracketStatus === 'completed',
  );

  /** Categoria PRINCIPAL de um qualify ainda em andamento: o servidor recusaria (`qualify_pending`). */
  protected readonly mainGateWaiting = computed(() => {
    const t = this.tournament();
    if (!t) return false;
    const link = qualifyLinkOfMain(t, this.catId());
    const qualifyStatus = link ? (t.categories.find((c) => c.id === link.qualifyCategoryId)?.bracketStatus ?? null) : null;
    return mainDrawGate(link, qualifyStatus).state === 'waiting';
  });

  protected readonly qualifyPendingMessage = QUALIFY_PENDING_MESSAGE;

  protected readonly primaryLabel = computed(() => {
    if (this.promoteAllMode()) return this.publishing() ? 'Classificando…' : 'Classificar todos';
    return this.publishing() ? 'Publicando…' : 'Publicar chave';
  });

  protected readonly maxQualifiers = computed(() => maxQualifiersPerGroup(this.eligible().length, this.groupCount()));

  /** Qual das três classificações está ligada. "Melhores campanhas" vence,
   *  como no servidor. */
  protected readonly qualifyMode = computed<'per_group' | 'overall' | 'extra'>(() =>
    this.overallQualifiers() > 0 ? 'overall' : this.extraMode() ? 'extra' : 'per_group',
  );

  /** Combinações do modo de vagas extras que fecham a chave nos grupos atuais. */
  protected readonly extraOptions = computed(() => extraQualifierOptions(this.eligible().length, this.groupCount()));

  /** Modo de vagas extras ligado sem combinação escolhida: não há o que prever nem publicar. */
  protected readonly extraUnavailable = computed(() => this.qualifyMode() === 'extra' && this.extraChoice().extraQualifiers === 0);

  /** O Q que vai para as contas e para o servidor: no modo de vagas extras é a
   *  colocação delas; nos outros, o stepper por grupo. */
  protected readonly planQualifiersPerGroup = computed(() =>
    this.qualifyMode() === 'extra' ? this.extraChoice().qualifiersPerGroup : this.qualifiersPerGroup(),
  );

  protected readonly planExtraQualifiers = computed(() => (this.qualifyMode() === 'extra' ? this.extraChoice().extraQualifiers : 0));

  protected readonly extraNote = computed(() => {
    const { qualifiersPerGroup, extraQualifiers } = this.extraChoice();
    if (extraQualifiers > 0) return extraQualifiersNote(qualifiersPerGroup, extraQualifiers);
    return `Com ${this.groupCount()} grupos nenhuma combinação fecha o mata-mata sem folgas (4, 8, 16 ou 32 classificados). Mude o número de grupos.`;
  });

  /** As contas do formato — a mesma fonte do painel de cálculos. Total de
   *  classificados fora de potência de 2 (3 grupos × 2…) deixou de bloquear: o
   *  servidor monta a chave com folgas pela classificação entre grupos. */
  protected readonly groupsPlan = computed(() =>
    planGroupsKnockout(this.eligible().length, this.groupCount(), this.planQualifiersPerGroup(), this.overallQualifiers(), this.planExtraQualifiers()),
  );

  protected readonly overallNote = computed(() => overallQualifiersNote(this.overallQualifiers()));

  /** Quadras e duração de partida do torneio — só alimentam a estimativa de
   *  duração do painel de cálculos. */
  protected readonly courtsCount = computed(() => this.tournament()?.courtsCount ?? 0);
  protected readonly matchDurationMin = computed(() => this.tournament()?.matchOps.defaultMatchDurationMin ?? 0);

  protected readonly groupSizesLabel = computed(() => describeGroupSizes(groupSizesFor(this.eligible().length, this.groupCount())));

  protected readonly qualifiersTotalLabel = computed(() => {
    const total = this.groupsPlan().qualifiers;
    return total === 1 ? '1 classificado no total' : `${total} classificados no total`;
  });

  /** Tamanho da tabela: C(n,2). É o número que decide se o formato cabe no dia. */
  protected readonly rrMatchCount = computed(() => {
    const n = this.eligible().length;
    return n < 2 ? 0 : (n * (n - 1)) / 2;
  });

  protected readonly rrSummary = computed(() => {
    const n = this.eligible().length;
    const base = `${n} duplas · ${this.rrMatchCount()} jogos na tabela, mais a final (1º × 2º)`;
    // Sem 4º colocado não há o que disputar — o builder também não cria a partida.
    return n >= RR_MIN_TEAMS_FOR_THIRD_PLACE ? `${base} e a disputa de 3º (3º × 4º).` : `${base}.`;
  });

  protected readonly rrTableTooLong = computed(() => this.rrMatchCount() > RR_LONG_TABLE_MATCHES);

  /** No "todos contra todos" não existe grupo pra distribuir cabeça: a ordem de
   *  seeds só alimenta o rodízio, que decide a SEQUÊNCIA dos jogos. */
  protected readonly seedCriteriaDesc = computed(() =>
    this.qualifyLink()
      ? 'Cabeças distribuídas primeiro (1 por seção, snake). Desligue pra sorteio 100% aleatório.'
      : this.format() === 'round_robin'
      ? 'Todo mundo joga contra todo mundo — a ordem só define a sequência dos jogos. Desligue pra sorteio 100% aleatório.'
      : 'Cabeças distribuídas primeiro (1 por grupo, snake). Desligue pra sorteio 100% aleatório.',
  );

  protected readonly deCountOk = computed(() => DE_TEAM_COUNTS.includes(this.eligible().length));

  protected readonly canPublish = computed(() => {
    if (this.mainGateWaiting()) return false;
    if (this.qualifyLink()) {
      if (this.qualifyPlan() != null) return true;
      return this.eligible().length > 0 && !this.qualifyClassified();
    }
    if (this.eligible().length < MIN_TEAMS_FOR_BRACKET) return false;
    // KOTC tem piso próprio e não usa grupos nem plantas de dupla eliminação:
    // sai antes das duas checagens abaixo. Plano vazio ("não dá para montar",
    // proposta ou edição) não pode publicar — geraria com um formato que a
    // tela nem mostra.
    if (this.format() === 'king_of_court') return this.eligible().length >= KOC_MIN_TEAMS && this.kocPhases().length > 0;
    if (this.format() === 'double_elimination') return this.deCountOk();
    if (this.format() === 'round_robin') return this.eligible().length >= RR_MIN_TEAMS;
    if (this.format() === 'groups_knockout') return !this.extraUnavailable() && this.groupsPlan().issue === null && this.groups().length > 0;
    return true;
  });

  /** Linha da barra de publicar no telefone: o resumo do que vai ser gerado, ou o motivo
   *  do bloqueio — as mesmas regras de `canPublish`, na mesma ordem. */
  protected readonly publishSummary = computed(() => {
    const n = this.eligible().length;
    const format = this.format();
    if (this.mainGateWaiting()) return QUALIFY_PENDING_MESSAGE;
    if (this.qualifyLink()) {
      const plan = this.qualifyPlan();
      if (plan) return `${n} duplas · Qualify · ${qualifyPlanLabel(plan)}`;
      return this.qualifyClassified() ? QUALIFY_ALL_CLASSIFIED_MESSAGE : QUALIFY_ALL_FIT_MESSAGE;
    }
    if (n < MIN_TEAMS_FOR_BRACKET) return `É necessário ao menos ${MIN_TEAMS_FOR_BRACKET} duplas pagas (e completas).`;
    if (format === 'king_of_court') {
      if (n < KOC_MIN_TEAMS) return `King of the Court precisa de ao menos ${KOC_MIN_TEAMS} duplas.`;
      if (this.kocPhases().length === 0) return `Com ${n} duplas não dá para montar o King of the Court.`;
    }
    if (format === 'double_elimination' && !this.deCountOk()) return `Dupla eliminação aceita ${this.deCounts} duplas (há ${n}).`;
    if (format === 'round_robin' && n < RR_MIN_TEAMS) return `Todos contra todos precisa de ao menos ${RR_MIN_TEAMS} duplas.`;
    if (format === 'groups_knockout') {
      const plan = this.groupsPlan();
      if (plan.issue === 'overall_qualifiers_exceed_teams') {
        return `Há ${n} duplas: não dá para classificar as ${overallQualifiersLabel(plan.qualifiers)}.`;
      }
      if (this.extraUnavailable()) return `Com ${this.groupCount()} grupos não há vagas extras que fechem o mata-mata: mude o número de grupos.`;
      if (plan.issue === 'invalid_extra_qualifiers' || plan.issue === 'extra_qualifiers_unbalanced' || plan.issue === 'extra_qualifiers_group_too_small') {
        return extraQualifiersIssueMessage(plan.issue, plan.groupCount, plan.qualifiersPerGroup, plan.extraQualifiers);
      }
      if (plan.issue !== null) return 'Ajuste os grupos e os classificados: o formato atual não forma um mata-mata.';
      if (this.groups().length === 0) return 'Monte a prévia dos grupos antes de publicar.';
      return `${n} duplas · ${FORMAT_LABEL[format]} · ${this.groupCount()} grupos · ${plan.totalMatches} jogos`;
    }
    return `${n} duplas · ${FORMAT_LABEL[format]}`;
  });

  private readonly pageTitle = inject(Title);

  constructor() {
    // O título da rota diz "Gerar chave"; no Rei/Rainha da Praia a tela gera grupos e jogos.
    // Lê a categoria para refazer a troca quando o roteador repõe o título ao mudar de categoria.
    effect(() => {
      this.catId();
      if (this.isKob()) this.pageTitle.setTitle('Gerar grupos — NexaGO Organizador');
    });
    effect(() => {
      const tid = this.id();
      const cid = this.catId();
      if (!tid || !cid) {
        this.loading.set(false);
        return;
      }
      this.loading.set(true);
      void this.load(tid, cid);
    });

    // As inscrições continuam mexendo enquanto a tela está aberta. Um plano
    // montado para 10 duplas não fecha com 12, e a geração recusaria com todo
    // mundo já na quadra — então a proposta acompanha a contagem sozinha.
    effect(() => {
      const teams = this.eligible().length;
      if (this.format() !== 'king_of_court') return;
      // `publish()` já tira o próprio retrato do plano antes de gravar (não
      // depende deste efeito ficar quieto pra ser consistente) — mas trocar o
      // plano debaixo do organizador NO MEIO do publish, mesmo que o valor
      // enviado já esteja congelado, é confuso por si só. Segura aqui; ao
      // voltar (`publishing` cai pra `false` no `finally`), o efeito roda de
      // novo e recupera qualquer contagem que tenha mudado enquanto esperava.
      if (this.publishing()) return;
      if (teams === this.kocPlanFor()) return;
      untracked(() => this.reproposeKocPlan());
    });
  }

  protected retryLoad(): void {
    this.loading.set(true);
    void this.load(this.id(), this.catId());
  }

  private async load(tid: string, cid: string): Promise<void> {
    this.loadFailed.set(false);
    try {
      const [tournament, allInscriptions] = await Promise.all([getTournament(tid), listInscriptions(tid)]);
      this.tournament.set(tournament);
      const eligible = allInscriptions.filter((i) => i.categoryId === cid && isBracketEligible(i));
      this.eligible.set(eligible);
      this.ratings.set(
        await fetchAthleteRatings(
          eligible.flatMap((i) => i.participants.map((p) => p.uid)),
          tournamentSportToLevelSportCode(tournament?.sportId),
        ),
      );
      const cat = tournament?.categories.find((c) => c.id === cid) ?? null;
      const savedFormat = bracketFormatFromSaved(cat?.bracketFormat);
      if (savedFormat) this.format.set(savedFormat);
      if (cat) {
        // A categoria guarda "duplas por grupo" (wizard de criação); a tela
        // trabalha em nº de grupos. A largada é a mesma conta de sempre.
        const per = Math.max(2, cat.teamsPerGroup);
        this.groupCountChoice.set(Math.max(1, Math.ceil(eligible.length / per)));
        this.qualifiersPerGroup.set(Math.min(Math.max(1, cat.qualifiersPerGroup), this.maxQualifiers()));
        // Sem clamp: total maior que as inscritas fica à vista e bloqueia com
        // o motivo, em vez de a tela trocar o formato da categoria em silêncio.
        this.overallQualifiers.set(cat.overallQualifiers ?? 0);
        // Vagas extras: o que a chave publicada gravou, senão a categoria. Q
        // gravado é N + 1; sem conferir se fecha com os grupos de agora — uma
        // combinação que não fecha fica à vista com o motivo, como acima.
        const extra = this.overallQualifiers() > 0 ? 0 : effectiveExtraQualifiers(cat);
        if (extra > 0) {
          const place = effectiveQualifiersPerGroup(cat);
          this.extraMode.set(true);
          this.extraChoice.set({ qualifiersPerGroup: place, extraQualifiers: extra });
          this.qualifiersPerGroup.set(Math.min(Math.max(1, place - 1), this.maxQualifiers()));
        }
        this.kocMaxTeamsPerRound.set(kocClampMaxPerRound(cat.kocMaxTeamsPerRound));
        this.kocRoundDurationSec.set(cat.kocRoundDurationSec || KOC_DEFAULT_ROUND_DURATION_SEC);
        // Plano salvo só vale para a contagem com que foi montado; a tela
        // sempre repropõe e o organizador reconhece o que mudou.
        this.reproposeKocPlan();
      }
      this.redraw();
    } catch (error) {
      console.warn('Gerar chave: falha ao carregar as inscrições', error);
      this.loadFailed.set(true);
    } finally {
      this.loading.set(false);
    }
  }

  protected setFormat(f: BracketFormat): void {
    this.format.set(f);
    this.feedback.set(null);
    if (f === 'groups_knockout') this.redraw();
  }

  /** Repropõe do zero com a contagem atual. É o botão "Refazer proposta" e
   *  também o que roda sozinho quando as inscritas mudam. */
  protected reproposeKocPlan(): void {
    const teams = this.eligible().length;
    const previous = this.kocPlanFor();
    this.kocPlanFor.set(teams);
    this.kocPlanChanged.set(previous > 0 && previous !== teams);
    this.kocPhases.set(
      kocProposePhasePlan(teams, this.kocMaxTeamsPerRound(), this.kocRoundDurationSec()),
    );
  }

  /** Ligado quando a reproposta aconteceu porque a CONTAGEM mudou — não quando
   *  o organizador clicou em "Refazer proposta" nem na primeira montagem. */
  protected readonly kocPlanChanged = signal(false);

  protected bumpKocMaxPerRound(delta: number): void {
    this.kocMaxTeamsPerRound.update((v) => kocClampMaxPerRound(v + delta));
    this.reproposeKocPlan();
  }

  protected bumpKocDuration(delta: number): void {
    this.kocRoundDurationSec.update((v) => Math.min(
      KOC_MAX_ROUND_DURATION_SEC,
      Math.max(KOC_MIN_ROUND_DURATION_SEC, v + delta * 300),
    ));
    this.reproposeKocPlan();
  }

  /** Quantas duplas ENTRAM nesta fase. `0` quando o índice não existe — os
   *  chamadores tratam isso como "não dá para oferecer nada aqui". */
  private kocPhaseField(index: number): number {
    const phase = this.kocPhases()[index];
    if (!phase) return 0;
    return phase.bracketSizes.reduce((a, b) => a + b, 0);
  }

  protected kocBracketOptions(index: number): number[] {
    if (!this.kocPhases()[index]) return [];
    return kocBracketCountOptions(this.kocPhaseField(index), this.kocMaxTeamsPerRound());
  }

  /** Aplica a edição de uma fase. `kocApplyPhaseEdit` pode devolver `[]` quando
   *  a cascata não fecha (ex.: 5 duplas com teto 4) — mesma convenção de "não
   *  dá para montar" da proposta, tratada pelo mesmo bloco do template. */
  protected editKocPhase(index: number, patch: KocPhasePatch): void {
    this.kocPhases.update((plan) =>
      kocApplyPhaseEdit(plan, index, patch, this.kocMaxTeamsPerRound()),
    );
  }

  /** `kocApplyPhaseEdit` não clampa `durationSec` (só quem chama sabe o
   *  intervalo aceitável — o mesmo motivo por que `bumpKocDuration` clampa o
   *  padrão global). Sem isso o botão "−" desceria a bateria a zero e depois
   *  ao negativo, e `parseKocPhases` derruba o plano INTEIRO quando salvo. */
  protected bumpKocPhaseDuration(index: number, delta: number): void {
    const phase = this.kocPhases()[index];
    if (!phase) return;
    const durationSec = Math.min(
      KOC_MAX_ROUND_DURATION_SEC,
      Math.max(KOC_MIN_ROUND_DURATION_SEC, phase.durationSec + delta * 300),
    );
    this.editKocPhase(index, { durationSec });
  }

  /**
   * A última fase ainda comporta uma final embaixo dela?
   *
   * Só a última chega aqui com `qualifiersPerRound` 0 — as outras já classificam
   * alguém e nunca passam por esta pergunta. Quando dá, a linha da final ganha o
   * stepper de "Classificam" com `pódio` no zero, e é por ele que um campo de 6
   * se parte em classificatória + final.
   */
  protected kocFinalIsSplittable(index: number): boolean {
    const plan = this.kocPhases();
    if (!plan[index] || index !== plan.length - 1) return false;
    return kocCanSplitFinal(this.kocPhaseField(index));
  }

  /**
   * Um degrau no "Classificam" da fase.
   *
   * Saindo do zero (a final, que não classifica ninguém) o primeiro clique NÃO
   * é +1: uma classificada só deixaria a fase seguinte abaixo do piso, e a
   * cascata de `kocApplyPhaseEdit` colapsaria na hora de volta para rodada
   * única — o botão pareceria quebrado. Vai direto para `kocSplitFinalQualifiers`.
   */
  protected bumpKocPhaseQualifiers(index: number, delta: number): void {
    const phase = this.kocPhases()[index];
    if (!phase) return;
    const qualifiersPerRound = phase.qualifiersPerRound === 0 && delta > 0
      ? kocSplitFinalQualifiers(this.kocPhaseField(index))
      : phase.qualifiersPerRound + delta;
    this.editKocPhase(index, { qualifiersPerRound });
  }

  /**
   * Um degrau no "Baterias" da fase.
   *
   * Na final de um campo de 6 o primeiro + também colapsava: forçar 1
   * classificada com 2 baterias manda só 2 duplas adiante (abaixo do piso) e
   * a cascata volta pra rodada única. O salto usa `kocSplitFinalMinRounds`
   * (3 no campo de 6) — daí o + sobe até o teto (5).
   */
  protected bumpKocPhaseRounds(index: number, delta: number): void {
    const phase = this.kocPhases()[index];
    if (!phase) return;
    const field = this.kocPhaseField(index);
    if (phase.qualifiersPerRound === 0 && delta > 0 && this.kocFinalIsSplittable(index)) {
      const roundsPerBracket = Math.min(
        kocMaxRoundsPerBracketFor(field, 1),
        Math.max(kocSplitFinalMinRounds(field), phase.roundsPerBracket + delta),
      );
      this.editKocPhase(index, { roundsPerBracket, qualifiersPerRound: 1 });
      return;
    }
    this.editKocPhase(index, { roundsPerBracket: phase.roundsPerBracket + delta });
  }

  /** Quantas duplas a fase seguinte recebe. `null` na final. */
  protected kocPhasePasses(index: number): number | null {
    const plan = this.kocPhases();
    const phase = plan[index];
    if (!phase || index === plan.length - 1) return null;
    return phase.bracketSizes.length * phase.roundsPerBracket * phase.qualifiersPerRound;
  }

  /** A mesma regra que o aviso de divergência do chaveamento usa — os dois
   *  chamam `kocPhaseLabelAt` para um "Semifinal" renomeado aqui não ficar
   *  calado lá. */
  protected kocPhaseTitle(index: number): string {
    return kocPhaseLabelAt(index, this.kocPhases().length);
  }

  protected readonly kocTotals = computed(() =>
    kocPlanTotals(this.kocPhases(), 1),
  );

  protected kocDurationLabel(): string {
    return `${Math.round(this.kocRoundDurationSec() / 60)} min`;
  }

  protected kocPhaseDurationLabel(index: number): string {
    const phase = this.kocPhases()[index];
    return phase ? `${Math.round(phase.durationSec / 60)} min` : '—';
  }

  protected bumpGroupCount(delta: number): void {
    this.setGroupFormat(this.groupCount() + delta, this.qualifiersPerGroup());
  }

  protected bumpQualifiers(delta: number): void {
    this.qualifiersPerGroup.update((v) => Math.min(Math.max(v + delta, 1), this.maxQualifiers()));
  }

  /** Troca entre "por grupo" e "melhores campanhas". Ao ligar, parte do maior
   *  total que ainda elimina metade das duplas; ligar de novo não mexe no total
   *  já escolhido. */
  protected setOverallMode(overall: boolean): void {
    if (!overall) this.extraMode.set(false);
    if (overall === (this.overallQualifiers() > 0)) return;
    this.overallQualifiers.set(overall ? defaultOverallQualifiers(this.eligible().length) : 0);
    this.feedback.set(null);
  }

  /** Liga "N por grupo + os melhores X-ésimos". Parte da combinação com o
   *  mesmo N do stepper por grupo; sem ela, da primeira que fecha a chave.
   *  Ligar de novo não mexe na combinação já escolhida. */
  protected setExtraMode(): void {
    this.overallQualifiers.set(0);
    this.feedback.set(null);
    if (this.extraMode()) return;
    this.extraMode.set(true);
    const options = this.extraOptions();
    const sameDirect = options.find((o) => o.qualifiersPerGroup - 1 === this.qualifiersPerGroup());
    this.extraChoice.set(sameDirect ?? options[0] ?? { qualifiersPerGroup: 0, extraQualifiers: 0 });
  }

  protected setExtraChoice(choice: ExtraQualifiersChoice): void {
    this.extraChoice.set(choice);
    this.qualifiersPerGroup.set(Math.min(Math.max(1, choice.qualifiersPerGroup - 1), this.maxQualifiers()));
    this.feedback.set(null);
  }

  protected isExtraChoice(choice: ExtraQualifiersChoice): boolean {
    const current = this.extraChoice();
    return current.qualifiersPerGroup === choice.qualifiersPerGroup && current.extraQualifiers === choice.extraQualifiers;
  }

  /** Trocar o nº de grupos muda o X que fecha a chave: mantém o mesmo N se
   *  ainda houver combinação para ele, senão a primeira que fecha. */
  private refitExtraChoice(): void {
    if (!this.extraMode()) return;
    const options = this.extraOptions();
    if (options.some((o) => this.isExtraChoice(o))) return;
    const samePlace = options.find((o) => o.qualifiersPerGroup === this.extraChoice().qualifiersPerGroup);
    this.extraChoice.set(samePlace ?? options[0] ?? { qualifiersPerGroup: 0, extraQualifiers: 0 });
  }

  protected setOverallQualifiers(total: number): void {
    this.overallQualifiers.set(total);
    this.feedback.set(null);
  }

  /** Um clique numa sugestão (ou na correção do erro) troca os dois números. */
  protected applyGroupFormat(choice: GroupFormatChoice): void {
    this.setGroupFormat(choice.groupCount, choice.qualifiersPerGroup);
  }

  /** Mais grupos = grupos menores, e o teto de classificados desce junto (grupo
   *  de 3 não classifica 3) — re-clampa, senão o servidor recusa com
   *  "group_too_small". Trocar o nº de grupos refaz o sorteio da prévia. */
  private setGroupFormat(groupCount: number, qualifiersPerGroup: number): void {
    const before = this.groupCount();
    this.groupCountChoice.set(Math.min(Math.max(groupCount, 1), this.maxGroups()));
    this.qualifiersPerGroup.set(Math.min(Math.max(qualifiersPerGroup, 1), this.maxQualifiers()));
    this.feedback.set(null);
    if (this.groupCount() !== before) {
      this.refitExtraChoice();
      this.redraw();
    }
  }

  /** Rostos da inscrição — todos os atletas do elenco (dupla = 2, equipe = até 5), igual à
   *  listagem de duplas da categoria. Inscrição cujo elenco ainda não resolveu perfil cai no
   *  rótulo da equipe com iniciais, sem foto: era exatamente o que a tela mostrava antes. */
  protected athletesOf(t: TournamentInscription): SeedAthlete[] {
    if (t.participants.length > 0) {
      return t.participants.slice(0, 5).map((p) => ({ name: p.name, initials: initialsOf(p.name), photoUrl: p.photoUrl }));
    }
    return [{ name: t.teamName, initials: initialsOf(t.teamName, ' / '), photoUrl: null }];
  }

  /** Contexto da foto ampliada: o que o organizador precisa ler pra confirmar quem é. */
  protected athleteMeta(t: TournamentInscription): string {
    return [this.category()?.name, t.teamName].filter(Boolean).join(' · ');
  }

  protected teamOf(teamId: string): TournamentInscription | null {
    return this.eligible().find((t) => t.teamId === teamId) ?? null;
  }

  protected scoreLabel(t: TournamentInscription): string {
    const score = this.scores().get(t.id);
    return score ? teamScoreLabel(score) : '—';
  }

  protected scoreHint(t: TournamentInscription): string {
    const score = this.scores().get(t.id);
    if (!score || score.points == null) return 'Pontuação indisponível — atleta sem nível informado';
    const base = `Pontuação de nível: ${score.points} de 10`;
    return score.rating == null ? base : `${base} · rating técnico ${Math.round(score.rating)}`;
  }

  protected levelsOf(t: TournamentInscription): string {
    const score = this.scores().get(t.id);
    return score ? teamLevelsSummary(score) : 'Nível não informado';
  }

  /** Sugestão de semeadura pela força declarada: maior pontuação primeiro, rating como
   *  desempate, duplas sem nível no fim. Só reordena a lista — o organizador ainda ajusta
   *  arrastando ou com as setas antes de publicar. */
  protected sortByLevel(): void {
    if (!this.canSortByLevel()) return;
    const scores = this.scores();
    const fallback: TeamLevelScore = { points: null, members: [], rating: null };
    this.eligible.update((list) =>
      // `sort` do JS é estável (ES2019+): duplas empatadas mantêm a ordem atual da tela.
      [...list].sort((a, b) => compareTeamLevelDesc(scores.get(a.id) ?? fallback, scores.get(b.id) ?? fallback)),
    );
    this.redraw();
  }

  /** Nova ordem aleatória para a lista de semeadura. Sorteia de novo quando o resultado
   *  sai idêntico ao atual (com 2 duplas isso é 50% das vezes) — o clique sempre mostra
   *  uma ordem diferente. Esgotado o teto (chance desprezível), gira a lista uma posição,
   *  que com 2+ duplas nunca repete a ordem. */
  protected shuffleTeams(): void {
    if (!this.canShuffle()) return;
    const current = this.eligible();
    let next = shuffled(current);
    for (let attempt = 1; attempt < SHUFFLE_MAX_ATTEMPTS && sameOrder(next, current); attempt++) {
      next = shuffled(current);
    }
    if (sameOrder(next, current)) next = [...current.slice(1), current[0]!];
    this.eligible.set(next);
    this.redraw();
  }

  protected move(index: number, delta: number): void {
    this.eligible.update((list) => {
      const next = [...list];
      const target = index + delta;
      if (target < 0 || target >= next.length) return list;
      const [item] = next.splice(index, 1);
      next.splice(target, 0, item!);
      return next;
    });
    this.redraw();
  }

  /** Reordena a lista de seeds pelo handle (HTML5 DnD). Só ativo com "Respeitar ordem
   *  de seeds" — sem seeds a ordem da tela não importa (o publish embaralha). */
  protected onDragStart(index: number, event: DragEvent): void {
    if (!this.useSeeds()) {
      event.preventDefault();
      return;
    }
    this.dragFrom.set(index);
    this.dragOver.set(index);
    event.dataTransfer?.setData('text/plain', String(index));
    if (event.dataTransfer) event.dataTransfer.effectAllowed = 'move';
    const row = (event.currentTarget as HTMLElement | null)?.closest('.og-seed-row');
    if (row instanceof HTMLElement && event.dataTransfer) {
      event.dataTransfer.setDragImage(row, 24, row.offsetHeight / 2);
    }
  }

  protected onListDragOver(event: DragEvent): void {
    if (this.dragFrom() == null) return;
    event.preventDefault();
    if (event.dataTransfer) event.dataTransfer.dropEffect = 'move';
  }

  protected onRowDragOver(index: number, event: DragEvent): void {
    if (this.dragFrom() == null) return;
    event.preventDefault();
    event.stopPropagation();
    if (event.dataTransfer) event.dataTransfer.dropEffect = 'move';
    if (this.dragOver() !== index) this.dragOver.set(index);
  }

  protected onRowDragLeave(index: number, event: DragEvent): void {
    const related = event.relatedTarget;
    if (related instanceof Node && (event.currentTarget as Node).contains(related)) return;
    if (this.dragOver() === index) this.dragOver.set(null);
  }

  protected onDrop(targetIndex: number, event: DragEvent): void {
    event.preventDefault();
    event.stopPropagation();
    const from = this.dragFrom();
    this.dragFrom.set(null);
    this.dragOver.set(null);
    if (from == null || from === targetIndex || !this.useSeeds()) return;
    this.eligible.update((list) => {
      if (from < 0 || from >= list.length || targetIndex < 0 || targetIndex >= list.length) return list;
      const next = [...list];
      const [item] = next.splice(from, 1);
      next.splice(targetIndex, 0, item!);
      return next;
    });
    this.redraw();
  }

  protected onDragEnd(): void {
    this.dragFrom.set(null);
    this.dragOver.set(null);
  }

  /** Snake draft — espelha `distributeTeamsIntoGroups` (Flutter). */
  protected redraw(): void {
    const teams = this.eligible();
    const groupCount = this.groupCount();
    if (teams.length === 0) {
      this.groups.set([]);
      return;
    }
    const ordered = this.useSeeds()
      ? teams.map((t) => t.teamId!)
      : shuffled(teams.map((t) => t.teamId!));
    const withShuffledTail = this.useSeeds()
      ? [...ordered.slice(0, groupCount), ...shuffled(ordered.slice(groupCount))]
      : ordered;

    const buckets: string[][] = Array.from({ length: groupCount }, () => []);
    for (let i = 0; i < withShuffledTail.length; i++) {
      const round = Math.floor(i / groupCount);
      const posInRound = i % groupCount;
      const groupIndex = round % 2 === 0 ? posInRound : groupCount - 1 - posInRound;
      buckets[groupIndex]!.push(withShuffledTail[i]!);
    }
    this.groups.set(buckets.map((teamIds, i) => ({ id: String.fromCharCode(65 + i), teamIds })));
  }

  protected teamNameOf(teamId: string): string {
    return this.eligible().find((t) => t.teamId === teamId)?.teamName ?? teamId;
  }

  protected primaryAction(): void {
    void (this.promoteAllMode() ? this.promoteAll() : this.publish());
  }

  /** Callable da promoção. Campo, e não o import direto, para o spec trocar sem Firebase. */
  private readonly promoteQualifiersCall: typeof promoteQualifiers = promoteQualifiers;

  /** Qualify com vaga para todos: não há chave, todos os inscritos vão para a principal. */
  protected async promoteAll(): Promise<void> {
    const cat = this.category();
    // O torneio carregado nesta tela (o mesmo de `id()` depois do `load`).
    const tid = this.tournament()?.id;
    if (!cat || !tid || this.publishing()) return;
    this.publishing.set(true);
    this.feedback.set(null);
    try {
      const result = await this.promoteQualifiersCall({ tournamentId: tid, categoryId: cat.id, promoteAll: true });
      this.feedback.set({ ok: true, message: `Todos classificados — ${result.created} duplas levadas à chave principal.` });
      // Com `promoteAll` o servidor grava o qualify como `completed`: reflete aqui na hora, senão
      // o botão seguia habilitado até recarregar a tela (o torneio desta tela não é o do contexto).
      if (result.decided) this.markCategoryCompleted(cat.id);
      // O `bracketStatus` do qualify vira `completed` no doc: sem recarregar, as telas da
      // principal seguiam em "Aguardando…" até um refresh manual (mesmo do `promote()` da chave).
      await this.ctx.reloadTournaments();
    } catch (e) {
      const err = e as { message?: string };
      this.feedback.set({ ok: false, message: err.message || 'Falha ao classificar os inscritos.' });
    } finally {
      this.publishing.set(false);
    }
  }

  private markCategoryCompleted(categoryId: string): void {
    this.tournament.update((t) =>
      t
        ? {
            ...t,
            categories: t.categories.map((c) => (c.id === categoryId ? { ...c, bracketStatus: 'completed' } : c)),
          }
        : t,
    );
  }

  protected async publish(force = false): Promise<void> {
    const cat = this.category();
    const tid = this.id();
    if (!cat || !tid || this.publishing()) return;
    this.publishing.set(true);
    this.feedback.set(null);
    try {
      // Sempre envia a ordem: com seeds respeitados, a ordem da tela; sem, um
      // embaralhamento novo — senão SE/DE caíam na ordem de inscrição do
      // servidor e o "sorteio 100% aleatório" prometido no toggle não existia.
      const ordered = this.eligible().map((t) => t.teamId!);
      const seeds = this.useSeeds() ? ordered : shuffled(ordered);
      // Snapshot único: `kocPhases()`/`kocMaxTeamsPerRound()` são sinais ao
      // vivo, e o `await` do save abaixo dá tempo pro efeito de reproposta
      // (inscrições mudando em tempo real) trocá-los no meio do caminho. Ler
      // de novo pro payload da geração arriscaria gravar um plano na
      // categoria e gerar a chave com outro — a mesma falha que o contrato do
      // dispatch pede pra evitar, só que por uma porta diferente (dois reads
      // em vez de um save que falha).
      const isQualify = this.qualifyLink() != null;
      const kocPlan = !isQualify && this.format() === 'king_of_court'
        ? {
            phases: this.kocPhases(),
            maxTeamsPerRound: this.kocMaxTeamsPerRound(),
            roundDurationSec: this.kocRoundDurationSec(),
          }
        : null;
      if (kocPlan) {
        // Grava ANTES de gerar: o sorteio ao vivo lê o plano do doc da
        // categoria, e quem sorteia depois precisa achar o mesmo formato. Se
        // isto lançar (categoria desconhecida — Task 6), o catch abaixo pega,
        // mostra no feedback e a geração nem roda: publicar a chave sem o
        // plano gravado deixaria o sorteio ao vivo futuro sem formato.
        await saveKocPhasePlan(tid, cat.id, kocPlan.phases, kocPlan.maxTeamsPerRound);
      }
      const result = await generateCategoryBracket({
        tournamentId: tid,
        categoryId: cat.id,
        format: isQualify ? QUALIFY_BRACKET_FORMAT : this.format(),
        seeds,
        ...(!isQualify && this.format() === 'groups_knockout' ? { groupsPreview: this.groups(), bracketConfig: this.groupsBracketConfig() } : {}),
        // `resolveKocConfig` prefere `bracketConfig` ao doc da categoria: é o
        // que faz a escolha desta tela valer numa categoria que não é KOTC.
        // Mesmo snapshot gravado acima — nunca um segundo read dos sinais.
        ...(kocPlan ? { bracketConfig: kocPlan } : {}),
        force,
      });
      this.feedback.set({ ok: true, message: `Chave publicada — ${result.matchCount} jogos gerados. Redirecionando…` });
      this.ctx.selectTournament(tid);
      this.ctx.selectCategory(cat.id);
      await this.ctx.reloadMatches();
      setTimeout(() => void this.router.navigate(['/painel/eventos', tid, 'categorias', cat.id, 'chave']), 900);
    } catch (e) {
      const err = e as { message?: string; details?: { reason?: string } };
      // Recusas do qualify (`qualify_not_needed`, `main_bracket_published`, `qualify_pending`)
      // chegam com a mensagem pronta do servidor e caem no feedback abaixo, como as demais.
      // O servidor recusa a regeração quando já há resultados; a confirmação extra passa pelo
      // diálogo do painel (o overlay de "Sorteando…" já saiu de cena aqui, então não se
      // sobrepõem) e o "sim" refaz a chamada com force.
      if (err.details?.reason === 'bracket_has_results' && !force) {
        this.publishing.set(false);
        this.regenPending.set(true);
        return;
      }
      this.feedback.set({ ok: false, message: extraQualifiersErrorMessage(e) ?? (err.message || 'Falha ao publicar a chave.') });
    } finally {
      this.publishing.set(false);
    }
  }

  /** `overallQualifiers` só vai no modo "melhores campanhas"; por grupo o
   *  payload é o de sempre. O por grupo segue junto nos dois modos — o servidor
   *  decide o que gravar de compatibilidade. No modo de vagas extras vão Q (a
   *  colocação delas, N + 1) e X, os mesmos campos que o servidor grava. */
  private groupsBracketConfig(): { qualifiersPerGroup: number; overallQualifiers?: number; extraQualifiers?: number } {
    const overall = this.overallQualifiers();
    if (overall > 0) return { qualifiersPerGroup: this.qualifiersPerGroup(), overallQualifiers: overall };
    const extra = this.planExtraQualifiers();
    if (extra > 0) return { qualifiersPerGroup: this.planQualifiersPerGroup(), extraQualifiers: extra };
    return { qualifiersPerGroup: this.qualifiersPerGroup() };
  }

  protected confirmRegen(): void {
    this.regenPending.set(false);
    void this.publish(true);
  }

  protected cancel(): void {
    void this.router.navigate(['/painel/eventos', this.id(), 'categorias', this.catId()]);
  }
}
