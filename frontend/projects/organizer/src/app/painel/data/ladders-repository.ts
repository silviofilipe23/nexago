import { collection, doc, getDoc, getDocs, query, where } from 'firebase/firestore';
import { httpsCallable } from 'firebase/functions';
import {
  parseLadderEntry,
  parseLadderSummary,
  type LadderEntry,
  type LadderSummary,
} from '../escadas/escada.model';
import { organizerFirestore } from './firestore';
import { organizerFunctions } from './functions';

/** Leituras e ações do Ranking Escada. Os docs têm leitura pública (é o ranking aberto) e
 *  escrita negada ao cliente: tudo que muda passa pela callable `ladderOrganizerAction`,
 *  que confere se quem chama é o gestor (`managerId`) ou admin. */

const LADDERS = 'ladders';
const ENTRIES = 'ladderEntries';

function organizerAction<T>(action: string, payload: Record<string, unknown>): Promise<T> {
  const callable = httpsCallable(organizerFunctions(), 'ladderOrganizerAction');
  return callable({ action, ...payload }).then((r) => (r.data ?? {}) as T);
}

/** Rankings do organizador. Uma igualdade só (`managerId`), sem índice composto. */
export async function listMyLadders(uid: string): Promise<LadderSummary[]> {
  const snap = await getDocs(query(collection(organizerFirestore(), LADDERS), where('managerId', '==', uid)));
  return snap.docs.map((d) => parseLadderSummary(d.id, d.data()));
}

export async function getLadder(ladderId: string): Promise<LadderSummary | null> {
  const snap = await getDoc(doc(organizerFirestore(), LADDERS, ladderId));
  return snap.exists() ? parseLadderSummary(snap.id, snap.data()) : null;
}

export async function listLadderEntries(ladderId: string): Promise<LadderEntry[]> {
  const snap = await getDocs(collection(organizerFirestore(), LADDERS, ladderId, ENTRIES));
  return snap.docs.map((d) => parseLadderEntry(d.id, d.data()));
}

export function createLadder(payload: Record<string, unknown>): Promise<{ ladderId: string }> {
  return organizerAction('create', payload);
}

/** Só no rascunho o servidor aceita trocar divisões e calendário. */
export function updateLadder(ladderId: string, patch: Record<string, unknown>): Promise<void> {
  return organizerAction('update', { ladderId, ...patch }).then(() => undefined);
}

export interface LadderInvite {
  entryId: string;
  name: string;
  token: string;
}

export function importLadderEntries(
  ladderId: string,
  divisionId: string,
  rows: Record<string, unknown>[],
): Promise<{ imported: number; invites: LadderInvite[] }> {
  return organizerAction('importEntries', { ladderId, divisionId, rows });
}

export function listLadderInvites(ladderId: string): Promise<{ invites: LadderInvite[] }> {
  return organizerAction('listInvites', { ladderId });
}

/** No rascunho apaga e renumera; com o ranking rodando, marca como desistente. */
export function removeLadderEntry(ladderId: string, entryId: string): Promise<void> {
  return organizerAction('removeEntry', { ladderId, entryId }).then(() => undefined);
}

export function publishLadderFirstRound(ladderId: string): Promise<{ round: number }> {
  return organizerAction('publishFirstRound', { ladderId });
}
