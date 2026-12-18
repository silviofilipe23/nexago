import {
  invitedEntryIdOf,
  isValidInviteToken,
  ladderInviteMessage,
  ladderInviteUrl,
  ladderPublicUrl,
  parseLadderEntry,
  parseLadderGroupRef,
  parseLadderRound,
  parseLadderSummary,
  whatsAppShareUrl,
  type LadderEntry,
} from '@nexago/ladders';
import {
  canJoinAsNewcomer,
  historyLines,
  initialsOf,
  joinErrorKind,
  ladderErrorMessage,
  ladderHeadline,
  listedCount,
  moveAriaLabel,
  moveOf,
  myEntry,
  rankRows,
} from './escada.logic';

function entry(id: string, over: Record<string, unknown> = {}): LadderEntry {
  return parseLadderEntry(id, { uid: id, divisionId: 'masc', category: 'B', status: 'active', name: id, ...over });
}

const LADDER = parseLadderSummary('L1', {
  name: 'Escada de Padel',
  sport: 'padel',
  status: 'running',
  currentRound: 3,
  divisions: [{ id: 'masc', label: 'Masculino', categories: ['A', 'B', 'C'] }],
  acceptsNewcomers: true,
});

describe('escada.logic', () => {
  describe('rankRows', () => {
    const entries = [
      entry('c', { position: 3, category: 'C' }),
      entry('a', { position: 1, category: 'A' }),
      entry('novo', { position: null, name: 'Zeca Novo' }),
      entry('b', { position: 2, history: [{ round: 2, group: 1, place: 1, delta: -2, outcome: 'played' }] }),
      entry('fora', { position: 4, status: 'withdrawn' }),
      entry('fem', { position: 1, divisionId: 'fem' }),
      parseLadderEntry('inv_x', { uid: null, divisionId: 'masc', category: 'C', status: 'invited', name: 'Convidada' }),
    ];
    const groups = [parseLadderGroupRef('3_masc_1', { round: 3, divisionId: 'masc', index: 1, athleteIds: ['a', 'b', 'c'] })];

    it('lista a divisão por posição, com quem não tem posição no fim e sem desistentes', () => {
      const rows = rankRows(entries, { divisionId: 'masc', category: null, groups, currentRound: 3, uid: null });
      expect(rows.map((r) => r.entryId)).toEqual(['a', 'b', 'c', 'inv_x', 'novo']);
    });

    it('mostra o grupo da rodada, a seta da última rodada e marca o convite e o atleta logado', () => {
      const rows = rankRows(entries, { divisionId: 'masc', category: null, groups, currentRound: 3, uid: 'b' });
      const b = rows.find((r) => r.entryId === 'b')!;
      expect(b.groupIndex).toBe(1);
      expect(b.move).toEqual({ delta: -2, walkover: false, tone: 'up', label: '▲ 2' });
      expect(b.isMe).toBeTrue();
      expect(rows.find((r) => r.entryId === 'inv_x')!.invited).toBeTrue();
      expect(rows.find((r) => r.entryId === 'novo')!.groupIndex).toBeNull();
    });

    it('ignora grupos de outra rodada e filtra por categoria', () => {
      const rows = rankRows(entries, { divisionId: 'masc', category: 'C', groups, currentRound: 4, uid: null });
      expect(rows.map((r) => r.entryId)).toEqual(['c', 'inv_x']);
      expect(rows[0]!.groupIndex).toBeNull();
    });
  });

  it('historyLines vem da rodada mais recente, com W.O. e rodada sem grupo', () => {
    const e = entry('x', {
      history: [
        { round: 1, group: 2, place: 4, delta: 2, outcome: 'played' },
        { round: 2, group: 3, place: 4, delta: 2, walkover: true, outcome: 'walkover' },
        { round: 3, group: null, place: null, delta: null, outcome: 'idle' },
      ],
    });
    expect(historyLines(e)).toEqual([
      { round: 3, text: 'Sem grupo nesta rodada', move: null },
      { round: 2, text: 'Grupo 3 · W.O.', move: { delta: 2, walkover: true, tone: 'down', label: '▼ 2' } },
      { round: 1, text: 'Grupo 2 · 4º do grupo', move: { delta: 2, walkover: false, tone: 'down', label: '▼ 2' } },
    ]);
  });

  it('moveOf e moveAriaLabel', () => {
    expect(moveOf(null, false)).toBeNull();
    expect(moveOf(0, false)?.label).toBe('=');
    expect(moveAriaLabel(-1)).toBe('Subiu 1 posição');
    expect(moveAriaLabel(2)).toBe('Desceu 2 posições');
    expect(moveAriaLabel(0)).toBe('Manteve a posição');
  });

  it('initialsOf', () => {
    expect(initialsOf('Ana Paula Souza')).toBe('AS');
    expect(initialsOf('joão')).toBe('J');
    expect(initialsOf('  ')).toBe('?');
  });

  it('myEntry e listedCount ignoram desistentes', () => {
    const list = [entry('u1'), entry('u2', { status: 'withdrawn' })];
    expect(myEntry(list, 'u1')?.id).toBe('u1');
    expect(myEntry(list, 'u2')).toBeNull();
    expect(myEntry(list, null)).toBeNull();
    expect(listedCount(list)).toBe(1);
  });

  it('canJoinAsNewcomer só com ranking aberto a novatos, ativo e o atleta fora', () => {
    expect(canJoinAsNewcomer(LADDER, null)).toBeTrue();
    expect(canJoinAsNewcomer(LADDER, entry('u1'))).toBeFalse();
    expect(canJoinAsNewcomer({ ...LADDER, acceptsNewcomers: false }, null)).toBeFalse();
    expect(canJoinAsNewcomer({ ...LADDER, status: 'closed' }, null)).toBeFalse();
  });

  describe('ladderHeadline', () => {
    it('rodada em andamento com o período em horário de Brasília', () => {
      // Rodada de 14/12 a 03/01: `endsAt` é a 0h de 04/01 em SP.
      const round = parseLadderRound('3', {
        startsAt: Date.UTC(2026, 11, 14, 3),
        endsAt: Date.UTC(2027, 0, 4, 3),
      });
      expect(ladderHeadline(LADDER, round)).toBe('Rodada 3 · de seg, 14/12 a dom, 03/01.');
      expect(ladderHeadline(LADDER, null)).toBe('Rodada 3 em andamento.');
    });

    it('rascunho, encerrado e cancelado', () => {
      expect(ladderHeadline({ ...LADDER, status: 'draft', firstRoundStartsOn: '2027-02-01' }, null)).toBe(
        'A 1ª rodada começa seg, 01/02.',
      );
      expect(ladderHeadline({ ...LADDER, status: 'closed' }, null)).toContain('encerrada');
      expect(ladderHeadline({ ...LADDER, status: 'cancelled' }, null)).toContain('cancelado');
    });
  });

  describe('erros da callable', () => {
    it('usa a frase do servidor e reconhece quem já está no ranking', () => {
      const used = { code: 'functions/not-found', message: 'Convite inválido ou já usado.' };
      expect(ladderErrorMessage(used, 'fallback')).toBe('Convite inválido ou já usado.');
      const member = { code: 'functions/already-exists', message: 'Você já está neste ranking.' };
      expect(joinErrorKind(member)).toBe('already_member');
      expect(joinErrorKind(used)).toBe('other');
    });

    it('nunca mostra o erro cru', () => {
      expect(ladderErrorMessage({ code: 'functions/internal', message: 'INTERNAL' }, 'Tente de novo.')).toBe(
        'Tente de novo.',
      );
      expect(ladderErrorMessage({ code: 'functions/unavailable' }, 'x')).toContain('Sem conexão');
    });
  });
});

describe('@nexago/ladders links', () => {
  it('montam o convite e a página pública fora dos prefixos do app', () => {
    expect(ladderPublicUrl('https://atleta.nexago.com.br/', 'L1')).toBe('https://atleta.nexago.com.br/ranking-escada/L1');
    expect(ladderInviteUrl('https://atleta.nexago.com.br', 'L1', 'tok_abcdefghijklmnop')).toBe(
      'https://atleta.nexago.com.br/ranking-escada/L1/convite/tok_abcdefghijklmnop',
    );
  });

  it('validam o token e derivam a entrada do convidado', () => {
    expect(isValidInviteToken('Ab3_-Ab3_-Ab3_-Ab3_-Ab')).toBeTrue();
    expect(isValidInviteToken('curto')).toBeFalse();
    expect(isValidInviteToken('com espaço no meio aqui')).toBeFalse();
    expect(invitedEntryIdOf('Ab3_-Ab3_-Ab3_-Ab3_-Ab')).toBe('inv_Ab3_-Ab3_-Ab');
  });

  it('a mensagem do WhatsApp cumprimenta pelo primeiro nome e leva o link', () => {
    const msg = ladderInviteMessage('Maria Clara', 'Escada de Padel', 'https://x/convite/t');
    expect(msg).toContain('Oi, Maria!');
    expect(msg).toContain('Escada de Padel');
    expect(whatsAppShareUrl(msg)).toBe(`https://wa.me/?text=${encodeURIComponent(msg)}`);
  });
});
