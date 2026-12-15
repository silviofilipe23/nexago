import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import {
  COUNTING_MODE_LABEL,
  effectiveRankingPoints,
  type LeagueCreateDraft,
  type LeagueStageDraft,
} from '../../data/league-create.model';
import { SPORT_LABEL } from '../../data/tournament-create.model';

/** Colunas fixas do wizard de liga — o que cada passo resume ao lado do formulário. */

/** Destaque do valor numa linha do resumo (mesmas classes de `.og-step-summary-row dd`). */
export type LeagueAsideTone = 'win' | 'accent' | 'mono' | 'dim';

export interface LeagueAsideRow {
  label: string;
  value: string;
  tone?: LeagueAsideTone;
}

export interface LeagueAsideSummary {
  title: string;
  rows: LeagueAsideRow[];
}

/** Card do circuito como aparece no app (passo "Identidade"). */
export interface LeaguePreview {
  /** Arte do esporte; `null` vira gradiente. */
  coverUrl: string | null;
  sport: string;
  title: string;
  hasTitle: boolean;
  /** Organização e cidade-sede, quando há; senão o rótulo genérico do circuito. */
  subtitle: string;
}

const COUNTED_STAGES: Record<'best4Of6' | 'best3Of5', number> = { best4Of6: 4, best3Of5: 3 };
const POINTS = new Intl.NumberFormat('pt-BR');
const SHORT_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'short' });

function plural(n: number, one: string, many: string): string {
  return `${n} ${n === 1 ? one : many}`;
}

export function leaguePreview(d: LeagueCreateDraft): LeaguePreview {
  const title = d.name.trim();
  const city = d.city.trim();
  const place = city ? (d.state ? `${city}, ${d.state}` : city) : '';
  const subtitle = [d.organizationName.trim(), place].filter(Boolean).join(' · ');
  return {
    coverUrl: tournamentCoverOrDefault(null, d.sport),
    sport: SPORT_LABEL[d.sport],
    title: title || 'Nome da liga',
    hasTitle: title.length > 0,
    subtitle: subtitle || 'Circuito oficial · Ranking anual',
  };
}

/** Etapas que somam ranking: as planejadas menos a Grande Final, quando há uma. */
export function qualifyingStagesCount(d: LeagueCreateDraft): number {
  return d.grandFinalEnabled && d.plannedStagesCount > 1 ? d.plannedStagesCount - 1 : d.plannedStagesCount;
}

/** Passo "Temporada". */
export function seasonSummary(d: LeagueCreateDraft): LeagueAsideSummary {
  const qualifying = qualifyingStagesCount(d);
  const hasFinal = d.grandFinalEnabled && d.plannedStagesCount > 1;
  return {
    title: plural(d.plannedStagesCount, 'etapa planejada', 'etapas planejadas'),
    rows: [
      { label: 'Grande Final', value: d.grandFinalEnabled ? 'Incluída' : 'Não incluída', tone: d.grandFinalEnabled ? 'win' : 'dim' },
      { label: 'Etapas classificatórias', value: hasFinal ? `${plural(qualifying, 'etapa', 'etapas')} + Final` : plural(qualifying, 'etapa', 'etapas') },
    ],
  };
}

/** Teto de pontos de um atleta: campeão em todas as etapas que contam. Estimativa — a CF
 *  `league-ranking.ts` soma o resultado real de cada etapa pela mesma regra de contagem. */
export function maxRankingPoints(d: LeagueCreateDraft): number {
  const champion = effectiveRankingPoints(d)['1'] ?? 0;
  const qualifying = qualifyingStagesCount(d);
  const counted = d.countingStagesMode === 'allStages' ? qualifying : Math.min(COUNTED_STAGES[d.countingStagesMode], qualifying);
  return champion * counted;
}

/** Passo "Ranking & Grande Final". */
export function rankingSummary(d: LeagueCreateDraft): LeagueAsideSummary {
  const champion = effectiveRankingPoints(d)['1'] ?? 0;
  const rows: LeagueAsideRow[] = [
    { label: 'Campeão por etapa', value: `${POINTS.format(champion)} pts`, tone: 'mono' },
    { label: 'Pontuação máxima', value: `${POINTS.format(maxRankingPoints(d))} pts`, tone: 'accent' },
    d.grandFinalEnabled
      ? { label: 'Grande Final', value: `Top ${d.grandFinalSpots} do ranking`, tone: 'win' }
      : { label: 'Grande Final', value: 'Sem Grande Final', tone: 'dim' },
  ];
  if (d.grandFinalEnabled && d.wildcardEnabled) {
    rows.push({ label: 'Convites', value: `+${plural(d.wildcardSpots, 'vaga', 'vagas')}` });
  }
  return { title: COUNTING_MODE_LABEL[d.countingStagesMode], rows };
}

/** Etapa com local e data nasce como torneio publicado junto com a liga. */
export function isStageDefined(s: LeagueStageDraft): boolean {
  return s.locationName.trim().length > 0 && s.startAt != null;
}

export function stageDisplayName(s: LeagueStageDraft): string {
  return s.name.trim() || (s.isGrandFinal ? 'Grande Final' : `Etapa ${s.order}`);
}

export function stageDateLabel(s: LeagueStageDraft): string {
  if (!s.startAt) return 'Data a definir';
  const start = SHORT_DATE.format(s.startAt);
  if (!s.endAt || s.endAt.getTime() === s.startAt.getTime()) return start;
  return `${start} – ${SHORT_DATE.format(s.endAt)}`;
}

/** Linha de apoio da etapa no calendário: local · datas · situação ao publicar. */
export function stageMetaLabel(s: LeagueStageDraft): string {
  const status = isStageDefined(s) ? 'Publicada com a liga' : 'Planejada';
  return [s.locationName.trim() || 'Local a definir', stageDateLabel(s), status].join(' · ');
}

/** Passo "Etapas da temporada". O total é o maior entre o planejado e o já no calendário. */
export function calendarSummary(d: LeagueCreateDraft): LeagueAsideSummary {
  const total = Math.max(d.plannedStagesCount, d.stages.length);
  const defined = d.stages.filter(isStageDefined).length;
  const open = total - defined;
  return {
    title: `${d.stages.length} de ${plural(total, 'etapa', 'etapas')}`,
    rows: [
      { label: 'Etapas definidas', value: plural(defined, 'etapa', 'etapas'), tone: defined > 0 ? 'win' : 'dim' },
      { label: 'Em aberto', value: plural(open, 'etapa', 'etapas') },
    ],
  };
}

/** Editor de etapa: como ela nasce na publicação. Nome vazio segue a regra do publish.
 *  `incompleteLabel` é o que a etapa sem local/data vira: no wizard da liga ela fica planejada;
 *  em "Nova etapa" (liga já publicada) ela não publica, então o rótulo diz o que falta. */
export function stageStatusSummary(s: LeagueStageDraft, leagueName: string, incompleteLabel = 'Planejada (pendente)'): LeagueAsideSummary {
  const defined = isStageDefined(s);
  return {
    title: s.name.trim() || `${leagueName.trim() || 'Liga'} · Etapa ${s.order}`,
    rows: [
      { label: 'Situação ao publicar', value: defined ? 'Torneio publicado' : incompleteLabel, tone: defined ? 'win' : 'dim' },
      { label: 'Tipo', value: s.isGrandFinal ? 'Grande Final' : 'Etapa classificatória', tone: s.isGrandFinal ? 'accent' : undefined },
    ],
  };
}

/** Etapa já marcada como Grande Final — uma liga tem no máximo uma. `exceptId` ignora a
 *  etapa em edição: reabrir a própria final não pode travar o switch dela. */
export function existingGrandFinalStage(stages: readonly LeagueStageDraft[], exceptId?: string): LeagueStageDraft | null {
  return stages.find((s) => s.isGrandFinal && s.id !== exceptId) ?? null;
}

/** Quantas etapas do calendário estão marcadas como Grande Final. */
export function grandFinalStagesCount(stages: readonly LeagueStageDraft[]): number {
  return stages.filter((s) => s.isGrandFinal).length;
}

const GRAND_FINAL_TOGGLE_DESC = 'Fecha a temporada — recebe os classificados do ranking.';

/** Descrição do switch "É a Grande Final": com a final já definida na liga, diz qual é. */
export function grandFinalToggleDesc(existing: LeagueStageDraft | null): string {
  if (!existing) return GRAND_FINAL_TOGGLE_DESC;
  return `Esta liga já tem uma Grande Final: ${existing.name.trim() || `Etapa ${existing.order}`}.`;
}
