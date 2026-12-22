import type { ScoringProfile } from '@nexago/sports';
import {
  describeGroupSizes,
  extraQualifiersShortLabel,
  knockoutPhaseLabel,
  planGroupsKnockout,
} from '../../data/groups-knockout-plan';
import { hasKobOwnScoring, kobPlanLine } from '../../data/kob-plan-summary';
import {
  BEST_OF_LABEL,
  BRACKET_SYSTEM_DESCRIPTION,
  categoryUnitLabel,
  kobTitle,
  type TournamentCategoryDraft,
} from '../../data/tournament-create.model';

/** "Estrutura prevista" do resumo do construtor de categoria: duas linhas que respondem
 *  "como essa categoria vai rodar se lotar?". É prévia — a chave de verdade nasce no
 *  servidor com as inscritas confirmadas. */
export interface CategoryStructureSummary {
  title: string;
  detail: string;
}

/** Menor tamanho de grupo que o construtor aceita (o stepper de "por grupo" vai de 2 a 8). */
const MIN_TEAMS_PER_GROUP = 2;

function nextPowerOfTwo(n: number): number {
  let size = 1;
  while (size < n) size *= 2;
  return size;
}

/** Fases de uma eliminatória de `bracketSize` posições, da primeira até a final. */
function knockoutPhaseLabels(bracketSize: number): string[] {
  const labels: string[] = [];
  for (let slots = bracketSize / 2; slots >= 1; slots /= 2) {
    labels.push(slots === 1 ? 'Final' : knockoutPhaseLabel(slots));
  }
  return labels;
}

function groupsKnockoutSummary(c: TournamentCategoryDraft): CategoryStructureSummary {
  const unit = categoryUnitLabel(c);
  // Mesma conta de grupos do sorteio (`groupCapacities` no servidor): ⌈vagas ÷ por grupo⌉.
  const groupCount = Math.max(1, Math.ceil(c.spots / Math.max(MIN_TEAMS_PER_GROUP, c.teamsPerGroup)));
  const plan = planGroupsKnockout(c.spots, groupCount, c.qualifiersPerGroup, c.overallQualifiers, c.extraQualifiers);
  const title = `${describeGroupSizes(plan.groupSizes)} ${unit}`;
  if (plan.issue) {
    return { title, detail: `Com ${c.spots} ${unit}, a conta não fecha o mata-mata: ajuste vagas, grupos ou classificados.` };
  }
  const mode =
    c.overallQualifiers > 0
      ? 'melhores campanhas'
      : c.extraQualifiers > 0
        ? `${c.qualifiersPerGroup - 1} por grupo + ${extraQualifiersShortLabel(c.qualifiersPerGroup, c.extraQualifiers)}`
        : `${c.qualifiersPerGroup} por grupo`;
  const phases = plan.phases.map((p) => p.label).join(' → ');
  return { title, detail: `${plan.qualifiers} classificam (${mode}) · ${phases}` };
}

/** `null` no King of the Court: lá a estrutura é o plano de baterias, que o wizard já monta. */
export function categoryStructureSummary(c: TournamentCategoryDraft): CategoryStructureSummary | null {
  const unit = categoryUnitLabel(c);
  switch (c.bracketSystem) {
    case 'groupsThenKnockout':
      return groupsKnockoutSummary(c);
    case 'singleElimination':
      return {
        title: `${c.spots} ${unit} na chave`,
        detail: `Eliminação direta · ${knockoutPhaseLabels(nextPowerOfTwo(Math.max(2, c.spots))).join(' → ')}`,
      };
    case 'doubleElimination':
      return { title: `${c.spots} ${unit} na chave`, detail: 'Quem perde duas vezes está fora.' };
    case 'kingOfBeach':
      return { title: kobTitle(c.gender), detail: kobPlanLine(c.kob, c.gender) };
    case 'kingOfCourt':
      return null;
    default:
      return { title: `${c.spots} ${unit}`, detail: BRACKET_SYSTEM_DESCRIPTION[c.bracketSystem] };
  }
}

/** "Set único até 21 pts", "MD3 · sets até 21, decisivo até 15 · final MD5"… Sem perfil de
 *  placar (esporte que o painel não conhece) fica só o "melhor de". */
export function categorySetRulesLabel(c: TournamentCategoryDraft, scoring: ScoringProfile | null): string {
  const single = c.bestOf === 'singleSet';
  const parts: string[] = [];
  if (!scoring) {
    parts.push(BEST_OF_LABEL[c.bestOf]);
  } else if (scoring.kind === 'sets_points') {
    parts.push(
      single
        ? `Set único até ${scoring.setTarget} pts`
        : `${BEST_OF_LABEL[c.bestOf]} · sets até ${scoring.setTarget}, decisivo até ${scoring.decidingSetTarget}`,
    );
  } else {
    parts.push(BEST_OF_LABEL[c.bestOf], scoring.noAd ? 'sem vantagem' : 'com vantagem');
    if (!single) parts.push(`decisivo em ${scoring.decidingSet === 'super_tiebreak' ? 'super tie-break' : 'set completo'}`);
  }
  // O toggle "Mata-mata em MD3" só existe (e só vale) em categoria de set único.
  if (single && c.knockoutBestOf3) parts.push('mata-mata MD3');
  if (c.finalBestOf5) parts.push('final MD5');
  if (c.bracketSystem === 'kingOfBeach' && hasKobOwnScoring(c.kob)) parts.push('fases com placar próprio');
  return parts.join(' · ');
}

/** Teto de arrecadação da chave principal: vagas diretas × preço efetivo da inscrição. */
export function categoryMaxRevenueCents(c: TournamentCategoryDraft, priceCents: number): number {
  return c.spots * priceCents;
}
