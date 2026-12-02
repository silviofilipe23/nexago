/**
 * Troca de lado no qualify — decisões puras, sem Firestore.
 *
 * O organizador escolhe, dupla a dupla, quem entra direto na chave principal e quem joga o
 * qualify. "Trocar de lado" é mudar a inscrição para a outra categoria do vínculo
 * `tournaments/{id}.qualify`; o documento do torneio (vagas diretas, vagas via qualify) não muda.
 * A callable (`organizer-qualify-side-move.ts`) lê o estado, pergunta aqui e grava.
 */
import {qualifyLinkOfMain, qualifyLinkOfQualifier} from "./qualify-link";
import {isPromotedRegistration} from "./qualify-registration-rules";
import {categoryBracketPublished} from "./tournament-category-bracket-status";
import {resolveCategoryMatchKeys} from "./tournament-registration-guards";

export type QualifySide = "main" | "qualify";

export interface QualifySideMoveTarget {
  ok: true;
  fromCategoryId: string;
  toCategoryId: string;
  toSide: QualifySide;
}

export interface QualifySideMoveBlock {
  ok: false;
  reason:
    | "not_linked"
    | "promoted"
    | "waitlist"
    | "bracket_published"
    | "category_full"
    | "athlete_on_other_side";
  message: string;
}

/** Para onde a inscrição vai, ou por que não pode trocar de lado (sem olhar as vagas). */
export function qualifySideMoveTarget(
  tournament: Record<string, unknown>,
  registration: Record<string, unknown>,
): QualifySideMoveTarget | QualifySideMoveBlock {
  const categoryKey = String(registration.categoryId ?? "").trim();
  const asQualifier = categoryKey ? qualifyLinkOfQualifier(tournament, categoryKey) : null;
  const asMain = categoryKey && !asQualifier ? qualifyLinkOfMain(tournament, categoryKey) : null;
  const link = asQualifier ?? asMain;
  if (!link) {
    return {ok: false, reason: "not_linked", message: "Esta categoria não tem qualify."};
  }
  if (isPromotedRegistration(registration)) {
    return {
      ok: false,
      reason: "promoted",
      message: "Esta vaga foi conquistada no qualify e não pode trocar de lado.",
    };
  }
  if (registration.waitlist === true) {
    return {
      ok: false,
      reason: "waitlist",
      message: "Tire a dupla da lista de espera antes de trocar de lado.",
    };
  }
  const published = [link.mainCategoryId, link.qualifyCategoryId].some((id) =>
    categoryBracketPublished(tournament, resolveCategoryMatchKeys(tournament, id)));
  if (published) {
    return {
      ok: false,
      reason: "bracket_published",
      message: "A chave já foi publicada. Não é mais possível trocar a dupla de lado.",
    };
  }
  return asQualifier ?
    {ok: true, fromCategoryId: link.qualifyCategoryId, toCategoryId: link.mainCategoryId, toSide: "main"} :
    {ok: true, fromCategoryId: link.mainCategoryId, toCategoryId: link.qualifyCategoryId, toSide: "qualify"};
}

/** Destino lotado? `capacity` vem de `resolveCategoryCapacity`; `occupied` exclui a fila de espera. */
export function qualifySideCapacityBlock(params: {
  toSide: QualifySide;
  capacity: number | null;
  occupied: number;
}): QualifySideMoveBlock | null {
  const {toSide, capacity, occupied} = params;
  if (capacity == null || occupied < capacity) return null;
  const message = toSide === "main" ?
    `As vagas diretas da chave principal estão preenchidas (${occupied} de ${capacity}).` :
    `O qualify está lotado (${occupied} de ${capacity}).`;
  return {ok: false, reason: "category_full", message};
}

/**
 * Algum atleta da dupla já tem OUTRA inscrição no destino (outra dupla, reserva solo)? A troca
 * deixaria a mesma pessoa na principal e no qualify ao mesmo tempo. `destinationInscriptions`
 * são todas as inscrições da categoria de destino, fila de espera inclusive.
 */
export function qualifySideAthleteClashBlock(params: {
  entrantUids: readonly string[];
  destinationInscriptions: ReadonlyArray<Record<string, unknown>>;
}): QualifySideMoveBlock | null {
  const entrants = new Set(params.entrantUids.map((u) => u.trim()).filter((u) => u !== ""));
  const clash = params.destinationInscriptions.some((insc) => {
    const uids = [
      ...(Array.isArray(insc.participantUids) ? insc.participantUids : []),
      insc.player1Id,
    ];
    return uids.some((uid) => entrants.has(String(uid ?? "").trim()));
  });
  if (!clash) return null;
  return {
    ok: false,
    reason: "athlete_on_other_side",
    message: "Um dos atletas já está inscrito do outro lado com outra dupla.",
  };
}

/**
 * Patch do doc da equipe, ou `null`. O doc pode ser compartilhado entre torneios: só muda quando
 * é deste torneio (ou legado sem `tournamentId`) e apontava para a categoria de origem.
 */
export function qualifySideTeamPatch(params: {
  team: Record<string, unknown> | null;
  tournamentId: string;
  fromKeys: ReadonlySet<string>;
  toCategoryId: string;
}): {categoryId: string} | null {
  const {team, tournamentId, fromKeys, toCategoryId} = params;
  if (!team) return null;
  const teamTournamentId = String(team.tournamentId ?? "").trim();
  if (teamTournamentId && teamTournamentId !== tournamentId) return null;
  if (!fromKeys.has(String(team.categoryId ?? "").trim())) return null;
  return {categoryId: toCategoryId};
}

/** Push aos atletas da dupla. `categoryName` é o nome da categoria PRINCIPAL. */
export function qualifySideMoveNotification(params: {
  toSide: QualifySide;
  categoryName: string;
}): {title: string; body: string} {
  if (params.toSide === "qualify") {
    return {
      title: "Sua dupla vai jogar o qualify",
      body: `O organizador moveu sua inscrição de ${params.categoryName} para o qualify.`,
    };
  }
  return {
    title: "Sua dupla entrou direto na chave principal",
    body: `O organizador moveu sua inscrição do qualify para a chave principal de ${params.categoryName}.`,
  };
}
