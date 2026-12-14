import type { ClubParticipant } from './club.model';
import { sortClubParticipants } from './club-participant-sort';

function participant(id: string, overrides: Partial<ClubParticipant> = {}): ClubParticipant {
  return {
    id,
    athleteId: id,
    athleteName: id,
    athletePhotoUrl: null,
    status: 'confirmed',
    paymentMethod: 'pix',
    onsitePaid: false,
    amountReais: 25,
    refundStatus: 'none',
    joinedAt: null,
    ...overrides,
  };
}

const names = (rows: { participant: ClubParticipant }[]): string[] => rows.map((r) => r.participant.athleteName);

describe('sortClubParticipants', () => {
  it('na ordem de chegada mantém a lista como veio e numera a posição', () => {
    const list = [participant('Zé'), participant('Ana'), participant('Bia')];

    const rows = sortClubParticipants(list, 'arrival');

    expect(names(rows)).toEqual(['Zé', 'Ana', 'Bia']);
    expect(rows.map((r) => r.position)).toEqual([1, 2, 3]);
  });

  it('por nome ordena A–Z em pt-BR, ignorando acento e caixa, e preserva a posição de chegada', () => {
    const list = [participant('zé'), participant('Ícaro'), participant('Ana'), participant('igor')];

    const rows = sortClubParticipants(list, 'name');

    expect(names(rows)).toEqual(['Ana', 'Ícaro', 'igor', 'zé']);
    expect(rows.map((r) => r.position)).toEqual([3, 2, 4, 1]);
  });

  it('por pagamento põe quem deve primeiro, depois pagos, depois quem saiu', () => {
    const list = [
      participant('cancelado', { status: 'canceled_refunded' }),
      participant('pix pago'),
      participant('onsite pago', { paymentMethod: 'onsite', onsitePaid: true }),
      participant('a pagar na arena', { paymentMethod: 'onsite' }),
      participant('expirado', { status: 'expired' }),
      participant('pix pendente', { status: 'pending_payment' }),
    ];

    const rows = sortClubParticipants(list, 'payment');

    expect(names(rows)).toEqual(['pix pendente', 'a pagar na arena', 'pix pago', 'onsite pago', 'cancelado', 'expirado']);
  });

  it('no empate de pagamento desempata pela chegada', () => {
    const list = [participant('B', { status: 'pending_payment' }), participant('A', { status: 'pending_payment' })];

    expect(names(sortClubParticipants(list, 'payment'))).toEqual(['B', 'A']);
  });

  it('não altera a lista original', () => {
    const list = [participant('Zé'), participant('Ana')];

    sortClubParticipants(list, 'name');

    expect(names(list.map((p) => ({ participant: p })))).toEqual(['Zé', 'Ana']);
  });
});
