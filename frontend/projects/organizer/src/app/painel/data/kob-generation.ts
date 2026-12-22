/** Rei/Rainha da Praia: montagem dos grupos antes de publicar. Divide os atletas pagos em
 *  serpentina, deixa mover de grupo, confere as regras do servidor e conta os jogos que vão
 *  nascer. Funções puras; quem grava é `generateCategoryBracket`. */

import { doublesRotation, gamesPerAthlete, kobGroupSizes, kobSerpentineGroups, type KobGroup } from '@nexago/king-of-beach';
import { kobErrorDetails } from './kob';
import { kobWords, type KobWordGender } from './kob-words';
import { friendlyPrizeDrawError } from './prize-draw-errors';
import { KOB_MAX_GROUP_SIZE, KOB_MIN_GROUP_SIZE, type KobDraftConfig } from './tournament-create.model';

export interface KobGenerationDraft {
  sizes: number[];
  groups: KobGroup[];
  /** Quantos vão à segunda fase; 0 = sem segunda fase (só com um grupo). */
  qualifiers: number;
}

export interface KobRoundPreview {
  round: number;
  sideA: string;
  sideB: string;
  sitsOut: string[];
}

export interface KobPlanRow {
  label: string;
  detail: string;
  games: number;
}

/** Os grupos são "A".."Z", como no servidor. */
const MAX_GROUP_COUNT = 26;
const SIZE_RANGE = `${KOB_MIN_GROUP_SIZE} a ${KOB_MAX_GROUP_SIZE}`;

const range = (from: number, to: number): number[] => Array.from({ length: Math.max(0, to - from + 1) }, (_, i) => from + i);

export function isKobGroupSize(size: number): boolean {
  return Number.isInteger(size) && size >= KOB_MIN_GROUP_SIZE && size <= KOB_MAX_GROUP_SIZE;
}

function athletesLabel(count: number): string {
  return `${count} ${count === 1 ? 'atleta' : 'atletas'}`;
}

function groupsLabel(count: number): string {
  return `${count} ${count === 1 ? 'grupo' : 'grupos'}`;
}

/** Jogos do rodízio; 0 quando o grupo está fora do tamanho aceito. */
export function kobGroupGames(size: number): number {
  return isKobGroupSize(size) ? doublesRotation(size).length : 0;
}

// ── Divisão ───────────────────────────────────────────────────────────────────

/** O máximo de grupos que fecha com os pagos (grupos de 4, o menor tamanho). */
export function maxKobGroupCount(athletes: number): number {
  return Math.min(MAX_GROUP_COUNT, Math.max(1, Math.floor(athletes / KOB_MIN_GROUP_SIZE)));
}

/** Divisão mais parelha mesmo quando não fecha: a tela mostra os grupos e diz por quê. */
function evenSizes(athletes: number, groupCount: number): number[] {
  const base = Math.floor(athletes / groupCount);
  const larger = athletes % groupCount;
  return Array.from({ length: groupCount }, (_, i) => (i < larger ? base + 1 : base));
}

/** Opções de classificados, em ordem; o 0 é "sem segunda fase". */
export function kobQualifierOptions(athletes: number, groupCount: number): number[] {
  const cuts = range(KOB_MIN_GROUP_SIZE, Math.min(KOB_MAX_GROUP_SIZE, athletes - 1));
  return groupCount === 1 ? [0, ...cuts] : cuts;
}

/** Mantém a escolha se ela ainda vale; senão, a maior opção abaixo dela (ou a menor). */
export function clampKobQualifiers(qualifiers: number, athletes: number, groupCount: number): number {
  const options = kobQualifierOptions(athletes, groupCount);
  if (options.includes(qualifiers)) return qualifiers;
  const cuts = options.filter((option) => option > 0);
  return cuts.filter((option) => option < qualifiers).at(-1) ?? cuts[0] ?? 0;
}

/** Serpentina do zero, na ordem de semeadura recebida. */
export function redistributeKobGroups(teamIds: readonly string[], groupCount: number, qualifiers: number): KobGenerationDraft {
  const count = Math.min(Math.max(1, groupCount), maxKobGroupCount(teamIds.length));
  const sizes = evenSizes(teamIds.length, count);
  return {
    sizes,
    groups: kobSerpentineGroups(teamIds, sizes),
    qualifiers: clampKobQualifiers(qualifiers, teamIds.length, count),
  };
}

/** A quantidade planejada quando ela fecha; senão a mais próxima, de preferência com menos grupos. */
function closestGroupCount(athletes: number, planned: number): number {
  const closing = range(1, maxKobGroupCount(athletes)).filter((count) => kobGroupSizes(athletes, count) !== null);
  return closing.filter((count) => count <= planned).at(-1) ?? closing[0] ?? 1;
}

/** Proposta inicial da tela. `null` com menos de 4 pagos. */
export function proposeKobGeneration(paidTeamIds: readonly string[], planned: KobDraftConfig): KobGenerationDraft | null {
  if (paidTeamIds.length < KOB_MIN_GROUP_SIZE) return null;
  return redistributeKobGroups(paidTeamIds, closestGroupCount(paidTeamIds.length, planned.groupCount), planned.qualifiers);
}

/** Tira o atleta do grupo atual e põe no fim do destino. */
export function moveKobAthlete(draft: KobGenerationDraft, teamId: string, toGroupId: string): KobGenerationDraft {
  const from = draft.groups.find((group) => group.teamIds.includes(teamId));
  const target = draft.groups.find((group) => group.id === toGroupId);
  if (!from || !target || from.id === target.id) return draft;
  const groups = draft.groups.map((group) => {
    if (group.id === toGroupId) return { ...group, teamIds: [...group.teamIds, teamId] };
    return { ...group, teamIds: group.teamIds.filter((id) => id !== teamId) };
  });
  return { ...draft, groups, sizes: groups.map((group) => group.teamIds.length) };
}

// ── Validação ─────────────────────────────────────────────────────────────────

function layoutCountError(athletes: number, groupCount: number): string | null {
  if (kobGroupSizes(athletes, groupCount)) return null;
  const closing = range(1, maxKobGroupCount(athletes)).filter((count) => kobGroupSizes(athletes, count) !== null);
  const first = closing[0];
  const last = closing.at(-1);
  const base = `${athletesLabel(athletes)} em ${groupsLabel(groupCount)} não fecha: cada grupo precisa de ${SIZE_RANGE}.`;
  if (first === undefined || last === undefined) return base;
  return `${base} Use ${first === last ? groupsLabel(first) : `de ${first} a ${groupsLabel(last)}`}.`;
}

function rosterError(draft: KobGenerationDraft, paidTeamIds: readonly string[]): string | null {
  const wrongSize = draft.groups.find((group) => !isKobGroupSize(group.teamIds.length));
  if (wrongSize) {
    return (
      `O Grupo ${wrongSize.id} está com ${athletesLabel(wrongSize.teamIds.length)}. ` +
      `Cada grupo precisa de ${SIZE_RANGE}: mude a quantidade de grupos ou mova atletas.`
    );
  }
  const placed = draft.groups.flatMap((group) => group.teamIds);
  if (new Set(placed).size !== placed.length) return 'Há atleta em mais de um grupo. Refaça a serpentina.';
  const paid = new Set(paidTeamIds);
  if (placed.length !== paid.size || placed.some((id) => !paid.has(id))) {
    return 'Os grupos não batem com as inscrições pagas. Refaça a serpentina.';
  }
  return null;
}

function qualifiersError(draft: KobGenerationDraft, athletes: number): string | null {
  const { qualifiers, groups } = draft;
  if (qualifiers === 0) return groups.length === 1 ? null : 'Só dá para ficar sem segunda fase com um grupo só.';
  if (!isKobGroupSize(qualifiers)) return `A segunda fase precisa de ${SIZE_RANGE} atletas.`;
  if (qualifiers >= athletes) return 'Classifique menos que o total de atletas para a segunda fase.';
  return null;
}

/** Primeiro motivo para não publicar, ou `null`. As mesmas regras do servidor. */
export function kobGenerationError(draft: KobGenerationDraft, paidTeamIds: readonly string[]): string | null {
  return (
    layoutCountError(paidTeamIds.length, draft.groups.length) ??
    rosterError(draft, paidTeamIds) ??
    qualifiersError(draft, paidTeamIds.length)
  );
}

// ── Prévia e resumo ───────────────────────────────────────────────────────────

/** Primeiro nome; repetido no grupo, ganha a inicial do sobrenome, e o nome inteiro se ainda repetir. */
function shortNames(fullNames: readonly string[]): string[] {
  const isUnique = (label: string, labels: readonly string[]): boolean => labels.filter((l) => l === label).length === 1;
  const parts = fullNames.map((name) => name.trim().split(/\s+/));
  const first = parts.map((words) => words[0] ?? '');
  const initialed = parts.map((words) => (words.length > 1 ? `${words[0]} ${words.at(-1)![0]}.` : (words[0] ?? '')));
  return fullNames.map((name, i) => {
    if (isUnique(first[i]!, first)) return first[i]!;
    return isUnique(initialed[i]!, initialed) ? initialed[i]! : name.trim();
  });
}

export function kobRoundsPreview(
  group: { id: string; teamIds: readonly string[] },
  names: ReadonlyMap<string, string>,
): KobRoundPreview[] {
  if (!isKobGroupSize(group.teamIds.length)) return [];
  const short = shortNames(group.teamIds.map((id) => names.get(id) ?? 'Atleta'));
  const side = (indexes: readonly number[]): string => indexes.map((i) => short[i]).join(' / ');
  return doublesRotation(group.teamIds.length).map((game) => ({
    round: game.round,
    sideA: side(game.sideA),
    sideB: side(game.sideB),
    sitsOut: game.sitsOut.map((i) => short[i]!),
  }));
}

export function kobGenerationPlan(draft: KobGenerationDraft): { rows: KobPlanRow[]; total: number } {
  const stage1 = draft.groups.map((group) => ({ id: group.id, games: kobGroupGames(group.teamIds.length) }));
  const rows: KobPlanRow[] = [
    {
      label: 'Classificatória',
      detail: stage1.map(({ id, games }) => `${id}: ${games}`).join(' · '),
      games: stage1.reduce((sum, { games }) => sum + games, 0),
    },
    ...(draft.qualifiers > 0
      ? [{ label: 'Segunda fase', detail: 'Nasce como vaga, já dá para agendar.', games: kobGroupGames(draft.qualifiers) }]
      : []),
    { label: 'Final', detail: 'Também entra na agenda desde já.', games: 1 },
  ];
  return { rows, total: rows.reduce((sum, row) => sum + row.games, 0) };
}

function timesLabel(count: number): string {
  return `${count} ${count === 1 ? 'vez' : 'vezes'}`;
}

/** "No grupo de 5 cada atleta joga 4 vezes; nos de 4, joga 3." */
function gamesPerAthleteText(sizes: readonly number[]): string {
  const [largest, smallest] = [Math.max(...sizes), Math.min(...sizes)];
  if (gamesPerAthlete(largest) === gamesPerAthlete(smallest)) return `Cada atleta joga ${timesLabel(gamesPerAthlete(largest))}.`;
  const isAlone = (size: number): boolean => sizes.filter((s) => s === size).length === 1;
  return (
    `${isAlone(largest) ? 'No grupo' : 'Nos grupos'} de ${largest} cada atleta joga ${timesLabel(gamesPerAthlete(largest))}; ` +
    `${isAlone(smallest) ? 'no' : 'nos'} de ${smallest}, joga ${gamesPerAthlete(smallest)}.`
  );
}

/** Corte entre grupos que jogam quantidades diferentes: vale a média por jogo. */
function averageCutText(sizes: readonly number[], qualifiers: number, gender: KobWordGender): string {
  const open = qualifiers % sizes.length;
  const isEven = gamesPerAthlete(Math.max(...sizes)) === gamesPerAthlete(Math.min(...sizes));
  if (open === 0 || isEven) return '';
  const isFemale = gender === 'female';
  const place = kobWords(gender).ordinal(Math.floor(qualifiers / sizes.length) + 1);
  if (open === 1) return ` Por isso ${isFemale ? 'a' : 'o'} melhor ${place} sai da média por jogo.`;
  return ` Por isso ${isFemale ? 'as' : 'os'} melhores ${place}s saem da média por jogo.`;
}

/** Aviso do topo: pagaram mais (ou menos) atletas que o planejado no cadastro. `null` quando bate. */
export function kobFieldNotice(
  athletes: number,
  planned: KobDraftConfig,
  draft: KobGenerationDraft,
  gender: KobWordGender,
): { title: string; text: string } | null {
  const spots = planned.groupCount * planned.groupSize;
  if (athletes === spots) return null;
  return {
    title: `Pagaram ${athletesLabel(athletes)}. O planejado eram ${spots}.`,
    text: divisionText(athletes, draft, gender),
  };
}

/** A divisão que está na tela: a automática, ou a que os movimentos do organizador deixaram. */
function divisionText(athletes: number, draft: KobGenerationDraft, gender: KobWordGender): string {
  const automatic = kobGroupSizes(athletes, draft.groups.length);
  if (!automatic) return 'Escolha outra quantidade de grupos para a divisão fechar.';
  const { sizes } = draft;
  const isAutomatic = sizes.every((size, index) => size === automatic[index]);
  const division = `${isAutomatic ? 'Refizemos a divisão da forma mais parelha' : 'Com as suas mudanças, a divisão está assim'}: ${sizes.join(' · ')}.`;
  // Grupo fora do tamanho não tem rodízio: quantos jogos cada um faz só existe quando fechar.
  if (!sizes.every(isKobGroupSize)) return division;
  return `${division} ${gamesPerAthleteText(sizes)}${averageCutText(sizes, draft.qualifiers, gender)}`;
}

// ── Erros da callable ─────────────────────────────────────────────────────────

const GENERATION_FALLBACK = 'Não foi possível publicar os grupos e jogos. Tente de novo em instantes.';

const BY_REASON: Record<string, string> = {
  kob_field_too_small: `São necessários ao menos ${KOB_MIN_GROUP_SIZE} atletas com inscrição paga. Recarregue a página para ver as inscrições de agora.`,
  kob_invalid_layout: 'Os grupos não fecham com as inscrições pagas de agora. Recarregue a página e monte de novo.',
  kob_invalid_qualifiers: `Escolha de ${SIZE_RANGE} classificados, menos que o total de atletas.`,
  kob_format_mismatch: 'O formato desta categoria mudou. Recarregue a página antes de publicar.',
};

export function kobGenerationErrorMessage(reason: string | undefined): string {
  return (reason && BY_REASON[reason]) || GENERATION_FALLBACK;
}

/** Texto da tela para o erro da geração: motivo conhecido primeiro, nunca o erro cru. */
export function friendlyKobGenerationError(error: unknown): string {
  const { reason } = kobErrorDetails(error);
  return reason && BY_REASON[reason] ? BY_REASON[reason] : friendlyPrizeDrawError(error, GENERATION_FALLBACK);
}
