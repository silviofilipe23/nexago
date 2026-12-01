import {HttpsError} from "firebase-functions/v2/https";
import type {DocumentReference, Firestore} from "firebase-admin/firestore";
import {Timestamp} from "firebase-admin/firestore";
import {artifactsInscriptionsPath} from "./firebase-paths";
import {
  findCategoryIndex,
  resolveCategoryCapacity,
} from "./tournament-category-capacity";
import {annotateSpotPass, findClaimableSpotPass} from "./tournament-spot-pass";
import {qualifyLinkOfQualifier} from "./qualify-link";
import {
  crossRegistrationBlock,
  qualifyCounterpartCategoryId,
} from "./qualify-registration-rules";

export {resolveCategoryCapacity};

export type TournamentData = Record<string, unknown>;

export async function loadTournamentData(
  db: Firestore,
  projectId: string,
  tournamentId: string,
): Promise<TournamentData | null> {
  let snap = await db.doc(`tournaments/${tournamentId}`).get();
  if (!snap.exists) {
    snap = await db
      .doc(`artifacts/${projectId}/public/data/tournaments/${tournamentId}`)
      .get();
  }
  if (!snap.exists) return null;
  return snap.data() ?? null;
}

/**
 * O documento de onde `loadTournamentData` leu este torneio.
 *
 * Os dois caminhos não são espelhados — cada torneio mora em UM deles —, então quem for
 * ESCREVER no torneio precisa da mesma cascata da leitura, ou grava num doc que ninguém lê.
 */
export async function resolveTournamentDocRef(
  db: Firestore,
  projectId: string,
  tournamentId: string,
): Promise<DocumentReference | null> {
  const top = db.doc(`tournaments/${tournamentId}`);
  if ((await top.get()).exists) return top;
  const legacy = db.doc(
    `artifacts/${projectId}/public/data/tournaments/${tournamentId}`,
  );
  return (await legacy.get()).exists ? legacy : null;
}

function normalizeListingStatus(raw: unknown): string {
  return String(raw ?? "").trim().toLowerCase().replace(/_/g, " ");
}

function isRegistrationListingClosed(listingStatus: unknown): boolean {
  const n = normalizeListingStatus(listingStatus);
  return (
    n === "closed" ||
    n === "inscrições encerradas" ||
    n === "inscricoes encerradas"
  );
}

export function findCategory(
  tournament: TournamentData,
  categoryId: string,
): Record<string, unknown> | null {
  const categories = (tournament.categories || []) as Array<
    Record<string, unknown>
  >;
  const index = findCategoryIndex(categories, categoryId);
  return index < 0 ? null : categories[index];
}

/** Copy única do bloqueio da reserva solo em torneio de dupla já formada. */
export const FORMED_PAIR_REQUIRED_MESSAGE =
  "Este torneio exige dupla já formada. Convide seu parceiro: a vaga é " +
  "criada quando ele aceitar o convite.";

/**
 * Torneio exige DUPLA JÁ FORMADA: não há reserva solo, a inscrição nasce
 * quando o parceiro aceita o convite (`tournaments/{id}.requireFormedPair`).
 *
 * Ausente = `false` = comportamento histórico (o atleta reserva a vaga sozinho
 * e chama o parceiro depois), então torneio antigo não muda de regra.
 */
export function requiresFormedPair(
  tournament: TournamentData | null | undefined,
): boolean {
  return tournament?.requireFormedPair === true;
}

/** Taxa de inscrição da categoria (por `id`, `categoryId` ou `categoryName`). */
export function resolveCategoryEntryFee(
  tournament: TournamentData,
  categoryKey: string,
): number {
  const category = findCategory(tournament, categoryKey);
  if (!category) return 0;
  const raw = category.entryFee;
  if (typeof raw === "number" && Number.isFinite(raw)) return raw;
  if (typeof raw === "string") {
    const parsed = Number.parseFloat(raw);
    return Number.isFinite(parsed) ? parsed : 0;
  }
  return 0;
}

/**
 * Rótulo visível da categoria (`label`, senão o nome), ou a própria chave.
 *
 * A chave que chega das telas é o `categories[].id`, então casar só por
 * `categoryName` não acha nada e o texto sai com o id cru na cara do atleta —
 * era o que acontecia no push de "chave publicada". `findCategory` aceita as
 * quatro chaves, o que mantém de pé o torneio legado cuja categoria não tem
 * `id` e é referenciada pelo próprio nome.
 */
export function resolveCategoryLabel(
  tournament: TournamentData,
  categoryKey: string,
): string {
  const category = findCategory(tournament, categoryKey);
  const label = String(
    category?.label ?? category?.categoryName ?? category?.name ?? categoryKey,
  ).trim();
  return label || categoryKey.trim();
}

/** Chaves equivalentes da categoria (`id`, `categoryId`, `categoryName`) para inscrições legadas. */
export function resolveCategoryMatchKeys(
  tournament: TournamentData,
  categoryKey: string,
): Set<string> {
  const keys = new Set<string>();
  const trimmed = categoryKey.trim();
  if (trimmed) keys.add(trimmed);
  const category = findCategory(tournament, trimmed);
  if (!category) return keys;
  for (const field of ["id", "categoryId", "categoryName", "name"] as const) {
    const value = String(category[field] ?? "").trim();
    if (value) keys.add(value);
  }
  return keys;
}

/**
 * Opções do guard.
 *
 * `allowClosedRegistration` existe para o organizador inscrever uma dupla depois do prazo
 * (`organizerCreateTeamRegistration`): pula SÓ as travas de calendário/vitrine — listagem
 * fechada, `registrationClosesAt` vencido, `registrationOpensAt` futuro e
 * `category.registrationClosed`. Torneio em rascunho/programado/cancelado e categoria concluída
 * continuam barrando: essas não são "o atleta perdeu o prazo", são estados em que uma inscrição
 * nova corrompe a competição. Categoria lotada continua barrando também, a menos que o chamador
 * peça `allowCapacityExpansion` — aí o desfecho é dele — ou que um dos `claimantUids` tenha
 * passe de vaga vivo, caso em que a lotação é aberta para aquela pessoa e só para ela.
 */
export interface RegistrationGuardOptions {
  allowClosedRegistration?: boolean;

  /**
   * O chamador sabe abrir uma vaga a mais e quer decidir sozinho o que fazer com a categoria
   * lotada (`organizerCreateTeamRegistration`, inscrevendo atleta convidado).
   *
   * Com isto ligado, lotação deixa de ser um desfecho aqui dentro: o guard não manda para a
   * fila nem lança "Categoria lotada" — só ANOTA o estado em `__capacityFull` e deixa passar.
   * Quem recebe é que resolve subir o teto ou recusar; sem a opção, nada muda.
   */
  allowCapacityExpansion?: boolean;

  /**
   * Inscrição que JÁ ocupa uma vaga e não deve contar contra si mesma.
   *
   * Sem isto, confirmar uma inscrição existente numa categoria cheia a jogaria
   * na fila de espera — e ela é justamente uma das que enchem a categoria.
   * Usado por quem confirma/paga uma inscrição que já existe (PIX, confirmação
   * gratuita, reserva direta com o organizador).
   */
  occupancyExcludesRegistrationId?: string;

  /**
   * Atletas que vão ficar NA inscrição — é entre eles que se procura um passe de vaga
   * ([[tournament-spot-pass]]) quando a categoria está lotada.
   *
   * Plural porque o dono do passe nem sempre é quem chama a callable: em torneio que exige
   * dupla já formada a inscrição nasce no ACEITE do convite, e quem chama ali é o parceiro.
   * Vazio ou ausente = ninguém tem passe, e lotação segue resolvendo como sempre resolveu.
   */
  claimantUids?: string[];

  /**
   * Atletas que vão ficar NA inscrição — é entre eles que se procura inscrição na categoria
   * "do outro lado" do qualify (quem está no qualify não entra na principal, e vice-versa).
   *
   * Não decide passe de vaga (isso é `claimantUids`). Só pesa quando a categoria tem vínculo de
   * qualify: torneio sem o mapa `qualify` não faz leitura nenhuma a mais.
   */
  entrantUids?: string[];
}

/** Retrato da categoria lotada, anotado pelo guard sob `allowCapacityExpansion`. */
export interface CategoryCapacityFull {
  capacity: number;
  occupied: number;
}

/** Lê o `__capacityFull` anotado pelo guard; `null` quando ainda cabia alguém. */
export function categoryCapacityFullOf(
  tournament: TournamentData,
): CategoryCapacityFull | null {
  const raw = tournament.__capacityFull;
  if (!raw || typeof raw !== "object") return null;
  const {capacity, occupied} = raw as Record<string, unknown>;
  if (typeof capacity !== "number" || typeof occupied !== "number") return null;
  return {capacity, occupied};
}

/**
 * Vagas ocupadas na categoria: a CONTAGEM dos documentos de inscrição
 * (1 doc = 1 dupla/equipe), que é a única fonte exata — cancelamento faz hard
 * delete. Fila de espera não ocupa vaga.
 *
 * Antes desta conta o guard lia `categories[].spotsLeft`, contador que nasce
 * igual à capacidade e que ninguém decrementa: uma categoria de 1 dupla
 * aceitava quantas quisesse, e a única trava real era a tela do app.
 */
async function countCategoryOccupancy(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryKeys: Set<string>,
  excludeRegistrationId: string,
): Promise<number> {
  // `in` aceita no máximo 10 valores; as chaves equivalentes de uma categoria
  // são 4 no pior caso (id, categoryId, categoryName, name).
  const keys = [...categoryKeys].filter((key) => key.length > 0).slice(0, 10);
  if (keys.length === 0) return 0;

  const snap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "in", keys)
    .get();

  let occupied = 0;
  for (const doc of snap.docs) {
    if (doc.id === excludeRegistrationId) continue;
    if (doc.data()?.waitlist === true) continue;
    occupied++;
  }
  return occupied;
}

/** `array-contains-any` aceita no máximo 30 valores. */
const ARRAY_CONTAINS_ANY_LIMIT = 30;

/**
 * Recusa a inscrição quando um dos atletas já está na categoria "do outro lado" do qualify.
 * Categoria sem vínculo (ou sem atletas informados) sai sem ler nada.
 */
async function assertNoCrossQualifyRegistration(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  tournament: TournamentData,
  categoryKey: string,
  entrantUids: readonly string[],
): Promise<void> {
  const counterpartId = qualifyCounterpartCategoryId(tournament, categoryKey);
  if (counterpartId == null) return;
  const uids = [...new Set(entrantUids.map((uid) => uid.trim()).filter((uid) => uid !== ""))]
    .slice(0, ARRAY_CONTAINS_ANY_LIMIT);
  if (uids.length === 0) return;

  const snap = await db
    .collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("participantUids", "array-contains-any", uids)
    .get();

  const message = crossRegistrationBlock({
    counterpartCategoryKeys: resolveCategoryMatchKeys(tournament, counterpartId),
    // Quem se inscreve no qualify esbarra na principal, e vice-versa.
    counterpart: qualifyLinkOfQualifier(tournament, categoryKey) ? "main" : "qualify",
    entrantUids: uids,
    tournamentInscriptions: snap.docs.map((doc) => {
      const data = doc.data() ?? {};
      return {
        categoryId: String(data.categoryId ?? ""),
        participantUids: Array.isArray(data.participantUids) ?
          data.participantUids.map((uid: unknown) => String(uid)) : [],
        createdVia: typeof data.createdVia === "string" ? data.createdVia : undefined,
      };
    }),
  });
  if (message) throw new HttpsError("failed-precondition", message);
}

/** Bloqueia inscrição/convite/PIX quando torneio ou categoria está fechado. */
export async function assertTournamentAcceptsRegistration(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId?: string,
  options?: RegistrationGuardOptions,
): Promise<TournamentData> {
  const allowClosed = options?.allowClosedRegistration === true;
  const tournament = await loadTournamentData(db, projectId, tournamentId);
  if (!tournament) {
    throw new HttpsError("not-found", "Torneio não encontrado.");
  }

  const listingStatus = tournament.listingStatus ?? tournament.status;
  const statusNorm = normalizeListingStatus(listingStatus);

  if (
    statusNorm === "draft" ||
    statusNorm === "programado" ||
    statusNorm === "cancelled" ||
    statusNorm === "canceled" ||
    statusNorm === "cancelado"
    || statusNorm === "cancelada"
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Este torneio não aceita novas inscrições.",
    );
  }

  if (!allowClosed && isRegistrationListingClosed(listingStatus)) {
    throw new HttpsError(
      "failed-precondition",
      "Inscrições encerradas para este torneio.",
    );
  }

  const closesAt = tournament.registrationClosesAt;
  if (
    !allowClosed &&
    closesAt instanceof Timestamp &&
    closesAt.toMillis() < Date.now()
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Prazo de inscrição encerrado.",
    );
  }

  const opensAt = tournament.registrationOpensAt;
  if (
    !allowClosed &&
    opensAt instanceof Timestamp &&
    opensAt.toMillis() > Date.now()
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Prazo de inscrição ainda não iniciado.",
    );
  }

  const categoryKey = categoryId?.trim() ?? "";
  if (categoryKey.length > 0) {
    const category = findCategory(tournament, categoryKey);
    if (!category) {
      throw new HttpsError("not-found", "Categoria não encontrada.");
    }
    if (!allowClosed && category.registrationClosed === true) {
      throw new HttpsError(
        "failed-precondition",
        "Inscrições encerradas nesta categoria.",
      );
    }
    if (category.isCompleted === true) {
      throw new HttpsError(
        "failed-precondition",
        "Categoria já concluída.",
      );
    }

    await assertNoCrossQualifyRegistration(
      db,
      projectId,
      tournamentId,
      tournament,
      categoryKey,
      options?.entrantUids ?? [],
    );

    // Capacidade: se lotado e fila ativa, a inscrição entra na fila.
    // (A marcação real de `waitlist` é feita pelas funções que persistem a inscrição,
    // usando o campo interno `__shouldWaitlist` retornado aqui.)
    const capacity = resolveCategoryCapacity(category);
    if (capacity != null) {
      const categoryKeys = resolveCategoryMatchKeys(tournament, categoryKey);
      const occupied = await countCategoryOccupancy(
        db,
        projectId,
        tournamentId,
        categoryKeys,
        options?.occupancyExcludesRegistrationId?.trim() ?? "",
      );
      if (occupied >= capacity) {
        // Ordem dos desfechos da lotação: o organizador (que decide sozinho), o passe nominal
        // do convidado, a fila de espera e, por fim, a recusa.
        const pass =
          options?.allowCapacityExpansion === true ?
            null :
            await findClaimableSpotPass({
              db,
              tournament,
              tournamentId,
              categoryKeys,
              claimantUids: options?.claimantUids ?? [],
            });

        if (options?.allowCapacityExpansion === true) {
          // Quem pediu a opção decide o desfecho — aqui só fica o retrato do que se viu.
          (tournament as TournamentData).__capacityFull = {capacity, occupied};
        } else if (pass) {
          // Vaga liberada nominalmente: não vai para a fila nem é recusada. Quem persistir a
          // inscrição sobe o teto (é para isso que `__capacityFull` também fica aqui) e queima
          // o passe na MESMA transação.
          annotateSpotPass(tournament as TournamentData, pass);
          (tournament as TournamentData).__capacityFull = {capacity, occupied};
        } else if (tournament.waitlistEnabled !== false) {
          (tournament as TournamentData).__shouldWaitlist = true;
        } else {
          throw new HttpsError(
            "failed-precondition",
            "Categoria lotada.",
          );
        }
      }
    }
  }

  return tournament;
}
