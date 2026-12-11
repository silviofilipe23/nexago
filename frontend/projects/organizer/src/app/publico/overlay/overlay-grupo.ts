import { knockoutPhaseLabel, overallQualifiersLabel } from '../../painel/data/groups-knockout-plan';
import { buildGroupStandings, type TournamentMatch } from '../../painel/data/matches-repository';
import { matchLiveCurrentSet } from '../../painel/data/live-set-display';

/** Tabela do grupo: classificação de uma categoria disputada em grupos, calculada das partidas
 *  (vitórias → saldo de sets → saldo de pontos → confronto direto, via `buildGroupStandings`; jogo
 *  ao vivo não conta). Puro — a tela só desenha. */

/** `neutra` = modo "melhores campanhas": a vaga sai da classificação geral, então a tabela do
 *  grupo não tem zona de classificação nem de corte. */
export type GrupoZone = 'lider' | 'classifica' | 'fora' | 'neutra';
export type GrupoProgress = 'live' | 'andamento' | 'encerrado';

export interface GrupoRow {
  pos: number;
  teamId: string;
  label: string;
  j: number;
  v: number;
  d: number;
  /** "4:1". */
  sets: string;
  /** Saldo de pontos (marcados − sofridos). */
  saldo: number;
  zone: GrupoZone;
  /** "Lidera · Oitavas" · "Zona de classificação" · "Fora da zona" — ou "Classificada"/"Eliminada" com o grupo encerrado.
   *  No modo "melhores campanhas": "Lidera o grupo" na 1ª e vazio nas demais. */
  status: string;
}

export interface GrupoGame {
  matchId: string;
  a: { teamId: string; label: string };
  b: { teamId: string; label: string };
  state: 'final' | 'live' | 'scheduled';
  /** "2–1" (sets) quando encerrado; "14–11" (set atual) ao vivo. */
  score: string | null;
  /** "19-21 21-18 15-12" quando encerrado; "Ao vivo · 1º set" ao vivo. */
  detail: string | null;
  winner: 'A' | 'B' | null;
}

export interface GrupoView {
  /** Letra do grupo ("A"). */
  key: string;
  title: string;
  rows: GrupoRow[];
  games: GrupoGame[];
  progress: GrupoProgress;
  /** "Jogo em andamento" · "Jogos 4 de 6" · "Grupo encerrado". */
  progressText: string;
  /** "2 vagas · Oitavas" — ou "16 melhores campanhas · Oitavas". */
  vagas: string;
  nextPhase: string;
  /** Classificados por grupo; 0 no modo "melhores campanhas" (não há corte por grupo). */
  qualifiers: number;
  /** Total da classificação geral que avança; 0 = a categoria classifica por grupo. */
  overallQualifiers: number;
}

const isGroupMatch = (m: TournamentMatch): boolean => m.matchType.trim().toLowerCase() === 'group' && (m.round ?? '').startsWith('Grupo ') && m.status !== 'canceled';

/** Letra do grupo a partir do rótulo ("Grupo A" → "A"). */
export const groupKeyOf = (m: TournamentMatch): string => (m.round ?? '').slice('Grupo '.length).trim();

/** Fase que os classificados disputam, pelo total de vagas (grupos × classificados por grupo). */
export function nextPhaseOf(totalQualifiers: number): string {
  if (totalQualifiers > 8) return 'Oitavas';
  if (totalQualifiers > 4) return 'Quartas';
  if (totalQualifiers > 2) return 'Semifinal';
  if (totalQualifiers === 2) return 'Final';
  return 'Eliminatória';
}

/** Maior total que `nextPhaseOf` sabe nomear: acima de 16 ela segue respondendo "Oitavas". */
const NEXT_PHASE_MAX_QUALIFIERS = 16;

/** Fase em que as K melhores campanhas entram. A chave de 32 leva o nome que a tela de chaveamento
 *  dá à coluna de 16 jogos. */
function overallNextPhaseOf(overallQualifiers: number): string {
  return overallQualifiers > NEXT_PHASE_MAX_QUALIFIERS ? knockoutPhaseLabel(overallQualifiers / 2) : nextPhaseOf(overallQualifiers);
}

/** "16 melhores campanhas · Oitavas" — o selo do modo "melhores campanhas", no lugar das vagas por grupo. */
export function overallVagasLabel(overallQualifiers: number): string {
  return `${overallQualifiersLabel(overallQualifiers)} · ${overallNextPhaseOf(overallQualifiers)}`;
}

/** Categorias com fase de grupos entre as partidas. */
export function categoriesWithGroups(matches: readonly TournamentMatch[]): string[] {
  return [...new Set(matches.filter(isGroupMatch).map((m) => m.categoryId ?? ''))].filter((c) => c !== '');
}

/** Status e zona de uma linha no modo por grupo: os `q` primeiros estão na zona de classificação. */
function perGroupRowState(index: number, q: number, finished: boolean, nextPhase: string): { zone: GrupoZone; status: string } {
  const zone: GrupoZone = index === 0 ? 'lider' : index < q ? 'classifica' : 'fora';
  const status = finished
    ? index < q
      ? 'Classificada'
      : 'Eliminada'
    : zone === 'lider'
      ? `Lidera · ${nextPhase}`
      : zone === 'classifica'
        ? 'Zona de classificação'
        : 'Fora da zona';
  return { zone, status };
}

/** No modo "melhores campanhas" liderar o grupo não garante vaga: a líder segue destacada, mas
 *  ninguém aparece como classificada, eliminada ou dentro/fora de zona. */
function overallRowState(index: number): { zone: GrupoZone; status: string } {
  return index === 0 ? { zone: 'lider', status: 'Lidera o grupo' } : { zone: 'neutra', status: '' };
}

/**
 * `overallQualifiers` > 0 = modo "melhores campanhas": as vagas saem de UMA classificação geral,
 * então `qualifiersPerGroup` é ignorado (o servidor só o grava como compatibilidade) e a tabela
 * não marca corte por grupo.
 */
export function gruposViewOf(matches: readonly TournamentMatch[], categoryId: string | null, qualifiersPerGroup: number, overallQualifiers = 0): GrupoView[] {
  const cat = categoryId ?? categoriesWithGroups(matches)[0] ?? null;
  if (cat == null) return [];
  const inCategory = matches.filter((m) => isGroupMatch(m) && m.categoryId === cat);
  const keys = [...new Set(inCategory.map(groupKeyOf))].filter((k) => k !== '').sort();
  const overall = Math.max(0, overallQualifiers);
  const q = overall > 0 ? 0 : Math.max(0, qualifiersPerGroup);
  const nextPhase = overall > 0 ? overallNextPhaseOf(overall) : nextPhaseOf(keys.length * q);
  return keys.map((key): GrupoView => {
    const gm = inCategory.filter((m) => groupKeyOf(m) === key).sort((a, b) => a.matchNumber - b.matchNumber);
    const played = gm.filter((m) => m.status === 'completed').length;
    const live = gm.some((m) => m.status === 'in_progress');
    const progress: GrupoProgress = played === gm.length ? 'encerrado' : live ? 'live' : 'andamento';
    const finished = progress === 'encerrado';
    const rows = buildGroupStandings(gm).map((s, i): GrupoRow => {
      const { zone, status } = overall > 0 ? overallRowState(i) : perGroupRowState(i, q, finished, nextPhase);
      return { pos: i + 1, teamId: s.teamId, label: s.teamLabel, j: s.wins + s.losses, v: s.wins, d: s.losses, sets: `${s.setsWon}:${s.setsLost}`, saldo: s.gamesWon - s.gamesLost, zone, status };
    });
    const games = gm.map((m): GrupoGame => {
      const a = { teamId: m.teamAId, label: m.team1Label };
      const b = { teamId: m.teamBId, label: m.team2Label };
      if (m.status === 'completed') {
        const sa = m.sets.filter((s) => s.a > s.b).length;
        const sb = m.sets.filter((s) => s.b > s.a).length;
        return { matchId: m.id, a, b, state: 'final', score: `${sa}–${sb}`, detail: m.sets.map((s) => `${s.a}-${s.b}`).join(' '), winner: m.winnerSide === 1 ? 'A' : m.winnerSide === 2 ? 'B' : sa > sb ? 'A' : sb > sa ? 'B' : null };
      }
      if (m.status === 'in_progress') {
        const cur = matchLiveCurrentSet(m);
        return { matchId: m.id, a, b, state: 'live', score: cur ? `${cur.a}–${cur.b}` : '0–0', detail: `Ao vivo · ${cur?.setNumber ?? 1}º set`, winner: null };
      }
      return { matchId: m.id, a, b, state: 'scheduled', score: null, detail: 'A jogar', winner: null };
    });
    return {
      key,
      title: `Grupo ${key}`,
      rows,
      games,
      progress,
      progressText: progress === 'live' ? 'Jogo em andamento' : finished ? 'Grupo encerrado' : `Jogos ${played} de ${gm.length}`,
      vagas: overall > 0 ? overallVagasLabel(overall) : `${q} ${q === 1 ? 'vaga' : 'vagas'} · ${nextPhase}`,
      nextPhase,
      qualifiers: q,
      overallQualifiers: overall,
    };
  });
}
