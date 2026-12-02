/**
 * Remanejamento principal ↔ qualify — decisões puras, sem Firestore.
 *
 * Regra do dono (02/12/2026): as duplas de maior habilidade garantem vaga na principal até ela
 * encher; só depois as demais vão para o qualify. A distribuição automática segue SEMPRE a
 * pontuação; a troca manual de duas duplas só avisa (no portal) quando inverte a ordem.
 * Design: docs/superpowers/specs/2026-12-02-qualify-remanejo-por-nivel-design.md
 */
import {
  qualifySideMoveTarget,
  type QualifySide,
  type QualifySideMoveBlock,
  type QualifySideMoveTarget,
} from "./qualify-side-move";

export interface RebalanceEntry {
  registrationId: string;
  side: QualifySide;
  /** Soma dos níveis declarados (`teamStrength`); `null` = algum atleta sem nível. */
  points: number | null;
  /** Rating composto; `null` = sem rating consolidado. */
  rating: number | null;
  createdAtMs: number | null;
}

export interface RebalanceMove {
  registrationId: string;
  toSide: QualifySide;
}

export interface RebalanceBlock {
  ok: false;
  reason:
    | QualifySideMoveBlock["reason"]
    | "qualify_full"
    | "main_no_capacity"
    | "not_counterparts"
    | "plan_changed";
  message: string;
}

/** `null` vai para o fim; senão, maior primeiro. */
function descNullsLast(a: number | null, b: number | null): number {
  if (a === b) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return b - a;
}

/**
 * Ordem de prioridade para a principal: pontos, rating (desempate), e no empate total quem já
 * está na principal, quem se inscreveu antes e o id — reproduzível e sem mexer à toa.
 */
export function rankForMain(entries: readonly RebalanceEntry[]): RebalanceEntry[] {
  return [...entries].sort((a, b) =>
    descNullsLast(a.points, b.points) ||
    descNullsLast(a.rating, b.rating) ||
    (a.side === b.side ? 0 : a.side === "main" ? -1 : 1) ||
    (a.createdAtMs ?? Number.MAX_SAFE_INTEGER) - (b.createdAtMs ?? Number.MAX_SAFE_INTEGER) ||
    a.registrationId.localeCompare(b.registrationId));
}

/**
 * Quem muda de lado para a principal ter as `mainCapacity` mais fortes. Subidas primeiro, depois
 * descidas, cada grupo na ordem do ranking. `mainCapacity` já desconta as vagas promovidas.
 */
export function planLevelDistribution(params: {
  entries: readonly RebalanceEntry[];
  mainCapacity: number | null;
  qualifyCapacity: number | null;
}): {ok: true; moves: RebalanceMove[]; ranked: RebalanceEntry[]} | RebalanceBlock {
  // Sem limite na principal, "encher a principal" mandaria o qualify inteiro para cima.
  if (params.mainCapacity == null) {
    return {
      ok: false,
      reason: "main_no_capacity",
      message: "Defina o limite de vagas da chave principal antes de distribuir.",
    };
  }
  const ranked = rankForMain(params.entries);
  const mainCount = Math.max(0, Math.min(ranked.length, params.mainCapacity));
  const qualifyCount = ranked.length - mainCount;
  if (params.qualifyCapacity != null && qualifyCount > params.qualifyCapacity) {
    return {
      ok: false,
      reason: "qualify_full",
      message: `Não cabem todas: sobram ${qualifyCount} duplas para ${params.qualifyCapacity} vagas do qualify.`,
    };
  }
  const up = ranked.slice(0, mainCount).filter((e) => e.side === "qualify");
  const down = ranked.slice(mainCount).filter((e) => e.side === "main");
  return {
    ok: true,
    ranked,
    moves: [
      ...up.map((e) => ({registrationId: e.registrationId, toSide: "main" as const})),
      ...down.map((e) => ({registrationId: e.registrationId, toSide: "qualify" as const})),
    ],
  };
}

/** Mesmo conjunto de movimentos, em qualquer ordem (repetição não vale como outro movimento). */
export function sameMoves(a: readonly RebalanceMove[], b: readonly RebalanceMove[]): boolean {
  const key = (m: RebalanceMove) => `${m.registrationId}>${m.toSide}`;
  const setA = new Set(a.map(key));
  const setB = new Set(b.map(key));
  return setA.size === a.length && setB.size === b.length && setA.size === setB.size &&
    [...setB].every((k) => setA.has(k));
}

/** As duas inscrições podem trocar de lado entre si? (sem olhar atletas nem cobranças) */
export function qualifySwapCheck(params: {
  tournament: Record<string, unknown>;
  a: Record<string, unknown>;
  b: Record<string, unknown>;
}): {ok: true; a: QualifySideMoveTarget; b: QualifySideMoveTarget} | RebalanceBlock {
  const a = qualifySideMoveTarget(params.tournament, params.a);
  if (!a.ok) return a;
  const b = qualifySideMoveTarget(params.tournament, params.b);
  if (!b.ok) return b;
  if (a.toCategoryId !== b.fromCategoryId || b.toCategoryId !== a.fromCategoryId) {
    return {
      ok: false,
      reason: "not_counterparts",
      message: "As duas duplas precisam estar em lados opostos da mesma categoria.",
    };
  }
  return {ok: true, a, b};
}
