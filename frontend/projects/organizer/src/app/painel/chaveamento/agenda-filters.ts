import type { TournamentMatch } from '../data/matches-repository';
import type { BracketFace } from './bracket-faces';
import { kobBusyTeamIds, kobSidePlayers } from './kob-match-view';

/** Elenco hidratado por `teamId` — o mesmo mapa que desenha os avatares. */
export type FacesByTeam = ReadonlyMap<string, readonly BracketFace[]>;

/** Recorte da tela de agendamento. Tudo aqui vale pra fila; na grade o que fica
 *  de fora só APAGA (o jogo continua ocupando a quadra de verdade). */
export interface AgendaFilters {
  /** null = todas as categorias. */
  categoryId: string | null;
  /** Rótulo da fase/rodada ("Grupo A", "Quartas"); null = todas. */
  round: string | null;
  /** Equipe em foco — casa também os outros jogos dos MESMOS atletas. */
  teamId: string | null;
  /** Busca livre por equipe, atleta ou número do jogo. */
  query: string;
}

export const EMPTY_AGENDA_FILTERS: AgendaFilters = { categoryId: null, round: null, teamId: null, query: '' };

/** Cores de identificação de categoria — só marcam (ponto ao lado do nome), nunca
 *  carregam o significado sozinhas. Fora de laranja/verde/amarelo/vermelho, que
 *  nesta tela já querem dizer seleção, encerrado, pendente e ao vivo. */
const CATEGORY_TONES = ['#4DA3FF', '#B38CFF', '#FF7AB6', '#37D4C8', '#7C8CFF', '#E87BEA', '#9BB7D4', '#C9A27A'] as const;

export function categoryTone(index: number): string {
  const size = CATEGORY_TONES.length;
  return CATEGORY_TONES[((index % size) + size) % size]!;
}

/** Minúsculas e sem acento: "Joao" acha "João". */
export function normalizeSearch(text: string): string {
  return text
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .trim();
}

/** Equipes da partida — os dois lados do duelo ou o elenco da rodada KOTC. No Rei/Rainha da
 *  Praia são os quatro atletas: a chave do lado é sintética e muda a cada rodada, então por
 *  ela ninguém pareceria jogar duas vezes. */
export function matchTeamIds(match: TournamentMatch): string[] {
  if (match.kob) return kobBusyTeamIds(match);
  const ids = [match.teamAId, match.teamBId, ...(match.koc?.teamIds ?? [])];
  return [...new Set(ids.map((id) => id.trim()).filter((id) => id.length > 0))];
}

/** Os dois lados já definidos. Rodada KOTC conta sempre: ela é agendada pelas
 *  VAGAS, antes de o elenco existir. */
export function isReadyToSchedule(match: TournamentMatch): boolean {
  if (match.koc) return true;
  return match.teamAId.trim().length > 0 && match.teamBId.trim().length > 0;
}

function teamLabelIn(match: TournamentMatch, teamId: string): string {
  if (match.kob) {
    const players = (['A', 'B'] as const).flatMap((side) => kobSidePlayers(match, side, new Map()));
    return players.find((player) => player.teamId === teamId)?.name ?? 'Atleta';
  }
  if (match.teamAId === teamId) return match.team1Label.trim();
  if (match.teamBId === teamId) return match.team2Label.trim();
  return 'Equipe';
}

/** Quem joga a partida, por chave estável: o uid do atleta quando o elenco já foi
 *  hidratado, senão a própria equipe. É o uid que pega o atleta inscrito em duas
 *  categorias — ali os `teamId` são diferentes e só a pessoa é a mesma. */
export function matchParticipants(match: TournamentMatch, faces: FacesByTeam): Map<string, string> {
  const out = new Map<string, string>();
  for (const teamId of matchTeamIds(match)) {
    const roster = (faces.get(teamId) ?? []).filter((face) => !!face.uid);
    if (roster.length === 0) {
      out.set(`t:${teamId}`, teamLabelIn(match, teamId));
      continue;
    }
    // A equipe entra junto: uma partida com elenco hidratado tem de casar com outra da
    // MESMA equipe cujo elenco ainda não chegou.
    out.set(`t:${teamId}`, teamLabelIn(match, teamId));
    for (const face of roster) out.set(`u:${face.uid}`, face.name);
  }
  return out;
}

function searchHaystack(match: TournamentMatch, faces: FacesByTeam): string {
  const names = matchTeamIds(match).flatMap((teamId) => (faces.get(teamId) ?? []).map((face) => face.name));
  return normalizeSearch([match.team1Label, match.team2Label, match.round ?? '', `#${match.matchNumber}`, ...names].join(' '));
}

/** A partida tem alguém da equipe em foco (a própria equipe ou um atleta dela). */
function sharesTeam(match: TournamentMatch, teamId: string, faces: FacesByTeam): boolean {
  if (matchTeamIds(match).includes(teamId)) return true;
  const focus = new Set((faces.get(teamId) ?? []).map((face) => face.uid).filter((uid): uid is string => !!uid));
  if (focus.size === 0) return false;
  return matchTeamIds(match).some((id) => (faces.get(id) ?? []).some((face) => !!face.uid && focus.has(face.uid)));
}

export function matchPassesFilters(match: TournamentMatch, filters: AgendaFilters, faces: FacesByTeam): boolean {
  if (filters.categoryId && match.categoryId !== filters.categoryId) return false;
  if (filters.round && (match.round ?? '') !== filters.round) return false;
  if (filters.teamId && !sharesTeam(match, filters.teamId, faces)) return false;
  const query = normalizeSearch(filters.query);
  if (query && !query.split(/\s+/).every((token) => searchHaystack(match, faces).includes(token))) return false;
  return true;
}

/** Fases presentes nas partidas, na ordem em que aparecem na numeração dos jogos. */
export function roundOptions(matches: readonly TournamentMatch[]): string[] {
  const out: string[] = [];
  for (const match of [...matches].sort((a, b) => a.matchNumber - b.matchNumber)) {
    const round = (match.round ?? '').trim();
    if (round && !out.includes(round)) out.push(round);
  }
  return out;
}

export interface RelatedMatch {
  match: TournamentMatch;
  /** Quem as duas partidas têm em comum — atletas quando dá pra saber, senão a equipe. */
  sharedNames: string[];
}

/** Outros jogos de quem joga `target`. É o que o organizador precisa ver antes de
 *  escolher o horário: onde essas pessoas já estão. Com horário primeiro, em ordem
 *  de relógio; sem horário depois, pela numeração. */
export function relatedMatches(target: TournamentMatch, all: readonly TournamentMatch[], faces: FacesByTeam): RelatedMatch[] {
  const mine = matchParticipants(target, faces);
  if (mine.size === 0) return [];
  const out: RelatedMatch[] = [];
  for (const match of all) {
    if (match.id === target.id || match.status === 'canceled') continue;
    const theirs = matchParticipants(match, faces);
    const athletes: string[] = [];
    const teams: string[] = [];
    for (const [key, name] of theirs) {
      if (!mine.has(key)) continue;
      (key.startsWith('u:') ? athletes : teams).push(name);
    }
    const sharedNames = athletes.length > 0 ? athletes : teams;
    if (sharedNames.length > 0) out.push({ match, sharedNames });
  }
  return out.sort((a, b) => {
    const ta = a.match.scheduledAt?.getTime();
    const tb = b.match.scheduledAt?.getTime();
    if (ta != null && tb != null) return ta - tb || a.match.matchNumber - b.match.matchNumber;
    if (ta != null) return -1;
    if (tb != null) return 1;
    return a.match.matchNumber - b.match.matchNumber;
  });
}
