import { rankKobGroup, tallyKobGroup, type KobGame, type KobRow } from '@nexago/king-of-beach';
import type { KobCategoryOps } from '../data/kob-category';
import { kobWords, type KobWordGender, type KobWords } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import { DEFAULT_KOB_CONFIG } from '../data/tournament-create.model';
import { isKobFinalStale, latestKobFinal, podiumOf, type PodioPlaceNumber } from './podio';

/** O que a tela do pódio do Rei/Rainha da Praia mostra: os degraus, a campanha de quem venceu e
 *  onde parou cada parceira da final. Puro: recebe partidas e devolve textos prontos. */

export interface KobPodioStep {
  place: PodioPlaceNumber;
  athleteId: string;
  name: string;
  role: string;
  note: string;
}

export interface KobCampaignGame {
  matchId: string;
  partner: string;
  /** Placar pela visão da campeã: "21–18". */
  score: string;
  won: boolean;
}

export interface KobCampaignPhase {
  title: string;
  detail: string;
  summary: string;
  /** Vazio na final: o jogo único já está na linha. */
  games: KobCampaignGame[];
}

export interface KobPartnerRow {
  athleteId: string;
  name: string;
  note: string;
  /** "3ª do Grupo A"; vazio quando não há dado para dizer. */
  placement: string;
}

export interface KobPodioView {
  places: KobPodioStep[];
  campaign: { title: string; phases: KobCampaignPhase[] };
  partners: { title: string; description: string; rows: KobPartnerRow[] };
}

export interface KobPodioCategory {
  id: string;
  gender: string | null;
  kobOps?: KobCategoryOps | null;
}

/** Tabela de um grupo (ou da segunda fase) com a ordem final. */
interface Stage {
  /** "do Grupo A" ou "da segunda fase". */
  where: string;
  order: string[];
  rows: readonly KobRow[];
  matches: readonly TournamentMatch[];
}

const FALLBACK_NAME = 'Atleta';

export function kobGenderOf(gender: string | null): KobWordGender {
  return gender === 'female' ? 'female' : 'male';
}

/** Mesma leitura do servidor (`kobGameFromMatch`): W.O. vale a vitória, sem pontos de jogo. */
function gameOf(m: TournamentMatch): KobGame {
  const sum = (side: 'a' | 'b'): number => m.sets.reduce((total, set) => total + set[side], 0);
  return {
    sideA: m.kob?.sideA ?? [],
    sideB: m.kob?.sideB ?? [],
    winner: m.winnerSide === 1 ? 'A' : m.winnerSide === 2 ? 'B' : null,
    pointsA: sum('a'),
    pointsB: sum('b'),
  };
}

const athletesOf = (m: TournamentMatch): string[] => [...(m.kob?.sideA ?? []), ...(m.kob?.sideB ?? []), ...(m.kob?.sitsOut ?? [])];

function buildStage(where: string, roster: readonly string[], confirmed: readonly string[], matches: readonly TournamentMatch[], pointsPerWin: number): Stage {
  const rows = tallyKobGroup([...roster], matches.map(gameOf), pointsPerWin);
  // A ordem confirmada pelo organizador só desempata quem está igual em todos os critérios.
  const tieOrder = [...confirmed.filter((id) => roster.includes(id)), ...roster];
  return { where, rows, matches, order: rankKobGroup(rows, tieOrder) };
}

function groupRosters(ops: KobCategoryOps | null, stage1: readonly TournamentMatch[]): { id: string; teamIds: string[] }[] {
  if (ops && ops.groups.length > 0) return ops.groups;
  const ids = [...new Set(stage1.map((m) => m.kob?.groupId ?? ''))].sort();
  return ids.map((id) => ({
    id,
    teamIds: [...new Set(stage1.filter((m) => m.kob?.groupId === id).flatMap(athletesOf))],
  }));
}

/** Os grupos e, quando existe, a segunda fase. */
function stagesOf(category: readonly TournamentMatch[], ops: KobCategoryOps | null, finalOrder: readonly string[]): { groups: Stage[]; second: Stage | null } {
  const played = category.filter((m) => m.kob && !m.kob.isFinal && !m.kob.isPlaceholder && m.status === 'completed');
  const stage1 = played.filter((m) => m.kob?.stage === 1);
  const stage2 = played.filter((m) => m.kob?.stage === 2);
  const pointsPerWin = ops?.config?.pointsPerWin ?? DEFAULT_KOB_CONFIG.pointsPerWin;
  const roster2 = ops?.stage2Qualified ?? [...new Set(stage2.flatMap(athletesOf))];
  const hasSecond = roster2.length > 0;
  const groups = groupRosters(ops, stage1).map((group) =>
    buildStage(`do Grupo ${group.id}`, group.teamIds, hasSecond ? roster2 : finalOrder, stage1.filter((m) => m.kob?.groupId === group.id), pointsPerWin),
  );
  return { groups, second: hasSecond ? buildStage('da segunda fase', roster2, finalOrder, stage2, pointsPerWin) : null };
}

function scoreOf(m: TournamentMatch, onSideA: boolean): string {
  if (m.walkover) return 'W.O.';
  return m.sets.map((set) => (onSideA ? `${set.a}–${set.b}` : `${set.b}–${set.a}`)).join(' ');
}

function signed(value: number): string {
  return value > 0 ? `+${value}` : String(value);
}

const firstName = (name: string): string => name.split(' ')[0] ?? name;

function campaignGames(stage: Stage, athleteId: string, nameOf: (id: string) => string): KobCampaignGame[] {
  return stage.matches
    .filter((m) => m.kob?.sideA.includes(athleteId) || m.kob?.sideB.includes(athleteId))
    .sort((a, b) => a.roundNumber - b.roundNumber || a.matchNumber - b.matchNumber)
    .map((m) => {
      const onSideA = m.kob!.sideA.includes(athleteId);
      const partnerId = (onSideA ? m.kob!.sideA : m.kob!.sideB).find((id) => id !== athleteId) ?? '';
      return { matchId: m.id, partner: nameOf(partnerId), score: scoreOf(m, onSideA), won: m.winnerSide === (onSideA ? 1 : 2) };
    });
}

function phaseOf(title: string, stage: Stage, athleteId: string, detail: (position: number, row: KobRow) => string, nameOf: (id: string) => string): KobCampaignPhase | null {
  const row = stage.rows.find((r) => r.teamId === athleteId);
  if (!row) return null;
  return {
    title,
    detail: detail(stage.order.indexOf(athleteId) + 1, row),
    summary: `${row.wins} V em ${row.played}`,
    games: campaignGames(stage, athleteId, nameOf),
  };
}

/** Colocação na última fase que a atleta jogou antes da final. */
function placementOf(athleteId: string, stages: { groups: Stage[]; second: Stage | null }, words: KobWords): string {
  const stage = [stages.second, ...stages.groups].find((s) => s?.order.includes(athleteId));
  return stage ? `${words.ordinal(stage.order.indexOf(athleteId) + 1)} ${stage.where}` : '';
}

/** `null` enquanto a final não estiver decidida. */
export function buildKobPodioView(
  matches: readonly TournamentMatch[],
  category: KobPodioCategory,
  nameOf: (athleteId: string) => string,
): KobPodioView | null {
  const own = matches.filter((m) => m.categoryId === category.id);
  const ops = category.kobOps ?? null;
  const final = latestKobFinal(own);
  const podium = podiumOf(own, category.id, ops?.final ?? null);
  if (!final?.kob || !podium) return null;

  const isFemale = kobGenderOf(category.gender) === 'female';
  const words = kobWords(kobGenderOf(category.gender));
  const named = (id: string): string => nameOf(id).trim() || FALLBACK_NAME;
  const snapshot = isKobFinalStale(final, ops?.final ?? null) ? null : ops!.final;
  const [championId, runnerUpId] = podium.places.map((p) => p.teamIds[0]!) as [string, string];
  const finalOrder = snapshot ? [...snapshot.finalists, ...(snapshot.third ? [snapshot.third] : [])] : [];
  const stages = stagesOf(own, ops, finalOrder);

  const { sideA, sideB } = final.kob;
  const partnerOf = (id: string): string => (sideA.includes(id) ? sideA : sideB).find((other) => other !== id) ?? '';
  const championPartner = named(partnerOf(championId));

  const notes: Record<PodioPlaceNumber, (id: string) => string> = {
    1: () => `Venceu a final com ${firstName(championPartner)}`,
    2: () => 'Finalista do outro lado',
    3: (id) => placementOf(id, stages, words),
  };
  const roles: Record<PodioPlaceNumber, string> = { 1: words.fullTitle, 2: 'Vice', 3: '3º lugar' };

  const group = stages.groups.find((s) => s.order.includes(championId));
  const phases = [
    group && phaseOf('Classificatória', group, championId, (position) => `${words.ordinal(position)} ${group.where}`, named),
    stages.second &&
      phaseOf('Segunda fase', stages.second, championId, (position, row) => `${words.ordinal(position)} ${isFemale ? 'colocada' : 'colocado'}, saldo ${signed(row.balance)}`, named),
    { title: 'Final', detail: `com ${championPartner}`, summary: scoreOf(final, sideA.includes(championId)), games: [] },
  ].filter((phase): phase is KobCampaignPhase => !!phase);

  return {
    places: podium.places.map(({ place, teamIds }) => ({
      place,
      athleteId: teamIds[0]!,
      name: named(teamIds[0]!),
      role: roles[place],
      note: notes[place](teamIds[0]!),
    })),
    campaign: { title: `Campanha ${isFemale ? 'da' : 'do'} ${words.title}`, phases },
    partners: {
      title: `Quem entrou só como ${words.partner}`,
      description: `Jogar a final a convite não dá lugar no pódio. Cada ${isFemale ? 'uma' : 'um'} fica com a colocação em que parou.`,
      rows: [championId, runnerUpId]
        .map((finalistId) => ({ finalistId, athleteId: partnerOf(finalistId) }))
        .filter(({ athleteId }) => athleteId.length > 0)
        .map(({ finalistId, athleteId }) => ({
          athleteId,
          name: named(athleteId),
          note: `Jogou com ${firstName(named(finalistId))}`,
          placement: placementOf(athleteId, stages, words),
        })),
    },
  };
}
