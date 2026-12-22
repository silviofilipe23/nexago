import {isMatchCompleted, isVacantKobMatch, normalizeMatchType} from "./match-status";
import {isQualifyCategory} from "./qualify-link";

export interface CompletionMatch {
  categoryId: string;
  matchType: string;
  status: unknown;
  /** Elenco da partida de Rei/Rainha da Praia; vazio = vaga. */
  kobTeamIds?: unknown;
}

/**
 * Verdadeiro para a decisão do título da categoria.
 *
 * `koc_final` entra aqui porque a rodada final do King of the Court É a decisão
 * — a tabela dela é o pódio, não existe "jogo da final". Sem esta linha a
 * categoria termina e o TORNEIO nunca fecha. `kob_final` é a decisão do
 * Rei/Rainha da Praia.
 *
 * `normalizeMatchType` troca `_` por espaço, daí a grafia com espaço.
 */
export function isFinalMatchType(matchType: string): boolean {
  const normalized = normalizeMatchType(matchType);
  return normalized === "final" || normalized === "koc final" || normalized === "kob final";
}

/**
 * O torneio está concluído quando TODAS as categorias têm uma grande final
 * já concluída. Categorias sem final concluída (inclusive sem chave gerada)
 * bloqueiam a conclusão — evita encerrar o torneio cedo demais. Vaga de final do
 * Rei/Rainha da Praia "encerrada" sem atletas não decide nada.
 */
export function allCategoryFinalsComplete(
  categoryIds: string[],
  matches: CompletionMatch[],
): boolean {
  const ids = categoryIds.map((c) => c.trim()).filter((c) => c.length > 0);
  if (ids.length === 0) return false;
  return ids.every((catId) =>
    matches.some(
      (m) =>
        m.categoryId === catId &&
        isFinalMatchType(m.matchType) &&
        isMatchCompleted(m.status) &&
        !isVacantKobMatch(m),
    ),
  );
}

/**
 * Categorias que decidem o encerramento do torneio: as canônicas
 * (`categories[].id`), sem as de qualify — o qualify não tem Final e só
 * alimenta a principal.
 */
export function completionCategoryIds(tournament: Record<string, unknown>): string[] {
  const categories = Array.isArray(tournament.categories) ?
    (tournament.categories as Array<Record<string, unknown>>) :
    [];
  return categories
    .map((c) => String(c?.id ?? "").trim())
    .filter((id) => id.length > 0 && !isQualifyCategory(tournament, id));
}

/** Status que já são terminais — não devem ser sobrescritos por "completed". */
export function isTerminalListingStatus(status: unknown): boolean {
  const s = String(status ?? "").trim().toLowerCase();
  return s === "completed" || s === "concluido" || s === "concluído" ||
    s === "cancelled" || s === "canceled" || s === "cancelado";
}
