import type { KobRow } from '@nexago/king-of-beach';
import { kobWords, type KobWordGender } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import { formatCourtLabel, spDayLabel, spTimeLabel } from '../data/schedule-format';
import type { KobCategoryView } from './kob-fases';

/** Peças de texto que as telas das fases do Rei/Rainha da Praia dividem. Puro. */

export type KobNames = ReadonlyMap<string, string>;

export const FALLBACK_NAME = 'Atleta';
export const NUMBER_WORDS = ['Zero', 'Um', 'Dois', 'Três', 'Quatro', 'Cinco', 'Seis', 'Sete', 'Oito', 'Nove', 'Dez'];
export const FEMALE_NUMBER_WORDS: Readonly<Record<number, string>> = { 1: 'Uma', 2: 'Duas' };

export const isFemale = (gender: KobWordGender): boolean => gender === 'female';
export const pick = (gender: KobWordGender, female: string, male: string): string => (isFemale(gender) ? female : male);
export const plural = (count: number, one: string, many: string): string => (count === 1 ? one : many);
export const nameIn = (names: KobNames, id: string): string => names.get(id)?.trim() || FALLBACK_NAME;

export function numberWord(count: number, gender: KobWordGender): string {
  return (isFemale(gender) ? FEMALE_NUMBER_WORDS[count] : undefined) ?? NUMBER_WORDS[count] ?? String(count);
}

export function joinNames(names: readonly string[]): string {
  if (names.length < 2) return names[0] ?? '';
  return `${names.slice(0, -1).join(', ')} e ${names[names.length - 1]}`;
}

/** Do mais curto ao nome inteiro: "Maria", "Maria C.", "Maria Castro", "Maria Clara Castro". */
function shortNameOptions(name: string): readonly string[] {
  const parts = name.trim().split(/\s+/);
  const first = parts[0] ?? '';
  if (parts.length < 2) return [first];
  const last = parts[parts.length - 1]!;
  return [first, `${first} ${last.charAt(0)}.`, `${first} ${last}`, parts.join(' ')];
}

/** Primeiro nome; quem divide o primeiro nome com alguém da categoria leva a inicial do
 *  sobrenome, e o sobrenome inteiro se a inicial também repetir. */
export function kobShortNames(names: KobNames): Map<string, string> {
  const entries = [...names].map(([id, name]) => ({ id, options: shortNameOptions(name) }));
  const isUnique = (option: string, level: number): boolean => entries.filter(({ options }) => (options[level] ?? options.at(-1)) === option).length === 1;
  return new Map(entries.map(({ id, options }) => [id, options.find(isUnique) ?? options.at(-1)!]));
}

// Campanha

export const perGame = (total: number, played: number): number => (played === 0 ? 0 : total / played);

/** "+1,3", "−1,7" ou "0". */
export function signedText(value: number, decimals = 0): string {
  const text = Math.abs(value).toFixed(decimals).replace('.', ',');
  if (Number(Math.abs(value).toFixed(decimals)) === 0) return '0';
  return value > 0 ? `+${text}` : `−${text}`;
}

/** Aproveitamento; "–" antes do primeiro jogo. */
export function percentText(row: Pick<KobRow, 'wins' | 'played'>): string {
  return row.played === 0 ? '–' : `${Math.round((row.wins / row.played) * 100)}%`;
}

export const balancePerGame = (row: KobRow): string => signedText(perGame(row.balance, row.played), 1);

export function recordText(row: KobRow): string {
  return `${row.wins} de ${row.played} ${plural(row.played, 'jogo', 'jogos')} · saldo ${balancePerGame(row)} por jogo`;
}

// Agenda

export function whenText(match: TournamentMatch, withDay = false): string {
  if (!match.scheduledAt) return '';
  const time = spTimeLabel(match.scheduledAt);
  return withDay ? `${spDayLabel(match.scheduledAt)}, ${time}` : time;
}

export function firstScheduled(matches: readonly TournamentMatch[]): TournamentMatch | null {
  const scheduled = matches.filter((m) => m.scheduledAt);
  return scheduled.reduce<TournamentMatch | null>((first, m) => (!first || m.scheduledAt!.getTime() < first.scheduledAt!.getTime() ? m : first), null);
}

/** ", às 16:00 na Quadra 1" */
export function placeAndTime(match: TournamentMatch): string {
  const when = whenText(match);
  const court = formatCourtLabel(match.court);
  return `${when ? `, às ${when}` : ''}${court ? `${when ? '' : ','} na ${court}` : ''}`;
}

// Grupos

/** O nome do grupo na tela; com um grupo só, a letra não diz nada. */
export const kobGroupName = (groupId: string, groupCount: number): string => (groupCount > 1 ? `Grupo ${groupId}` : 'Grupo único');

// Corte

/** Os grupos onde existe empate na linha de corte; `null` se algum empate mistura grupos. */
export function tiedGroups(view: KobCategoryView): string[] | null {
  const groupsOf = (tie: readonly string[]): string[] => view.stage1.tables.filter((t) => t.rows.some((row) => tie.includes(row.teamId))).map((t) => t.groupId);
  const perTie = view.cutTies.map(groupsOf);
  return perTie.every((groups) => groups.length === 1) ? perTie.flat() : null;
}

export interface CutShape {
  /** Quantos passam de todo grupo. */
  direct: number;
  /** Vagas que sobram para a melhor colocada seguinte entre os grupos. */
  extra: number;
}

export function cutShape(view: KobCategoryView): CutShape {
  const groups = view.stage1.tables.length;
  if (groups === 0) return { direct: 0, extra: 0 };
  return { direct: Math.floor(view.config.qualifiers / groups), extra: view.config.qualifiers % groups };
}

/** "melhor 2ª" ou "uma das melhores 2ªs". */
export function bestPlaceText(place: number, extra: number, gender: KobWordGender): string {
  const ordinal = kobWords(gender).ordinal(place);
  return extra === 1 ? `melhor ${ordinal}` : `${pick(gender, 'uma das', 'um dos')} melhores ${ordinal}s`;
}
