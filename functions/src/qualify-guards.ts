import {
  QUALIFY_BRACKET_FORMAT,
  qualifyLinkOfMain,
  qualifyLinkOfQualifier,
} from "./qualify-link";
import {categoryBracketPublished} from "./tournament-category-bracket-status";
import {resolveCategoryMatchKeys} from "./tournament-registration-guards";

export interface QualifyBlock {
  reason: string;
  message: string;
}

const PENDING_MESSAGE = "Aguardando o fim do qualify para sortear a chave principal.";

/** O qualify terminou? `bracketStatus` ausente conta como "não concluído". */
function qualifyCompleted(
  tournament: Record<string, unknown>,
  qualifyCategoryId: string,
): boolean {
  const ops = tournament.categoryOps;
  if (!ops || typeof ops !== "object") return false;
  for (const key of resolveCategoryMatchKeys(tournament, qualifyCategoryId)) {
    const entry = (ops as Record<string, unknown>)[key];
    if (entry && typeof entry === "object" &&
      String((entry as Record<string, unknown>).bracketStatus ?? "").trim() === "completed") {
      return true;
    }
  }
  return false;
}

/** Travas da geração de chave ligadas ao qualify. `null` = pode gerar. */
export function qualifyGenerationBlock(input: {
  tournament: Record<string, unknown>;
  categoryId: string;
  format: string;
  paidTeamCount: number;
}): QualifyBlock | null {
  const {tournament, categoryId, format, paidTeamCount} = input;
  const asQualifier = qualifyLinkOfQualifier(tournament, categoryId);
  const isQualifyFormat = format === QUALIFY_BRACKET_FORMAT;

  if ((asQualifier !== null) !== isQualifyFormat) {
    return {
      reason: "qualify_format_mismatch",
      message: "Este formato não vale para esta categoria.",
    };
  }

  if (asQualifier) {
    const mainKeys = resolveCategoryMatchKeys(tournament, asQualifier.mainCategoryId);
    if (categoryBracketPublished(tournament, mainKeys)) {
      return {
        reason: "main_bracket_published",
        message: "A chave principal já foi publicada. O qualify não pode mais ser regerado.",
      };
    }
    if (paidTeamCount <= asQualifier.spots) {
      return {
        reason: "qualify_not_needed",
        message: "Há vagas para todos os inscritos. Use \"Classificar todos\".",
      };
    }
    return null;
  }

  const asMain = qualifyLinkOfMain(tournament, categoryId);
  if (asMain && !qualifyCompleted(tournament, asMain.qualifyCategoryId)) {
    return {reason: "qualify_pending", message: PENDING_MESSAGE};
  }
  return null;
}

/** Travas do Sorteio ao Vivo ligadas ao qualify. `null` = pode sortear. */
export function qualifyDrawSessionBlock(
  tournament: Record<string, unknown>,
  categoryId: string,
): QualifyBlock | null {
  if (qualifyLinkOfQualifier(tournament, categoryId)) {
    return {
      reason: "qualify_draw_unsupported",
      message: "O sorteio ao vivo não está disponível para o qualify.",
    };
  }
  const asMain = qualifyLinkOfMain(tournament, categoryId);
  if (asMain && !qualifyCompleted(tournament, asMain.qualifyCategoryId)) {
    return {reason: "qualify_pending", message: PENDING_MESSAGE};
  }
  return null;
}
