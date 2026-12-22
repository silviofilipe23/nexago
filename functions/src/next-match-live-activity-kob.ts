/**
 * Live Activity "minha próxima partida" no Rei/Rainha da Praia.
 *
 * Os lados são duplas de um jogo só: `teamAId`, `teamBId` e `winnerId` guardam
 * chaves de lado, e o atleta está no elenco (`kobSideA`/`kobSideB`). Este módulo
 * traduz isso para o card, que segue o mesmo `NextMatchContentState` dos outros
 * formatos: nada muda no Swift, e o app da loja já sabe desenhar.
 */

import type {NextMatchLite} from "./next-match-live-activity-state";
import {isKingOfBeachMatch, normalizeMatchType, KobMatchType} from "./match-status";

type Data = Record<string, unknown>;

export type MatchSide = "A" | "B";

/** O elenco e a fase de uma partida do formato. */
export interface NextMatchKob {
  /** 1 = classificatória, 2 em diante = fases seguintes; `null` = final. */
  stage: number | null;
  groupId: string;
  /** Ids das equipes solo de cada lado; vazios enquanto a partida é vaga. */
  sideA: string[];
  sideB: string[];
}

function idList(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
  return value.filter((id): id is string => typeof id === "string" && id.trim() !== "");
}

/** `undefined` nos outros formatos. */
export function nextMatchKobFromData(data: Data): NextMatchKob | undefined {
  if (!isKingOfBeachMatch(data.matchType)) return undefined;
  const isFinal = normalizeMatchType(data.matchType) === normalizeMatchType(KobMatchType.final);
  const stage = Number(data.kobStage);
  return {
    stage: isFinal ? null : Number.isInteger(stage) && stage > 0 ? stage : 1,
    groupId: String(data.kobGroupId ?? "").trim(),
    sideA: idList(data.kobSideA),
    sideB: idList(data.kobSideB),
  };
}

/**
 * Quem a partida envolve, nos ids que o card guarda (`teamIds`): as equipes, ou
 * os quatro atletas do elenco no Rei/Rainha da Praia.
 */
export function nextMatchParticipantIds(data: Data): string[] {
  if (isKingOfBeachMatch(data.matchType)) return idList(data.kobTeamIds);
  return [data.teamAId, data.teamBId]
    .map((id) => (typeof id === "string" ? id.trim() : ""))
    .filter(Boolean);
}

/** De que lado o atleta está; `null` quando a partida não é dele. */
export function mySideOf(m: NextMatchLite, teamIds: ReadonlySet<string>): MatchSide | null {
  const isMine = (ids: readonly string[]) => ids.some((id) => teamIds.has(id));
  if (isMine(m.kob ? m.kob.sideA : [m.teamAId])) return "A";
  if (isMine(m.kob ? m.kob.sideB : [m.teamBId])) return "B";
  return null;
}

/** O id gravado na partida (vencedor, sacador) é o do lado do atleta? */
export function isMySideId(
  m: NextMatchLite,
  id: string,
  teamIds: ReadonlySet<string>,
): boolean {
  if (!m.kob) return teamIds.has(id);
  const side = mySideOf(m, teamIds);
  return side !== null && id !== "" && id === (side === "A" ? m.teamAId : m.teamBId);
}

/**
 * Primeiro nome de quem joga ao lado do atleta nesta rodada. O servidor grava a
 * descrição do lado na ordem do elenco. Com dois iguais no jogo, vai o nome todo.
 */
function partnerNameOf(m: NextMatchLite, teamIds: ReadonlySet<string>): string | null {
  const side = mySideOf(m, teamIds);
  if (!m.kob || !side) return null;
  const namesOf = (description: string | null) => (description ?? "").split("/").map((n) => n.trim());
  const roster = side === "A" ? m.kob.sideA : m.kob.sideB;
  const mine = namesOf(side === "A" ? m.teamADescription : m.teamBDescription);
  const theirs = namesOf(side === "A" ? m.teamBDescription : m.teamADescription);
  if (mine.length !== roster.length) return null;
  const partner = mine[roster.findIndex((id) => !teamIds.has(id))];
  if (!partner) return null;
  const firstName = (name: string) => name.split(/\s+/)[0]!;
  const sameFirstName = [...mine, ...theirs].filter((n) => firstName(n) === firstName(partner));
  return sameFirstName.length > 1 ? partner : firstName(partner);
}

function kobStageLabel(m: NextMatchLite, kob: NextMatchKob): string {
  if (kob.stage === null) return "Final";
  const round = `Rodada ${m.round}`;
  const group = `Grupo ${kob.groupId.replace(/^grupo\s+/i, "")}`;
  if (kob.stage === 1) return `${group} · ${round}`;
  // Fase de grupo único usa o próprio número como id do grupo.
  const isSingleGroup = kob.groupId === String(kob.stage);
  return `${kob.stage}ª fase · ${isSingleGroup ? round : group}`;
}

/**
 * "Com Fabi · Grupo A · Rodada 2". A dupla muda a cada jogo, então o card diz
 * com quem é o próximo. Em jogo o parceiro sai: a linha divide espaço com o set.
 */
export function kobPhaseLabelOf(
  m: NextMatchLite,
  kob: NextMatchKob,
  teamIds: ReadonlySet<string>,
  playing: boolean,
): string {
  const label = kobStageLabel(m, kob);
  const partner = playing ? null : partnerNameOf(m, teamIds);
  return partner ? `Com ${partner} · ${label}` : label;
}

/**
 * A vaga ainda pode ser do atleta? Só a da fase seguinte à última que ele jogou:
 * montada essa fase sem ele, o que sobra em aberto é das posteriores. A final
 * vem depois da última fase de grupos. Ser escolhido como parceiro não segura o
 * card de ninguém: qualquer atleta da categoria pode ser.
 */
export function kobSlotCouldBeMine(
  slot: NextMatchLite,
  slotKob: NextMatchKob,
  mine: readonly NextMatchLite[],
  categoryMatches: readonly NextMatchLite[],
): boolean {
  const lastStageOf = (matches: readonly NextMatchLite[]) => Math.max(
    0,
    ...matches.filter((m) => m.categoryId === slot.categoryId).map((m) => m.kob?.stage ?? 0),
  );
  const myStage = lastStageOf(mine);
  if (myStage === 0) return false;
  return (slotKob.stage ?? lastStageOf(categoryMatches) + 1) === myStage + 1;
}
