import { spTimeLabel } from '../data/schedule-format';
import type { VotingConfig, VotingLeader, VotingPhase, VotingStandings } from '../data/tournament-voting';
import { destaqueRowsOf, votingOnFor } from './transmissao-votacao';

const CATS = [
  { id: 'cat1', name: 'Intermediário Feminino' },
  { id: 'cat2', name: 'Iniciante Masculino' },
  { id: 'cat3', name: 'Livre Misto' },
];

const CONFIG: VotingConfig = {
  enabled: true,
  awardName: 'Melhor jogador da competição',
  categories: {
    cat1: { enabled: true, prizeText: '', customAwardName: null },
    cat2: { enabled: true, prizeText: '', customAwardName: null },
    cat3: { enabled: false, prizeText: '', customAwardName: null },
  },
};

function leader(name: string): VotingLeader {
  return { uid: name, name, photoUrl: null, teamLabel: '', pct: 30 };
}

function standing(phase: VotingPhase, over: Partial<VotingStandings> = {}): VotingStandings {
  return {
    tournamentId: 't1',
    categoryId: 'cat1',
    phase,
    awardLabel: '',
    prizeText: '',
    candidateCount: 0,
    candidates: [],
    voterCount: null,
    leaders: [],
    othersCount: null,
    othersPct: null,
    winners: [],
    sharedPrize: false,
    finalRows: [],
    athleteVoters: null,
    athleteTotal: null,
    publicVoters: null,
    openedAtMs: null,
    closedAtMs: null,
    announcedAtMs: null,
    ...over,
  };
}

describe('votingOnFor', () => {
  it('sem doc, chave geral desligada ou nenhuma categoria ligada: desligada', () => {
    expect(votingOnFor(null)).toBeFalse();
    expect(votingOnFor({ ...CONFIG, enabled: false })).toBeFalse();
    expect(votingOnFor({ ...CONFIG, categories: { cat3: CONFIG.categories['cat3']! } })).toBeFalse();
  });

  it('chave geral e ao menos uma categoria ligadas: ligada', () => {
    expect(votingOnFor(CONFIG)).toBeTrue();
  });
});

describe('destaqueRowsOf', () => {
  const announcedAt = Date.UTC(2026, 11, 20, 22, 5);

  it('lista só as categorias com votação, na ordem do torneio', () => {
    expect(destaqueRowsOf(CATS, CONFIG, {}).map((r) => r.name)).toEqual(['Intermediário Feminino', 'Iniciante Masculino']);
  });

  it('anunciada com vencedor: libera o "Mostrar agora" com o nome e a hora', () => {
    const rows = destaqueRowsOf(CATS, CONFIG, {
      cat1: standing('announced', { winners: [leader('Helena Prates')], announcedAtMs: announcedAt }),
    });
    expect(rows[0]).toEqual({
      categoryId: 'cat1',
      name: 'Intermediário Feminino',
      detail: `Helena Prates · anunciado ${spTimeLabel(new Date(announcedAt))}`,
      canShow: true,
      reason: null,
    });
  });

  it('prêmio dividido: os nomes juntos', () => {
    const rows = destaqueRowsOf(CATS, CONFIG, {
      cat1: standing('announced', { winners: [leader('Ana'), leader('Bia')], sharedPrize: true }),
    });
    expect(rows[0]!.detail).toBe('Ana e Bia · anunciado');
    expect(rows[0]!.canShow).toBeTrue();
  });

  it('ainda encerrada (falta anunciar): botão travado até o anúncio', () => {
    const rows = destaqueRowsOf(CATS, CONFIG, { cat1: standing('closed', { winners: [leader('Helena Prates')] }) });
    expect(rows[0]!.canShow).toBeFalse();
    expect(rows[0]!.reason).toBe('Depois do anúncio');
    expect(rows[0]!.detail).toBe('encerrada · falta anunciar');
  });

  it('votação aberta ou sem standings: travado, com a situação', () => {
    const rows = destaqueRowsOf(CATS, CONFIG, { cat2: standing('open', { categoryId: 'cat2' }) });
    expect(rows[0]).toEqual(jasmine.objectContaining({ detail: 'aguardando a chave', canShow: false, reason: 'Depois do anúncio' }));
    expect(rows[1]).toEqual(jasmine.objectContaining({ detail: 'votação aberta', canShow: false, reason: 'Depois do anúncio' }));
  });

  it('anunciada sem votos: travado, "Ninguém votou"', () => {
    const rows = destaqueRowsOf(CATS, CONFIG, { cat1: standing('announced', { winners: [] }) });
    expect(rows[0]).toEqual(jasmine.objectContaining({ detail: 'ninguém votou', canShow: false, reason: 'Ninguém votou' }));
  });

  it('sem config: nenhuma linha', () => {
    expect(destaqueRowsOf(CATS, null, {})).toEqual([]);
  });
});
