import { collection, doc, getDoc, getDocs, query, where } from 'firebase/firestore';
import { httpsCallable } from 'firebase/functions';
import {
  parseLadderEntry,
  parseLadderSummary,
  type LadderEntry,
  type LadderSummary,
} from '../escadas/escada.model';
import {
  parseLadderGroup,
  parseLadderRound,
  sortGroups,
  type LadderGroup,
  type LadderRound,
} from '../escadas/escada-rodada.model';
import type { ScoreSet } from '@nexago/sports';
import { organizerFirestore } from './firestore';
import { organizerFunctions } from './functions';

/** Leituras e ações do Ranking Escada. Os docs têm leitura pública (é o ranking aberto) e
 *  escrita negada ao cliente: tudo que muda passa pela callable `ladderOrganizerAction`,
 *  que confere se quem chama é o gestor (`managerId`) ou admin. */

const LADDERS = 'ladders';
const ENTRIES = 'ladderEntries';
const ROUNDS = 'ladderRounds';
const GROUPS = 'ladderGroups';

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

// ── Rodada em andamento ───────────────────────────────────────────────────────

/** Rodadas do ranking (uma por doc; ~15 por temporada), da mais recente para a mais antiga. */
export async function listLadderRounds(ladderId: string): Promise<LadderRound[]> {
  const snap = await getDocs(collection(organizerFirestore(), LADDERS, ladderId, ROUNDS));
  return snap.docs.map((d) => parseLadderRound(d.id, d.data())).sort((x, y) => y.round - x.round);
}

/** Grupos de uma rodada, todas as divisões. Uma igualdade só (`round`), sem índice composto. */
export async function listRoundGroups(ladderId: string, round: number): Promise<LadderGroup[]> {
  const snap = await getDocs(query(collection(organizerFirestore(), LADDERS, ladderId, GROUPS), where('round', '==', round)));
  return sortGroups(snap.docs.map((d) => parseLadderGroup(d.id, d.data())));
}

export async function getLadderGroup(ladderId: string, groupId: string): Promise<LadderGroup | null> {
  const snap = await getDoc(doc(organizerFirestore(), LADDERS, ladderId, GROUPS, groupId));
  return snap.exists() ? parseLadderGroup(snap.id, snap.data()) : null;
}

export type LadderGameInput = { sets: ScoreSet[]; interrupted: boolean };

/** Placar do organizador: grava os jogos e já marca o grupo como confirmado. */
export function setLadderGroupResult(ladderId: string, groupId: string, games: LadderGameInput[]): Promise<void> {
  return organizerAction('setResult', { ladderId, groupId, games }).then(() => undefined);
}

/** `null` volta para a classificação calculada. */
export function setLadderManualOrder(ladderId: string, groupId: string, order: readonly string[] | null): Promise<void> {
  return organizerAction('setManualOrder', { ladderId, groupId, order }).then(() => undefined);
}

export function setLadderWalkover(ladderId: string, groupId: string, athleteId: string, walkover: boolean): Promise<void> {
  return organizerAction('setWalkover', { ladderId, groupId, athleteId, walkover }).then(() => undefined);
}

export function fixLadderGroupDate(ladderId: string, groupId: string, proposalId: string): Promise<void> {
  return organizerAction('fixDate', { ladderId, groupId, proposalId }).then(() => undefined);
}

/** Avisa quem marca o jogo do grupo que falta propor a data. O servidor aceita um por grupo a cada 24h. */
export function remindLadderScheduler(ladderId: string, groupId: string): Promise<{ remindedAtMs: number }> {
  return organizerAction('remindScheduler', { ladderId, groupId });
}

/** Fecha a rodada atual, aplica o sobe e desce e publica a próxima (`nextRound` nulo na última). */
export function closeLadderRound(ladderId: string): Promise<{ closedRound: number; nextRound: number | null }> {
  return organizerAction('closeRound', { ladderId });
}
