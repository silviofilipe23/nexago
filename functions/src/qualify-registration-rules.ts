/**
 * Regras de inscrição em torno do qualify — decisões puras, sem Firestore.
 *
 * Um atleta disputa OU o qualify OU a chave principal da mesma categoria: quem já está numa
 * não se inscreve na outra. A exceção é a própria promoção (`createdVia: "qualify"`), que põe
 * na principal justamente quem jogou o qualify.
 */
import {FieldValue} from "firebase-admin/firestore";
import {qualifyLinkOfMain, qualifyLinkOfQualifier} from "./qualify-link";
import {planCategoryCapacityShift} from "./tournament-category-capacity";

export const QUALIFY_CREATED_VIA = "qualify";

/** `reason` do `HttpsError` quando a ação não vale para a inscrição promovida. */
export const QUALIFY_PROMOTED_REASON = "qualify_promoted";
export const PROMOTED_PAYMENT_REVERT_MESSAGE =
  "Inscrição vinda do qualify: reverta o pagamento na inscrição do qualify.";
export const PROMOTED_SELF_CANCEL_MESSAGE =
  "Esta vaga veio do qualify. Peça o cancelamento ao organizador.";

export const CROSS_REGISTRATION_MAIN_MESSAGE =
  "Você já está inscrito na chave principal desta categoria.";
export const CROSS_REGISTRATION_QUALIFY_MESSAGE =
  "Você já está inscrito no qualify desta categoria.";

/** Inscrição criada pela promoção do qualify (vaga na principal ganha jogando o qualify). */
export function isPromotedRegistration(registration: Record<string, unknown>): boolean {
  return registration.createdVia === QUALIFY_CREATED_VIA;
}

/** Categoria "do outro lado" do vínculo, ou null. */
export function qualifyCounterpartCategoryId(
  tournament: Record<string, unknown>,
  categoryKey: string,
): string | null {
  const asQualifier = qualifyLinkOfQualifier(tournament, categoryKey);
  if (asQualifier) return asQualifier.mainCategoryId;
  const asMain = qualifyLinkOfMain(tournament, categoryKey);
  if (asMain) return asMain.qualifyCategoryId;
  return null;
}

export interface CrossRegistrationInput {
  /** Chaves que as inscrições da categoria contraparte podem carregar (id, nome legado…). */
  counterpartCategoryKeys: ReadonlySet<string>;
  /** Qual lado é a contraparte; escolhe a mensagem. Padrão: a principal. */
  counterpart?: "main" | "qualify";
  entrantUids: readonly string[];
  tournamentInscriptions: Array<{categoryId: string; participantUids: string[]; createdVia?: string}>;
}

/** Mensagem de recusa quando um dos atletas já está na categoria contraparte, ou null. */
export function crossRegistrationBlock(input: CrossRegistrationInput): string | null {
  const entrants = new Set(input.entrantUids.map((uid) => uid.trim()).filter((uid) => uid !== ""));
  if (entrants.size === 0) return null;

  const blocked = input.tournamentInscriptions.some((inscription) =>
    inscription.createdVia !== QUALIFY_CREATED_VIA &&
    input.counterpartCategoryKeys.has(String(inscription.categoryId ?? "").trim()) &&
    (inscription.participantUids ?? []).some((uid) => entrants.has(String(uid).trim())),
  );
  if (!blocked) return null;
  return input.counterpart === "qualify" ?
    CROSS_REGISTRATION_QUALIFY_MESSAGE :
    CROSS_REGISTRATION_MAIN_MESSAGE;
}

/**
 * O que a remoção de uma inscrição PROMOVIDA muda no doc do torneio: devolve a vaga que a
 * promoção abriu na principal, desconta o promovido e marca a inscrição do qualify como
 * desistente — sem isso a próxima sincronização a promoveria de novo.
 *
 * Gravar com `set(..., {merge: true})`: a chave do mapa `qualify` pode ser um nome legado com
 * ponto, que um caminho `qualify.<chave>.campo` quebraria. `null` quando a inscrição não é
 * promovida ou o vínculo sumiu.
 */
export function promotedRemovalTournamentPatch(params: {
  tournament: Record<string, unknown>;
  registration: Record<string, unknown>;
  /** Inscrições fora da fila na principal DEPOIS da remoção. */
  occupiedAfterRemoval: number;
}): Record<string, unknown> | null {
  const {tournament, registration} = params;
  if (!isPromotedRegistration(registration)) return null;

  const mainKey = String(registration.categoryId ?? "").trim();
  const link = qualifyLinkOfMain(tournament, mainKey);
  if (!link) return null;

  const qualifiedFrom = (registration.qualifiedFrom ?? {}) as Record<string, unknown>;
  const sourceInscriptionId = String(qualifiedFrom.inscriptionId ?? "").trim();

  const linkPatch: Record<string, unknown> = {promotedCount: FieldValue.increment(-1)};
  if (sourceInscriptionId) linkPatch.withdrawn = FieldValue.arrayUnion(sourceInscriptionId);

  const patch: Record<string, unknown> = {qualify: {[link.qualifyCategoryId]: linkPatch}};
  const shift = planCategoryCapacityShift({
    categories: Array.isArray(tournament.categories) ? tournament.categories : [],
    categoryKey: link.mainCategoryId,
    delta: -1,
    occupied: params.occupiedAfterRemoval,
  });
  if (shift) patch.categories = shift.categories;
  return patch;
}
