import { votingStandingsFromRaw, type VotingStandings } from './voting.logic';
import {
  shareVotingLink,
  votingCandidateName,
  votingCandidateRows,
  votingCategoryEntries,
  votingCategoryName,
  votingDecidedText,
  votingFinalRows,
  votingInitials,
  votingPartialRows,
  votingReturnPath,
  votingTournamentInfoFromRaw,
  votingWinnerNames,
} from './voting-view.logic';

const CANDIDATES = [
  { uid: 'u-rafa', teamId: 't1', name: 'Rafael Moura', teamLabel: 'dupla com Tiago Sena' },
  { uid: 'u-tiago', teamId: 't1', name: 'Tiago Sena', teamLabel: 'dupla com Rafael Moura' },
  { uid: 'u-caio', teamId: 't2', name: 'Caio Brandão', teamLabel: 'dupla com Lucas Prado' },
  { uid: 'u-lucas', teamId: 't2', name: 'Lucas Prado', teamLabel: 'dupla com Caio Brandão' },
  { uid: 'u-diego', teamId: 't3', name: 'Diego Furtado', teamLabel: 'dupla com Vitor Nery' },
];

function standings(over: Record<string, unknown> = {}): VotingStandings {
  return votingStandingsFromRaw({
    tournamentId: 'tid',
    categoryId: 'cat',
    phase: 'open',
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidateCount: CANDIDATES.length,
    candidates: CANDIDATES,
    voterCount: 10,
    leaders: [
      { uid: 'u-rafa', name: 'Rafael Moura', pct: 34 },
      { uid: 'u-caio', name: 'Caio Brandão', pct: 22 },
      { uid: 'u-diego', name: 'Diego Furtado', pct: 14 },
    ],
    othersCount: 2,
    othersPct: 30,
    ...over,
  })!;
}

describe('votingTournamentInfoFromRaw', () => {
  it('lê o nome do torneio e o nome de cada categoria pelo id (mesma ordem de id do app)', () => {
    const info = votingTournamentInfoFromRaw({
      name: 'Copa Areia Dourada',
      categories: [
        { id: 'c1', categoryName: 'Iniciante Masculino' },
        { categoryId: 'c2', name: 'Open Feminino' },
        { name: 'Sem id' },
        'lixo',
      ],
    });
    expect(info).toEqual({
      name: 'Copa Areia Dourada',
      categoryNames: { c1: 'Iniciante Masculino', c2: 'Open Feminino', 'Sem id': 'Sem id' },
      categoryOrder: ['c1', 'c2', 'Sem id'],
    });
  });

  it('doc ausente vira null; campos faltando viram vazio', () => {
    expect(votingTournamentInfoFromRaw(null)).toBeNull();
    expect(votingTournamentInfoFromRaw({})).toEqual({ name: '', categoryNames: {}, categoryOrder: [] });
  });
});

describe('votingCategoryName', () => {
  it('nunca mostra o categoryId cru (RC3)', () => {
    const info = { name: 'Copa', categoryNames: { c1: 'Iniciante Masculino' }, categoryOrder: ['c1'] };
    expect(votingCategoryName(info, 'c1')).toBe('Iniciante Masculino');
    expect(votingCategoryName(info, 'xYz123')).toBe('Categoria');
    expect(votingCategoryName(null, 'c1')).toBe('Categoria');
  });
});

describe('votingReturnPath', () => {
  it('volta para a mesma categoria (ou para o torneio)', () => {
    expect(votingReturnPath('t 1', 'c/1')).toBe('/votacao/t%201/c%2F1');
    expect(votingReturnPath('t1')).toBe('/votacao/t1');
  });
});

describe('votingInitials', () => {
  it('primeira e última inicial', () => {
    expect(votingInitials('Rafael Moura')).toBe('RM');
    expect(votingInitials('caio')).toBe('C');
    expect(votingInitials('  ')).toBe('?');
  });
});

describe('votingCandidateRows', () => {
  it('em open: líderes por %, depois os outros por nome; você e o parceiro no fim, desabilitados', () => {
    const rows = votingCandidateRows({ standings: standings(), viewerUid: 'u-tiago', query: '', showPct: true });
    expect(rows.map((r) => [r.uid, r.pct, r.state])).toEqual([
      ['u-caio', 22, 'enabled'],
      ['u-diego', 14, 'enabled'],
      ['u-lucas', null, 'enabled'],
      ['u-tiago', null, 'self'],
      ['u-rafa', 34, 'teammate'],
    ]);
    expect(rows[0]).toEqual(
      jasmine.objectContaining({ name: 'Caio Brandão', initials: 'CB', teamLabel: 'dupla com Lucas Prado' }),
    );
  });

  it('sem % (reta final, W1 escondido): nenhum número, ordem por nome', () => {
    const rows = votingCandidateRows({
      standings: standings({ phase: 'final_stretch', leaders: [] }),
      viewerUid: null,
      query: '',
      showPct: false,
    });
    expect(rows.every((r) => r.pct === null)).toBeTrue();
    expect(rows.map((r) => r.name)).toEqual([
      'Caio Brandão',
      'Diego Furtado',
      'Lucas Prado',
      'Rafael Moura',
      'Tiago Sena',
    ]);
  });

  it('a busca ignora maiúsculas e acentos', () => {
    const rows = votingCandidateRows({ standings: standings(), viewerUid: null, query: ' brandao ', showPct: true });
    expect(rows.map((r) => r.uid)).toEqual(['u-caio']);
  });
});

describe('votingPartialRows', () => {
  it('líderes + "Outros N" agregado', () => {
    expect(votingPartialRows(standings())).toEqual([
      { key: 'u-rafa', name: 'Rafael Moura', pct: 34, aggregate: false, highlight: false },
      { key: 'u-caio', name: 'Caio Brandão', pct: 22, aggregate: false, highlight: false },
      { key: 'u-diego', name: 'Diego Furtado', pct: 14, aggregate: false, highlight: false },
      { key: 'others', name: 'Outros 2', pct: 30, aggregate: true, highlight: false },
    ]);
  });

  it('sem outros, sem a linha agregada', () => {
    expect(votingPartialRows(standings({ othersCount: 0, othersPct: 0 })).length).toBe(3);
  });
});

describe('votingFinalRows', () => {
  it('uid vazio = linha agregada; vencedores em destaque', () => {
    const s = standings({
      phase: 'announced',
      winners: [{ uid: 'u-rafa', name: 'Rafael Moura', pct: 36 }],
      finalRows: [
        { uid: 'u-rafa', name: 'Rafael Moura', pct: 36 },
        { uid: 'u-caio', name: 'Caio Brandão', pct: 27 },
        { uid: '', name: 'Outros 3', pct: 37 },
      ],
    });
    expect(votingFinalRows(s)).toEqual([
      { key: 'u-rafa', name: 'Rafael Moura', pct: 36, aggregate: false, highlight: true },
      { key: 'u-caio', name: 'Caio Brandão', pct: 27, aggregate: false, highlight: false },
      { key: 'others', name: 'Outros 3', pct: 37, aggregate: true, highlight: false },
    ]);
  });
});

describe('votingWinnerNames', () => {
  it('junta os nomes do prêmio dividido', () => {
    const w = (name: string) => ({ uid: name, name, photoUrl: null, teamLabel: '', pct: 30 });
    expect(votingWinnerNames([w('Rafael Moura')])).toBe('Rafael Moura');
    expect(votingWinnerNames([w('A'), w('B')])).toBe('A e B');
    expect(votingWinnerNames([w('A'), w('B'), w('C')])).toBe('A, B e C');
  });
});

describe('votingCandidateName', () => {
  it('nome do candidato pelo uid, ou null', () => {
    expect(votingCandidateName(standings(), 'u-caio')).toBe('Caio Brandão');
    expect(votingCandidateName(standings(), 'u-fora')).toBeNull();
  });
});

describe('votingDecidedText', () => {
  it('texto do "Como foi decidido"', () => {
    const s = standings({ phase: 'announced', athleteVoters: 27, athleteTotal: 32, publicVoters: 86 });
    expect(votingDecidedText(s)).toBe(
      'Votaram 27 dos 32 atletas da categoria (cada voto vale 3) e 86 pessoas do público (cada voto vale 1). A votação fechou quando a final terminou.',
    );
  });

  it('singular quando é um só', () => {
    const s = standings({ phase: 'announced', athleteVoters: 1, athleteTotal: 32, publicVoters: 1 });
    expect(votingDecidedText(s)).toBe(
      'Votou 1 dos 32 atletas da categoria (cada voto vale 3) e 1 pessoa do público (cada voto vale 1). A votação fechou quando a final terminou.',
    );
  });

  it('sem os números, nada', () => {
    expect(votingDecidedText(standings())).toBe('');
  });
});

describe('votingCategoryEntries', () => {
  const info = {
    name: 'Copa',
    categoryNames: { c1: 'Iniciante Masculino', c2: 'Iniciante Feminino', c3: 'Open', c4: 'Duplas Mistas' },
    categoryOrder: ['c1', 'c2', 'c3', 'c4'],
  };

  it('só categorias com votação, na ordem do torneio; cancelada fica de fora', () => {
    const entries = votingCategoryEntries(info, {
      c3: standings({ categoryId: 'c3', phase: 'waiting' }),
      c1: standings({ categoryId: 'c1', phase: 'open' }),
      c4: standings({ categoryId: 'c4', phase: 'cancelled' }),
      c2: standings({ categoryId: 'c2', phase: 'announced', prizeText: '' }),
    });
    expect(entries).toEqual([
      {
        categoryId: 'c1',
        name: 'Iniciante Masculino',
        subtitle: 'Melhor jogador da competição · R$ 200,00 + Medalha',
        phase: 'open',
        linked: true,
      },
      { categoryId: 'c2', name: 'Iniciante Feminino', subtitle: 'Melhor jogador da competição', phase: 'announced', linked: true },
      { categoryId: 'c3', name: 'Open', subtitle: 'Abre quando a chave for publicada', phase: 'waiting', linked: false },
    ]);
  });

  it('categoria fora do doc do torneio entra como "Categoria", depois das conhecidas', () => {
    const entries = votingCategoryEntries(info, { zz: standings({ categoryId: 'zz' }) });
    expect(entries.map((e) => e.name)).toEqual(['Categoria']);
  });
});

describe('shareVotingLink', () => {
  const data = { title: 'Votação', text: 'Vote', url: 'https://x/votacao/t/c' };

  it('usa o compartilhar do sistema quando existe', async () => {
    const share = jasmine.createSpy('share').and.resolveTo();
    expect(await shareVotingLink({ share }, data)).toBe('shared');
    expect(share).toHaveBeenCalledWith(data);
  });

  it('cancelar o compartilhar não copia', async () => {
    const share = jasmine.createSpy('share').and.rejectWith(new DOMException('x', 'AbortError'));
    const writeText = jasmine.createSpy('writeText').and.resolveTo();
    expect(await shareVotingLink({ share, clipboard: { writeText } }, data)).toBe('cancelled');
    expect(writeText).not.toHaveBeenCalled();
  });

  it('sem compartilhar (ou se falhar), copia o link', async () => {
    const writeText = jasmine.createSpy('writeText').and.resolveTo();
    expect(await shareVotingLink({ clipboard: { writeText } }, data)).toBe('copied');
    expect(writeText).toHaveBeenCalledWith(data.url);
    const share = jasmine.createSpy('share').and.rejectWith(new Error('NotAllowed'));
    expect(await shareVotingLink({ share, clipboard: { writeText } }, data)).toBe('copied');
  });

  it('sem nada disponível, falha', async () => {
    const writeText = jasmine.createSpy('writeText').and.rejectWith(new Error('denied'));
    expect(await shareVotingLink({ clipboard: { writeText } }, data)).toBe('failed');
    expect(await shareVotingLink({}, data)).toBe('failed');
  });
});
