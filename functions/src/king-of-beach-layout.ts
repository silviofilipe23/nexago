/**
 * Rei/Rainha da Praia: para que grupo vai cada classificado. A vaga de cada um
 * ("1º do Grupo C", "1º melhor 3º") é conhecida desde a geração da chave, então
 * a tabela inteira pode ser publicada antes do primeiro jogo. Módulo puro.
 */

import {KOB_FINALIST_COUNT, kobGroupSizes, kobLaterStages} from "./king-of-beach-config";
import type {KobConfig} from "./king-of-beach-config";
import {kocSnakeDistribute} from "./koc-bracket-builders";

/**
 * De onde sai o ocupante da vaga: a posição na lista de classificados (que já
 * vem por nível: todos os 1ºs, todos os 2ºs…) ou a colocação num grupo.
 */
type KobSeat =
  | {readonly kind: "rank"; readonly index: number; readonly label: string}
  | {readonly kind: "place"; readonly level: number; readonly sourceId: string; readonly label: string};

export interface KobStageGroup {
  id: string;
  seats: KobSeat[];
}

export interface KobStageLayout {
  /** 2 em diante; a classificatória é a 1. */
  stage: number;
  groups: KobStageGroup[];
}

/** Grupo único leva o número da fase; vários levam letra. */
function stageGroupIds(stage: number, groupCount: number): string[] {
  return groupCount === 1
    ? [String(stage)]
    : Array.from({length: groupCount}, (_, i) => String.fromCharCode("A".charCodeAt(0) + i));
}

const rankSeat = (index: number): KobSeat => ({kind: "rank", index, label: `${index + 1}º classificado`});

/**
 * As vagas de cada grupo de uma fase.
 *
 * Com vários grupos de origem, cada colocação tem destino fixo: os 1ºs entram em
 * blocos e cada nível seguinte anda um grupo, o que separa quem veio do mesmo
 * grupo e mantém os tamanhos parelhos. As vagas que sobram, dos melhores de um
 * nível, completam os grupos menores.
 */
function seatGroups(entrants: number, sourceIds: readonly string[], groupCount: number): KobSeat[][] {
  if (groupCount === 1) return [Array.from({length: entrants}, (_, i) => rankSeat(i))];

  const sources = sourceIds.length;
  const fullLevels = Math.floor(entrants / sources);
  const sizes = kobGroupSizes(entrants, groupCount);
  // Sem colocação fixa a separar (um grupo só, ou só parte dos 1ºs): serpentina.
  if (sources === 1 || fullLevels === 0) {
    const seats = Array.from({length: entrants}, (_, i): KobSeat =>
      sources === 1 ? rankSeat(i) : {kind: "rank", index: i, label: `${i + 1}º melhor 1º`});
    const byIndex = kocSnakeDistribute(seats.map((_, i) => String(i)), sizes);
    return byIndex.map((indexes) => indexes.map((i) => seats[Number(i)]!));
  }

  const targetOf = (source: number, level: number): number =>
    (Math.floor((source * groupCount) / sources) + level) % groupCount;
  const direct = Array.from({length: groupCount}, (_, target) =>
    Array.from({length: fullLevels}, (_, level) => level).flatMap((level) =>
      sourceIds.flatMap((sourceId, source): KobSeat[] =>
        targetOf(source, level) === target
          ? [{kind: "place", level, sourceId, label: `${level + 1}º do Grupo ${sourceId}`}]
          : [])));

  const firstExtra = fullLevels * sources;
  return Array.from({length: entrants - firstExtra}, (_, i) => i).reduce<KobSeat[][]>((groups, i) => {
    const smallest = Math.min(...groups.map((group) => group.length));
    const target = groups.findIndex((group) => group.length === smallest);
    const seat: KobSeat = {kind: "rank", index: firstExtra + i, label: `${i + 1}º melhor ${fullLevels + 1}º`};
    return groups.map((group, g) => (g === target ? [...group, seat] : group));
  }, direct);
}

/** As fases depois da classificatória, com a vaga de cada classificado. */
export function kobStageLayouts(
  config: Pick<KobConfig, "qualifiers" | "stages">,
  firstGroupIds: readonly string[],
): KobStageLayout[] {
  return kobLaterStages(config).reduce<{layouts: KobStageLayout[]; sources: readonly string[]; entrants: number}>(
    ({layouts, sources, entrants}, {groupCount, qualifiers}, i) => {
      const stage = i + 2;
      const ids = stageGroupIds(stage, groupCount);
      const groups = seatGroups(entrants, sources, groupCount).map((seats, g) => ({id: ids[g]!, seats}));
      return {layouts: [...layouts, {stage, groups}], sources: ids, entrants: qualifiers};
    },
    {layouts: [], sources: firstGroupIds, entrants: config.qualifiers},
  ).layouts;
}

/** Os rótulos das duas vagas da final, na ordem de quem escolhe o parceiro primeiro. */
export function kobFinalistLabels(decisiveStage: number): string[] {
  const origin = decisiveStage === 1 ? "do grupo" : `da ${decisiveStage}ª fase`;
  return Array.from({length: KOB_FINALIST_COUNT}, (_, i) => `${i + 1}º ${origin}`);
}

/**
 * Os classificados nas suas vagas. `qualified` está na ordem do corte, com um
 * atleta de cada grupo de origem em cada nível completo; `sourceOf` diz o grupo
 * de onde o atleta veio.
 */
export function kobSeatAthletes(
  groups: readonly KobStageGroup[],
  qualified: readonly string[],
  sourceIds: readonly string[],
  sourceOf: (teamId: string) => string | undefined,
): Array<{id: string; teamIds: string[]}> {
  const occupant = (seat: KobSeat): string => {
    if (seat.kind === "rank") return qualified[seat.index]!;
    const start = seat.level * sourceIds.length;
    return qualified.slice(start, start + sourceIds.length).find((id) => sourceOf(id) === seat.sourceId)!;
  };
  return groups.map(({id, seats}) => ({id, teamIds: seats.map(occupant)}));
}
