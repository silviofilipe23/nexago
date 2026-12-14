import type { ClubParticipant } from './club.model';

/** Ordenações da lista da sessão no painel. A lista chega do Firestore por `joinedAt`. */
export type ClubParticipantSort = 'arrival' | 'name' | 'payment';

export const CLUB_PARTICIPANT_SORT_LABEL: Record<ClubParticipantSort, string> = {
  arrival: 'Chegada',
  name: 'Nome',
  payment: 'Pagamento',
};

export const CLUB_PARTICIPANT_SORTS: readonly ClubParticipantSort[] = ['arrival', 'name', 'payment'];

/** Linha da lista: o participante e a posição em que entrou (1 = primeiro a chegar),
 *  que não muda quando a ordenação muda — é o número da "lista do WhatsApp". */
export interface ClubParticipantRow {
  participant: ClubParticipant;
  position: number;
}

/** Quem ainda deve vem primeiro (PIX pendente, depois a pagar na arena), depois os pagos,
 *  por último quem saiu da lista (expirado, cancelado, estornado). */
function paymentRank(p: ClubParticipant): number {
  if (p.status === 'pending_payment') return 0;
  if (p.status !== 'confirmed') return 3;
  if (p.paymentMethod === 'onsite' && !p.onsitePaid) return 1;
  return 2;
}

function compareName(a: ClubParticipant, b: ClubParticipant): number {
  return a.athleteName.localeCompare(b.athleteName, 'pt-BR', { sensitivity: 'base' });
}

/** Ordena sem mexer na lista original; empates caem na ordem de chegada. */
export function sortClubParticipants(
  participants: readonly ClubParticipant[],
  sort: ClubParticipantSort,
): ClubParticipantRow[] {
  const rows = participants.map((participant, i) => ({ participant, position: i + 1 }));
  if (sort === 'arrival') return rows;

  const compare =
    sort === 'name'
      ? (a: ClubParticipantRow, b: ClubParticipantRow) => compareName(a.participant, b.participant)
      : (a: ClubParticipantRow, b: ClubParticipantRow) => paymentRank(a.participant) - paymentRank(b.participant);

  return rows.sort((a, b) => compare(a, b) || a.position - b.position);
}
