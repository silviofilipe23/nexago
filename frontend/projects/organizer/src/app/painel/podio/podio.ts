import { kocFinalTable, normalizeMatchType } from '../data/koc';
import type { KobFinalSnapshot } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { firstAndLastName, storyDateLabel, storyInitials } from '../inscricoes/inscricoes-story';
import { normalizeSearch } from '../inscricoes/inscricoes.model';
import { finalResultOf, type FinalPlacar } from '../../publico/overlay/overlay-final';
import { finalKindOf } from '../telao/telao-final-mode';

/**
 * Pódio de UMA categoria a partir das partidas — o mesmo critério que o servidor usa para
 * premiar (`resolveLeaguePlacementsFromMatch`, functions/src/league-ranking.ts):
 *
 * - **1º e 2º**: vencedor e perdedor da Final (ou Grand Final na dupla eliminação). No King of
 *   the Court, as duas primeiras linhas da tabela da rodada final.
 * - **3º**: vencedor da disputa de 3º lugar; sem ela, quem perdeu a semifinal (podem ser dois,
 *   empatados). Na dupla eliminação sem disputa de 3º, quem perdeu a última rodada da chave
 *   dos perdedores. No KOTC, a 3ª linha da tabela.
 * - **Rei/Rainha da Praia**: o pódio é de ATLETAS, não de duplas. Ver `kobPodium`.
 *
 * Quem decide é o `winnerId` (aqui `winnerSide`), nunca o placar — ver `finalResultOf`.
 * Sem Final decidida não há pódio: `null`.
 */

export type PodioPlaceNumber = 1 | 2 | 3;

export interface PodioPlaceIds {
  place: PodioPlaceNumber;
  teamIds: string[];
}

export interface PodioResult {
  places: PodioPlaceIds[];
  placar: FinalPlacar;
  /** Final do Rei/Rainha decidida por W.O.: não há placar para mostrar. */
  walkover?: boolean;
}

function isGroupMatch(m: TournamentMatch): boolean {
  const t = normalizeMatchType(m.matchType);
  return t === 'group' || t === 'groups' || (m.round?.startsWith('Grupo ') ?? false);
}

function sides(m: TournamentMatch): { winner: string; loser: string } | null {
  if (m.status !== 'completed' || m.winnerSide == null) return null;
  const winner = m.winnerSide === 1 ? m.teamAId : m.teamBId;
  const loser = m.winnerSide === 1 ? m.teamBId : m.teamAId;
  if (!winner || !loser) return null;
  return { winner, loser };
}

const endedAt = (m: TournamentMatch): number => (m.matchEndedAt ?? m.scheduledAt)?.getTime() ?? 0;

/** A decidida que terminou por último — dado refeito à mão pode deixar duas. */
function latest(matches: readonly TournamentMatch[]): TournamentMatch | null {
  return [...matches].sort((a, b) => endedAt(a) - endedAt(b)).at(-1) ?? null;
}

function kocPodium(final: TournamentMatch): PodioResult | null {
  const result = finalResultOf(final);
  const round = final.koc;
  if (!result || !round) return null;
  const table = kocFinalTable(round).filter((row) => !row.removed);
  const third = table.find((row) => row.teamId !== result.campeaoTeamId && row.teamId !== result.viceTeamId);
  return {
    places: [
      { place: 1, teamIds: [result.campeaoTeamId] },
      { place: 2, teamIds: [result.viceTeamId] },
      ...(third ? [{ place: 3 as const, teamIds: [third.teamId] }] : []),
    ],
    placar: result.placar,
  };
}

/** Finalista de um lado: o que a partida gravou ou, sem ele, quem do retrato joga desse lado. */
function kobFinalistOf(final: TournamentMatch, side: 'A' | 'B', kobFinal: KobFinalSnapshot | null): string | null {
  const recorded = final.kob?.finalists?.[side];
  if (recorded) return recorded;
  const roster = (side === 'A' ? final.kob?.sideA : final.kob?.sideB) ?? [];
  return kobFinal?.finalists.find((id) => roster.includes(id)) ?? null;
}

/** Pódio do Rei/Rainha da Praia: 1º é a finalista do lado que venceu, 2º a do outro lado e 3º
 *  quem ficou logo atrás das duas. As parceiras jogam a final a convite e não entram. */
export function kobPodium(final: TournamentMatch, kobFinal: KobFinalSnapshot | null): PodioResult | null {
  if (!final.kob?.isFinal) return null;
  // Aqui a final é um duelo comum; só o `matchType` do formato fica fora do mapa das finais.
  const result = finalResultOf({ ...final, matchType: 'Final' });
  if (!result) return null;
  const winner = kobFinalistOf(final, final.winnerSide === 1 ? 'A' : 'B', kobFinal);
  const runnerUp = kobFinalistOf(final, final.winnerSide === 1 ? 'B' : 'A', kobFinal);
  if (!winner || !runnerUp) return null;
  const third = kobFinal?.third ?? null;
  return {
    places: [
      { place: 1, teamIds: [winner] },
      { place: 2, teamIds: [runnerUp] },
      ...(third && third !== winner && third !== runnerUp ? [{ place: 3 as const, teamIds: [third] }] : []),
    ],
    placar: result.placar,
    ...(final.walkover ? { walkover: true } : {}),
  };
}

/** Final decidida do Rei/Rainha da Praia na lista de partidas da categoria. */
export function latestKobFinal(category: readonly TournamentMatch[]): TournamentMatch | null {
  return latest(category.filter((m) => m.kob?.isFinal === true && m.status === 'completed' && m.winnerSide != null));
}

/** O torneio em memória pode ser de antes da final ser montada: sem retrato, ou com o retrato de
 *  outra final, o 3º lugar não é confiável e o torneio precisa ser relido. */
export function isKobFinalStale(final: TournamentMatch, kobFinal: KobFinalSnapshot | null): boolean {
  if (!kobFinal) return true;
  const recorded = final.kob?.finalists;
  return !!recorded && !(kobFinal.finalists.includes(recorded.A) && kobFinal.finalists.includes(recorded.B));
}

/** 3º lugar do duelo — disputa de 3º, senão última rodada da LB (DE), senão semifinal. */
function thirdPlaceIds(category: readonly TournamentMatch[], finalists: readonly string[]): string[] {
  const thirdMatch = latest(
    category.filter((m) => finalKindOf(m.matchType) === 'third-place' && sides(m) != null),
  );
  if (thirdMatch) return [sides(thirdMatch)!.winner];
  // Disputa de 3º criada e ainda não jogada: o 3º não está definido — não chuta a semifinal.
  if (category.some((m) => finalKindOf(m.matchType) === 'third-place')) return [];

  const lb = category.filter((m) => normalizeMatchType(m.matchType) === 'lb');
  if (lb.length > 0) {
    const lastRound = Math.max(...lb.map((m) => m.roundNumber));
    const lbFinal = latest(lb.filter((m) => m.roundNumber === lastRound && sides(m) != null));
    return lbFinal ? [sides(lbFinal)!.loser] : [];
  }

  // Semifinal = o jogo que levou cada finalista à Final. Por tipo quando ele foi gravado
  // ("Semi-Final" legado), senão a rodada de mata-mata mais alta que um finalista venceu.
  const elimination = category.filter(
    (m) =>
      !isGroupMatch(m) &&
      finalKindOf(m.matchType) == null &&
      !normalizeMatchType(m.matchType).startsWith('koc') &&
      finalists.includes(sides(m)?.winner ?? ''),
  );
  const typedSemis = elimination.filter((m) => normalizeMatchType(m.matchType).replace(/[\s-]/g, '').startsWith('semi'));
  let semis = typedSemis;
  if (semis.length === 0 && elimination.length > 0) {
    const top = Math.max(...elimination.map((m) => m.roundNumber));
    semis = elimination.filter((m) => m.roundNumber === top);
  }
  const losers = semis.map((m) => sides(m)!.loser).filter((id) => !finalists.includes(id));
  return [...new Set(losers)].slice(0, 2);
}

/** Pódio da categoria, ou `null` enquanto a Final não estiver decidida. `kobFinal` só importa no
 *  Rei/Rainha da Praia: é de lá que vem o 3º lugar. */
export function podiumOf(
  matches: readonly TournamentMatch[],
  categoryId: string,
  kobFinal: KobFinalSnapshot | null = null,
): PodioResult | null {
  const category = matches.filter((m) => m.categoryId === categoryId);
  // Qualify não tem campeão: o que sai dele são os classificados para a principal.
  if (category.length > 0 && category.every((m) => m.qualify === true)) return null;

  const kingFinal = latestKobFinal(category);
  if (kingFinal) return kobPodium(kingFinal, isKobFinalStale(kingFinal, kobFinal) ? null : kobFinal);

  const kocFinal = latest(
    category.filter((m) => normalizeMatchType(m.matchType) === 'koc final' && finalResultOf(m) != null),
  );
  if (kocFinal) return kocPodium(kocFinal);

  const final = latest(category.filter((m) => finalKindOf(m.matchType) === 'final' && finalResultOf(m) != null));
  if (!final) return null;
  const result = finalResultOf(final)!;
  const finalists = [result.campeaoTeamId, result.viceTeamId];
  const third = thirdPlaceIds(category, finalists);
  return {
    places: [
      { place: 1, teamIds: [result.campeaoTeamId] },
      { place: 2, teamIds: [result.viceTeamId] },
      ...(third.length > 0 ? [{ place: 3 as const, teamIds: third }] : []),
    ],
    placar: result.placar,
  };
}

/** "2 × 1 · 21-18 19-21 15-12" (duelo) ou "42 pts · 3 coroas" (KOTC). */
export function placarLabel(placar: FinalPlacar): string {
  if (placar.tipo === 'pontos') {
    const crowns = placar.coroasCampeao;
    const crownLabel = crowns > 0 ? ` · ${crowns} ${crowns === 1 ? 'coroa' : 'coroas'}` : '';
    return `${placar.pontosCampeao} pts${crownLabel}`;
  }
  const sets = placar.sets.map((s) => `${s.campeao}-${s.vice}`).join('  ');
  const won = `${placar.vencidosCampeao} × ${placar.vencidosVice}`;
  return sets ? `${won} · ${sets}` : won;
}

// ── Dados da arte ─────────────────────────────────────────────────────────────

export interface PodioPlayer {
  /** "Maria Silva" — primeiro nome + último sobrenome. */
  name: string;
  initials: string;
  photoUrl: string | null;
}

export interface PodioTeam {
  teamId: string;
  /** Nome da equipe (trio+) ou os atletas: "Maria Silva / Ana Souza". */
  label: string;
  players: PodioPlayer[];
}

export interface PodioPlace {
  place: PodioPlaceNumber;
  teams: PodioTeam[];
}

export interface PodioCard {
  eventName: string;
  categoryName: string;
  sportLabel: string;
  dateLabel: string | null;
  location: string | null;
  /** Título do campeão na arte ("Rainha da Praia"). Ausente = "CAMPEÕES". */
  championTitle?: string;
  /** Placar da Final na perspectiva do campeão. */
  finalLabel: string;
  places: PodioPlace[];
}

/** Elenco resolvido de uma equipe: nome próprio (trio+) e atletas na ordem dos slots. */
export interface PodioTeamSource {
  teamName: string | null;
  members: { name: string; photoUrl: string | null }[];
}

/** Equipe sem doc/perfis resolvidos: o rótulo da partida ("Ana / Bia"), sem fotos. */
export function podioTeamOf(teamId: string, source: PodioTeamSource | undefined, fallbackLabel: string, emptyLabel = 'Dupla'): PodioTeam {
  const resolved = (source?.members ?? []).filter((m) => m.name.trim().length > 0);
  // Sem perfis, o rótulo da partida ("Ana / Bia") ainda separa os atletas: um nome por linha e
  // as iniciais de cada um, em vez de um avatar só com o nome inteiro cortado.
  const members =
    resolved.length > 0
      ? resolved
      : fallbackLabel
          .split('/')
          .map((name) => ({ name: name.trim(), photoUrl: null }))
          .filter((m) => m.name.length > 0 && !/^(a definir|vencedor|perdedor)/i.test(m.name));
  const players = members.map((m) => ({
    name: firstAndLastName(m.name),
    initials: storyInitials(m.name),
    photoUrl: m.photoUrl,
  }));
  const named = members.length > 2 && !!source?.teamName?.trim();
  const label = named
    ? source!.teamName!.trim()
    : players.length > 0
      ? players.map((p) => p.name).join(' / ')
      : fallbackLabel.trim() || emptyLabel;
  return { teamId, label, players };
}

/** Nome de cada atleta do jogo, na ordem do elenco ("Ana / Bia" → Ana, Bia). */
function kobAthleteLabels(m: TournamentMatch): [string, string][] {
  const sideLabels = (ids: readonly string[], label: string): [string, string][] => {
    const names = label.split(' / ').map((name) => name.trim());
    return names.length === ids.length ? ids.map((id, i): [string, string] => [id, names[i]!]).filter(([, name]) => name.length > 0) : [];
  };
  return m.kob ? [...sideLabels(m.kob.sideA, m.team1Label), ...sideLabels(m.kob.sideB, m.team2Label)] : [];
}

/** Rótulo que a partida gravou para a equipe — o nome enquanto os perfis não chegam. */
export function matchLabelsByTeam(matches: readonly TournamentMatch[]): Map<string, string> {
  const out = new Map<string, string>();
  for (const m of matches) {
    if (m.kob) {
      // Rei/Rainha: o lado é uma dupla só daquele jogo; o rótulo que vale é o de cada atleta.
      for (const [id, name] of kobAthleteLabels(m)) if (!out.has(id)) out.set(id, name);
      continue;
    }
    if (m.teamAId && m.team1Label && !out.has(m.teamAId)) out.set(m.teamAId, m.team1Label);
    if (m.teamBId && m.team2Label && !out.has(m.teamBId)) out.set(m.teamBId, m.team2Label);
  }
  return out;
}

export function buildPodioCard(
  tournament: Pick<OrganizerTournament, 'name' | 'sportLabel' | 'startAt' | 'endAt' | 'city' | 'location'>,
  categoryName: string,
  podium: PodioResult,
  sources: ReadonlyMap<string, PodioTeamSource>,
  labels: ReadonlyMap<string, string>,
  wording: { championTitle?: string; emptyLabel?: string } = {},
): PodioCard {
  return {
    eventName: tournament.name,
    categoryName,
    sportLabel: tournament.sportLabel,
    dateLabel: storyDateLabel(tournament.startAt, tournament.endAt),
    location: tournament.city ?? tournament.location,
    ...(wording.championTitle ? { championTitle: wording.championTitle } : {}),
    finalLabel: podium.walkover ? 'W.O.' : placarLabel(podium.placar),
    places: podium.places.map((p) => ({
      place: p.place,
      teams: p.teamIds.map((id) => podioTeamOf(id, sources.get(id), labels.get(id) ?? '', wording.emptyLabel)),
    })),
  };
}

/** Nome do PNG: "podio-copa-verao-feminino-open-campeoes.png" (Stories) ou
 *  "...-campeoes-feed.png" (Feed 4:5). */
export function podioFileName(card: Pick<PodioCard, 'eventName' | 'categoryName'>, layout: string, format: 'stories' | 'feed' = 'stories'): string {
  const slug = normalizeSearch(`${card.eventName} ${card.categoryName}`)
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/(^-|-$)/g, '');
  const suffix = format === 'feed' ? '-feed' : '';
  return `podio-${slug || 'categoria'}-${layout}${suffix}.png`;
}
