import { kobPhaseLabel, kobPhaseOrder } from '../data/kob';
import { kobSideText, kobWords, type KobWordGender } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import { initialsOf } from '../data/mock-data';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import type { BracketFace } from './bracket-faces';
import { joinNames, kobShortNames, type KobNames } from './kob-fases-format';

/** Rei/Rainha da Praia nas telas de operação (jogos, agenda, placar e mesa).
 *
 *  A partida é um duelo, mas cada lado é uma dupla montada só para aquele jogo: `teamAId` e
 *  `teamBId` são chaves sintéticas sem doc em `teams`, e quem joga está em `kob.sideA/sideB`
 *  (ids solo). Aqui fica tudo o que as telas precisam saber disso; elas só consomem. */

export type KobSide = 'A' | 'B';

export interface KobProfile {
  name: string;
  photoUrl: string | null;
}

export interface KobSidePlayer extends KobProfile {
  teamId: string;
}

const NAME_SEPARATOR = ' / ';
/** Nome que `facesFromMemberIds` põe em perfil sem nome: a descrição da partida é melhor. */
const UNNAMED_ATHLETE = 'Atleta';
/** Usado só em doc sem o valor gravado; é o mesmo padrão do servidor. */
const DEFAULT_POINTS_PER_WIN = 3;

function sideIds(match: TournamentMatch, side: KobSide): string[] {
  if (!match.kob || match.kob.isPlaceholder) return [];
  return side === 'A' ? match.kob.sideA : match.kob.sideB;
}

function rawSideLabel(match: TournamentMatch, side: KobSide): string {
  return (side === 'A' ? match.team1Label : match.team2Label).trim();
}

/** Partida de fase ainda não gerada: agendável, mas sem atletas. */
export function isKobSlot(match: TournamentMatch): boolean {
  return match.kob?.isPlaceholder === true;
}

export function kobCanScore(match: TournamentMatch): boolean {
  return !isKobSlot(match);
}

/** Os 4 ids solo de quem joga; vazio em vaga (e em partida de outro formato). */
export function kobBusyTeamIds(match: TournamentMatch): string[] {
  return [...sideIds(match, 'A'), ...sideIds(match, 'B')];
}

/** Os dois atletas do lado, na ordem do elenco (que é a posição 1/2 do saque). */
export function kobSidePlayers(match: TournamentMatch, side: KobSide, profiles: ReadonlyMap<string, KobProfile>): KobSidePlayer[] {
  const described = rawSideLabel(match, side).split(NAME_SEPARATOR);
  return sideIds(match, side).map((teamId, index) => {
    const profile = profiles.get(teamId);
    const name = profile?.name.trim() || described[index]?.trim() || `Atleta ${index + 1}`;
    return { teamId, name, photoUrl: profile?.photoUrl ?? null };
  });
}

/** Elencos hidratados (`TeamFacesService`) como perfil por id solo: um atleta por equipe. */
export function kobProfilesFromFaces(faces: ReadonlyMap<string, readonly BracketFace[]>): ReadonlyMap<string, KobProfile> {
  return new Map(
    [...faces].flatMap(([teamId, roster]) => {
      const athlete = roster[0];
      if (!athlete) return [];
      const name = athlete.name === UNNAMED_ATHLETE ? '' : athlete.name;
      return [[teamId, { name, photoUrl: athlete.photoUrl }] as const];
    }),
  );
}

export function kobSideFaces(match: TournamentMatch, side: KobSide, faces: ReadonlyMap<string, readonly BracketFace[]>): BracketFace[] {
  return kobSidePlayers(match, side, kobProfilesFromFaces(faces)).map((player) => ({
    uid: faces.get(player.teamId)?.[0]?.uid,
    name: player.name,
    initials: initialsOf(player.name),
    photoUrl: player.photoUrl,
  }));
}

/** "Ana / Bia", ou de onde vem quem vai jogar enquanto a partida é vaga. */
export function kobSideLabel(match: TournamentMatch, side: KobSide, gender: KobWordGender): string {
  const label = rawSideLabel(match, side);
  return isKobSlot(match) ? kobSideText(label, gender) : label;
}

/** O lado com os nomes curtos da categoria ("Maria C. / Bia"), para célula estreita. Quem não
 *  está no mapa derruba para o rótulo cheio, e a vaga diz de onde vem quem vai jogar. */
export function kobShortSideLabel(match: TournamentMatch, side: KobSide, gender: KobWordGender, short: KobNames): string {
  const names = sideIds(match, side).map((id) => short.get(id));
  const isNamed = names.length > 0 && names.every(Boolean);
  return isNamed ? names.join(NAME_SEPARATOR) : kobSideLabel(match, side, gender);
}

/** "Ana e Bia" para leitor de tela. */
export function kobAriaNames(label: string): string {
  return label.split(NAME_SEPARATOR).join(' e ');
}

/** Nome por id solo, lido dos próprios jogos: quem folga numa rodada joga em outra, então
 *  a folga não custa leitura nova. */
export function kobAthleteNames(matches: readonly TournamentMatch[]): ReadonlyMap<string, string> {
  const none = new Map<string, KobProfile>();
  return new Map(
    matches
      .filter((match) => match.kob)
      .flatMap((match) => [...kobSidePlayers(match, 'A', none), ...kobSidePlayers(match, 'B', none)])
      .map((player) => [player.teamId, player.name] as const),
  );
}

/** Nome curto por id solo, resolvido dentro de cada categoria: homônima de outra não conta. */
export function kobShortAthleteNames(matches: readonly TournamentMatch[]): KobNames {
  const categoryIds = [...new Set(matches.filter((match) => match.kob).map((match) => match.categoryId))];
  return new Map(categoryIds.flatMap((id) => [...kobShortNames(kobAthleteNames(matches.filter((match) => match.categoryId === id)))]));
}

/** "folga: Bia" ou "folga: Bia e Eva"; vazio quando ninguém folga. */
export function kobSitsOutText(match: TournamentMatch, short: KobNames): string {
  const resting = joinNames((match.kob?.sitsOut ?? []).flatMap((id) => short.get(id) ?? []));
  return resting ? `folga: ${resting}` : '';
}

/** Placar em texto. O W.O. grava "W.O." de um lado e "0" do outro; no formato ele é uma palavra só. */
export function kobScoreText(match: TournamentMatch): string | null {
  return match.kob && match.walkover ? 'W.O.' : match.score;
}

/** Pontos por vitória em vigor: os da geração, senão os do cadastro. */
export function kobPointsPerWin(category: Pick<OrganizerTournamentCategory, 'kobOps' | 'kobConfig'> | null | undefined): number {
  return category?.kobOps?.config?.pointsPerWin ?? category?.kobConfig?.pointsPerWin ?? DEFAULT_POINTS_PER_WIN;
}

/** Fim de jogo: o que a vitória vale. Aqui nada avança; cada atleta soma na própria tabela. */
export function kobWinText(match: TournamentMatch, winner: KobSide, gender: KobWordGender, pointsPerWin: number): string {
  const victory = `Vitória de ${kobSideLabel(match, winner, gender)}.`;
  const kob = match.kob;
  if (!kob) return victory;
  if (kob.isFinal) {
    const finalist = kobSidePlayers(match, winner, new Map()).find((player) => player.teamId === kob.finalists?.[winner]);
    if (!finalist) return victory;
    return `${victory} ${finalist.name} é ${gender === 'female' ? 'a' : 'o'} ${kobWords(gender).fullTitle}.`;
  }
  const each = gender === 'female' ? 'Cada uma' : 'Cada um';
  const points = pointsPerWin === 1 ? '1 ponto' : `${pointsPerWin} pontos`;
  const table = kob.stage === 2 ? 'da segunda fase' : `do Grupo ${kob.groupId}`;
  return `${victory} ${each} soma ${points} na tabela ${table}.`;
}

function situationRank(match: TournamentMatch): number {
  if (match.status === 'in_progress') return 0;
  if (match.status === 'completed') return 3;
  if (match.status === 'canceled') return 4;
  return isKobSlot(match) ? 2 : 1;
}

/** Ordem da lista de jogos do formato: ao vivo, agendados, vagas e encerrados, por horário. */
export function kobListOrder(matches: readonly TournamentMatch[]): TournamentMatch[] {
  const timeOf = (match: TournamentMatch) => match.scheduledAt?.getTime() ?? Number.MAX_SAFE_INTEGER;
  return [...matches].sort((a, b) => situationRank(a) - situationRank(b) || timeOf(a) - timeOf(b) || a.matchNumber - b.matchNumber);
}

export interface KobScheduleGroup {
  key: string;
  /** "Classificatória · Rodada 1"; nulo nas partidas dos outros formatos, que ficam soltas. */
  label: string | null;
  matches: TournamentMatch[];
}

/** Fila do agendamento: jogos do formato por fase e rodada; os demais na ordem em que vieram. */
export function kobScheduleGroups(matches: readonly TournamentMatch[], categoryNameOf: (match: TournamentMatch) => string | null): KobScheduleGroup[] {
  const others = matches.filter((match) => !match.kob);
  const groups = new Map<string, KobScheduleGroup & { categoryId: string; order: number }>();
  for (const match of matches) {
    const kob = match.kob;
    if (!kob) continue;
    const categoryId = match.categoryId ?? '';
    const order = kobPhaseOrder(kob) * 1000 + match.roundNumber;
    const key = `${categoryId}:${order}`;
    const current = groups.get(key);
    const label = [categoryNameOf(match), kobPhaseLabel(kob), kob.isFinal ? null : `Rodada ${match.roundNumber}`].filter(Boolean).join(' · ');
    groups.set(key, { key, label, categoryId, order, matches: [...(current?.matches ?? []), match] });
  }
  const sorted = [...groups.values()].sort((a, b) => a.categoryId.localeCompare(b.categoryId) || a.order - b.order);
  return [
    ...(others.length > 0 ? [{ key: 'others', label: null, matches: others }] : []),
    ...sorted.map(({ key, label, matches: rows }) => ({ key, label, matches: rows })),
  ];
}
