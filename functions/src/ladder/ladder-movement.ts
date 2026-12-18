/**
 * Ranking Escada: sobe e desce no fechamento da rodada.
 *
 * Cada atleta ganha um grupo-alvo (grupo atual + deslocamento, limitado ao
 * primeiro e ao último). A nova lista ordena por (grupo-alvo, colocação,
 * grupo de origem); o corte em grupos da próxima rodada é feito depois, por
 * quem chama. Isso reproduz a tabela do regulamento no topo (Grupo 1 fica com
 * 1º e 2º do 1 e os primeiros do 2 e do 3; o 2º do 2 fica no 2) e o espelho no
 * fim da lista (o 3º do penúltimo grupo fica).
 */
import type {AthleteOutcome} from "./ladder-standings";

export interface MovementInput {
  /** Resultado de cada grupo, na ordem da lista (índice 0 = Grupo 1). */
  readonly groups: readonly (readonly AthleteOutcome[])[];
  /** Quem ficou sem grupo na rodada (fim da lista), na ordem. Mantêm a posição relativa. */
  readonly idle?: readonly string[];
  /** Saem da lista (exclusão ou desistência). */
  readonly removed?: ReadonlySet<string>;
  /** Novatos, na ordem de inscrição; entram no fim. */
  readonly newcomers?: readonly string[];
}

export interface MovedAthlete {
  readonly uid: string;
  /** Grupo de origem (0-based); `null` para ocioso ou novato. */
  readonly fromGroup: number | null;
  readonly targetGroup: number | null;
}

interface Candidate extends MovedAthlete {
  readonly place: number;
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

/** Nova ordem da lista (uids), sem buracos. */
export function nextLadderOrder(input: MovementInput): MovedAthlete[] {
  const lastGroup = input.groups.length - 1;
  const removed = input.removed ?? new Set<string>();
  const candidates: Candidate[] = [];
  input.groups.forEach((group, groupIndex) => {
    for (const athlete of group) {
      candidates.push({
        uid: athlete.uid,
        fromGroup: groupIndex,
        targetGroup: clamp(groupIndex + athlete.delta, 0, lastGroup),
        // Quem levou W.O. fica atrás de todo mundo que caiu no mesmo grupo-alvo.
        place: athlete.walkover ? Number.MAX_SAFE_INTEGER : athlete.place,
      });
    }
  });
  const sorted = [...candidates].sort((x, y) =>
    x.targetGroup! - y.targetGroup! ||
    x.place - y.place ||
    x.fromGroup! - y.fromGroup!);
  const tail: MovedAthlete[] = [
    ...(input.idle ?? []).map((uid) => ({uid, fromGroup: null, targetGroup: null})),
    ...(input.newcomers ?? []).map((uid) => ({uid, fromGroup: null, targetGroup: null})),
  ];
  const seen = new Set<string>();
  const out: MovedAthlete[] = [];
  for (const athlete of [...sorted.map(({uid, fromGroup, targetGroup}) => ({uid, fromGroup, targetGroup})), ...tail]) {
    if (removed.has(athlete.uid) || seen.has(athlete.uid)) continue;
    seen.add(athlete.uid);
    out.push(athlete);
  }
  return out;
}

/**
 * Dentro de cada grupo novo, quem veio de grupo mais alto fica na frente
 * (origem, depois a ordem que já tinham). Ociosos e novatos vão para o fim do
 * grupo em que caírem.
 */
export function orderWithinGroup(members: readonly MovedAthlete[]): MovedAthlete[] {
  return members
    .map((m, i) => ({m, i}))
    .sort((x, y) =>
      (x.m.fromGroup ?? Number.MAX_SAFE_INTEGER) - (y.m.fromGroup ?? Number.MAX_SAFE_INTEGER) ||
      x.i - y.i)
    .map(({m}) => m);
}
