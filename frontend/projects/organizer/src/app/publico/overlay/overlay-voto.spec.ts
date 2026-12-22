import type { VotingConfig, VotingLeader, VotingPhase, VotingStandings } from '../../painel/data/tournament-voting';
import { VOTO_CYCLE, overlayDestaqueView, overlayVotoView, voteCornerShow, type OverlayVotoInput } from './overlay-voto';

const CONFIG: VotingConfig = {
  enabled: true,
  awardName: 'Melhor jogador da competição',
  categories: {
    cat1: { enabled: true, prizeText: 'R$ 200,00 + Medalha', customAwardName: null },
    cat2: { enabled: false, prizeText: '', customAwardName: null },
  },
};

function leader(uid: string, name: string, pct: number, teamLabel = ''): VotingLeader {
  return { uid, name, photoUrl: null, teamLabel, pct };
}

function standings(phase: VotingPhase, over: Partial<VotingStandings> = {}): VotingStandings {
  return {
    tournamentId: 't1',
    categoryId: 'cat1',
    phase,
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidateCount: 8,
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

const LEADERS = [
  leader('u1', 'Rafael Moura', 34.4),
  leader('u2', 'Caio Brandão', 22),
  leader('u3', 'Diego Furtado', 13.6),
  leader('u4', 'Tiago Sena', 9),
];

function input(over: Partial<OverlayVotoInput> = {}): OverlayVotoInput {
  return {
    config: CONFIG,
    standings: standings('open', { leaders: LEADERS }),
    categoryId: 'cat1',
    categoryName: 'Iniciante Masculino',
    tournamentId: 't1',
    athleteBaseUrl: 'https://atleta.nexago.com.br/',
    ...over,
  };
}

describe('overlayVotoView', () => {
  it('sem doc de config (votação nunca criada no torneio): off', () => {
    expect(overlayVotoView(input({ config: null })).mode).toBe('off');
  });

  it('config com a chave geral desligada: off', () => {
    expect(overlayVotoView(input({ config: { ...CONFIG, enabled: false } })).mode).toBe('off');
  });

  it('partida no ar de categoria sem votação: off', () => {
    expect(overlayVotoView(input({ categoryId: 'cat2', standings: standings('open', { categoryId: 'cat2', leaders: LEADERS }) })).mode).toBe('off');
    expect(overlayVotoView(input({ categoryId: 'cat9' })).mode).toBe('off');
  });

  it('sem partida no ar (sem categoria) ou sem standings: off', () => {
    expect(overlayVotoView(input({ categoryId: null })).mode).toBe('off');
    expect(overlayVotoView(input({ standings: null })).mode).toBe('off');
  });

  it('standings de outra categoria (troca de partida em curso): off', () => {
    expect(overlayVotoView(input({ standings: standings('open', { categoryId: 'cat2', leaders: LEADERS }) })).mode).toBe('off');
  });

  for (const phase of ['waiting', 'closed', 'announced', 'cancelled'] as const) {
    it(`fase ${phase}: a chamada não entra`, () => {
      expect(overlayVotoView(input({ standings: standings(phase, { leaders: LEADERS }) })).mode).toBe('off');
    });
  }

  it('aberta: 3 líderes com % arredondado, prêmio, categoria e link da votação', () => {
    expect(overlayVotoView(input())).toEqual({
      mode: 'open',
      categoryName: 'Iniciante Masculino',
      awardLabel: 'Melhor jogador da competição',
      prizeText: 'R$ 200,00 + Medalha',
      link: 'https://atleta.nexago.com.br/votacao/t1/cat1',
      leaders: [
        { name: 'Rafael Moura', pct: 34 },
        { name: 'Caio Brandão', pct: 22 },
        { name: 'Diego Furtado', pct: 14 },
      ],
    });
  });

  it('reta final: a chamada continua, mas sem nenhum número', () => {
    const v = overlayVotoView(input({ standings: standings('final_stretch', { leaders: LEADERS }) }));
    expect(v.mode).toBe('final_stretch');
    expect(v.leaders).toEqual([]);
    expect(v.link).toBe('https://atleta.nexago.com.br/votacao/t1/cat1');
  });

  it('prêmio e nome do prêmio caem na config quando o standings não traz', () => {
    const v = overlayVotoView(input({ standings: standings('open', { awardLabel: '', prizeText: '' }) }));
    expect(v.prizeText).toBe('R$ 200,00 + Medalha');
    expect(v.awardLabel).toBe('Melhor jogador da competição');
  });
});

describe('overlayDestaqueView', () => {
  const winner = leader('u1', 'Rafael Moura', 36.4, 'dupla com Tiago Sena');

  it('sem standings: null', () => {
    expect(overlayDestaqueView(null, 'Iniciante Masculino')).toBeNull();
  });

  for (const phase of ['waiting', 'open', 'final_stretch', 'closed', 'cancelled'] as const) {
    it(`antes do anúncio (${phase}) nunca mostra o nome`, () => {
      expect(overlayDestaqueView(standings(phase, { winners: [winner] }), 'Iniciante Masculino')).toBeNull();
    });
  }

  it('anunciada sem votos (winners vazio): nada no ar', () => {
    expect(overlayDestaqueView(standings('announced', { winners: [] }), 'Iniciante Masculino')).toBeNull();
  });

  it('vencedor único: nome, dupla, prêmio e % dos pontos do vencedor', () => {
    expect(overlayDestaqueView(standings('announced', { winners: [winner] }), 'Iniciante Masculino')).toEqual({
      names: ['Rafael Moura'],
      awardLabel: 'Melhor jogador da competição',
      categoryName: 'Iniciante Masculino',
      teamLabel: 'dupla com Tiago Sena',
      prizeText: 'R$ 200,00 + Medalha',
      sharedPrize: false,
      pct: 36,
    });
  });

  it('prêmio dividido: nomes empilhados, selo e sem %', () => {
    const v = overlayDestaqueView(
      standings('announced', { winners: [winner, leader('u2', 'Caio Brandão', 36.4, 'dupla com Leo Prado')], sharedPrize: true }),
      'Iniciante Masculino',
    );
    expect(v?.names).toEqual(['Rafael Moura', 'Caio Brandão']);
    expect(v?.sharedPrize).toBeTrue();
    expect(v?.pct).toBeNull();
    expect(v?.teamLabel).toBe('');
  });
});

describe('voteCornerShow', () => {
  it('cede o canto para a doação: nunca as duas juntas', () => {
    expect(voteCornerShow(true, true)).toBeFalse();
    expect(voteCornerShow(true, false)).toBeTrue();
    expect(voteCornerShow(false, false)).toBeFalse();
    expect(voteCornerShow(false, true)).toBeFalse();
  });
});

describe('VOTO_CYCLE', () => {
  it('atraso 150 s, 20 s no ar, intervalo 300 s', () => {
    expect(VOTO_CYCLE).toEqual({ atrasoSeg: 150, visivelSeg: 20, intervaloSeg: 300 });
  });
});
