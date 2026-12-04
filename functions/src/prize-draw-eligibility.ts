import type {Firestore} from "firebase-admin/firestore";
import {isPaidActiveInscription} from "./benefits-club-eligibility";
import {artifactsInscriptionsPath} from "./firebase-paths";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";

/**
 * Elegibilidade `registered` do sorteio de brindes: inscrição paga e fora da
 * lista de espera (`isPaid === true && waitlist !== true`) no torneio — a mesma
 * régua do Clube de Vantagens.
 */

type Raw = Record<string, unknown>;

/** Atletas com inscrição paga e ativa entre as inscrições dadas (do torneio). */
export function paidUidsFromInscriptions(inscriptions: readonly Raw[], tournamentId: string): Set<string> {
  const uids = new Set<string>();
  for (const d of inscriptions) {
    if (d["tournamentId"] !== tournamentId || !isPaidActiveInscription(d)) continue;
    for (const uid of registrationAthleteUids(d, null)) uids.add(uid);
  }
  return uids;
}

/** O uid tem inscrição paga e ativa no torneio? (consulta por `participantUids`). */
export async function hasPaidInscriptionInTournament(
  db: Firestore,
  uid: string,
  tournamentId: string,
): Promise<boolean> {
  const snap = await db
    .collection(artifactsInscriptionsPath())
    .where("participantUids", "array-contains", uid)
    .get();
  return paidUidsFromInscriptions(snap.docs.map((d) => d.data()), tournamentId).has(uid);
}

/** Todos os atletas pagos do torneio — usado na hora do sorteio. */
export async function paidUidsOfTournament(db: Firestore, tournamentId: string): Promise<Set<string>> {
  const snap = await db
    .collection(artifactsInscriptionsPath())
    .where("tournamentId", "==", tournamentId)
    .get();
  return paidUidsFromInscriptions(snap.docs.map((d) => d.data()), tournamentId);
}
