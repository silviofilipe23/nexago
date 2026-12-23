import { buildBracketColumns, isBracketMatch, isKingOfBeachMatch, matchFromDoc } from '../../data/matches-repository';
import { registrationCtaLabelOf, tournamentSummaryFromDoc } from '../../data/tournaments-repository';
import { enrolledLabelOf } from '../category/category-list.component';
import { nextRoundPreviewOf } from '../match/next-round-preview';
import { canPredictMatch, predictableMatches, predictionSaveErrorMessage } from '../predictions/predictions.selectors';
import { bracketFormatLabelOf } from '../tournament-format';
import {
  campaignOf,
  categoryViewsOf,
  defaultCategoryViewOf,
  eliminatedFromKnockout,
  hasPendingKnockout,
  hasPredictableMatchup,
  isKnockoutMatch,
  isMyMatch,
  knockoutLabelOf,
  myDayTimeline,
  nextMatchOf,
  outcomeOf,
  sideOf,
} from '../tournament-live.selectors';
import { baseMatch, kobFinal, kobGame, kobGroupGames, kobVacancy } from './kob-testing';

const GROUP = ['a1', 'a2', 'a3', 'a4'];
/** Rodízio de 4: (a1,a4)×(a2,a3), (a1,a2)×(a3,a4), (a1,a3)×(a2,a4). */
const games = kobGroupGames({ athletes: GROUP, scores: ['21-15'] });
const vacancy = kobVacancy({ id: 'v', matchNumber: 9, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });

describe('Rei/Rainha da Praia — "esta partida é minha"', () => {
  it('o lado do atleta sai do elenco da rodada, não da chave do lado', () => {
    expect(sideOf(games[0]!, new Set(['a4']))).toBe('A');
    expect(sideOf(games[0]!, new Set(['a3']))).toBe('B');
    expect(sideOf(games[1]!, new Set(['a4']))).toBe('B');
    expect(isMyMatch(games[0]!, new Set(['a9']))).toBeFalse();
  });

  it('a chave do lado nunca é a inscrição de ninguém', () => {
    expect(sideOf(games[0]!, new Set([games[0]!.teamAId]))).toBeNull();
  });

  it('vaga não é de ninguém — nem de quem não tem equipe (id vazio)', () => {
    expect(isMyMatch(vacancy, new Set(['a1']))).toBeFalse();
    expect(isMyMatch(vacancy, new Set(['']))).toBeFalse();
  });

  it('o resultado é o do lado em que o atleta jogou a rodada', () => {
    expect(outcomeOf(games[0]!, new Set(['a1']))).toBe('win');
    expect(outcomeOf(games[0]!, new Set(['a2']))).toBe('loss');
    expect(outcomeOf(games[1]!, new Set(['a1']))).toBeNull();
    expect(outcomeOf(games[0]!, new Set(['a9']))).toBeNull();
  });

  it('o atleta vê a próxima partida dele e o dia dele', () => {
    const next = nextMatchOf(games, new Set(['a3']));
    expect(next?.id).toBe(games[1]!.id);
    expect(myDayTimeline(games, new Set(['a3']), new Date(), true).map((m) => m.id)).toEqual([games[1]!.id, games[2]!.id]);
  });

  it('partida comum segue valendo pela equipe do lado', () => {
    const duo = baseMatch({ id: 'm1', teamAId: 'duo-1', teamBId: 'duo-2' });
    expect(sideOf(duo, new Set(['duo-2']))).toBe('B');
    expect(sideOf(baseMatch({ id: 'm2', teamAId: '', teamBId: '' }), new Set(['']))).toBeNull();
  });
});

describe('Rei/Rainha da Praia — não é mata-mata', () => {
  it('fica fora da chave e das colunas de eliminatória', () => {
    expect(isKingOfBeachMatch(games[0]!)).toBeTrue();
    expect(isBracketMatch(games[0]!)).toBeFalse();
    expect(isKnockoutMatch(games[0]!)).toBeFalse();
    expect(buildBracketColumns([...games, vacancy])).toEqual([]);
    expect(isKnockoutMatch(baseMatch({ id: 'm1' }))).toBeTrue();
  });

  it('o Focus não diz "mata-mata sendo definido" nem dá o atleta por eliminado após uma derrota', () => {
    expect(hasPendingKnockout([...games, vacancy], 'c1')).toBeFalse();
    expect(eliminatedFromKnockout(games, 'c1', new Set(['a2']))).toBeFalse();
  });

  it('a fase vem do próprio jogo: nunca "KOB_ROUND", nem "Final" na última rodada do rodízio', () => {
    expect(knockoutLabelOf(games[0]!, [1, 2, 3])).toBe('Classificatória · Grupo A · Rodada 1');
    expect(knockoutLabelOf(games[2]!, [1, 2, 3])).toBe('Classificatória · Grupo A · Rodada 3');
    expect(knockoutLabelOf(vacancy, [])).toBe('Segunda fase · Rodada 1');
    expect(knockoutLabelOf(kobFinal({ matchNumber: 10, sideA: ['a1', 'a2'], sideB: ['a3', 'a4'] }), [])).toBe('Final');
    // Sem o estado lido (tipo mais magro do mesmo documento), ainda assim não vaza o código.
    expect(knockoutLabelOf({ matchType: 'kob_round', round: 2, kob: null }, [])).toBe('Rodada 2');
  });

  it('não tem "campanha da dupla" nem prévia da próxima fase', () => {
    expect(campaignOf(games, games[0]!.teamAId, () => 'x', [])).toEqual([]);
    expect(nextRoundPreviewOf(games, games[0]!, (_id, fallback) => fallback ?? '')).toBeNull();
  });
});

describe('Rei/Rainha da Praia — vistas da categoria', () => {
  it('troca "Chave" (e "Grupos") por "Tabela" e "Fases"', () => {
    expect(categoryViewsOf({ hasMatches: true, hasGroups: false, isKingOfBeach: true })).toEqual(['tabela', 'partidas', 'fases']);
    expect(categoryViewsOf({ hasMatches: false, hasGroups: false, isKingOfBeach: true })).toEqual(['fases']);
    expect(defaultCategoryViewOf(categoryViewsOf({ hasMatches: false, hasGroups: false, isKingOfBeach: true }))).toBe('fases');
  });

  it('abre na tabela enquanto ela muda, e em "Fases" quando a final já tem elenco', () => {
    const views = categoryViewsOf({ hasMatches: true, hasGroups: false, isKingOfBeach: true });
    expect(defaultCategoryViewOf(views)).toBe('tabela');
    expect(defaultCategoryViewOf(views, true)).toBe('fases');
    expect(defaultCategoryViewOf(['partidas', 'chave'], true)).toBe('partidas');
  });

  it('as outras categorias seguem com Partidas, Grupos e Chave', () => {
    expect(categoryViewsOf({ hasMatches: true, hasGroups: true })).toEqual(['partidas', 'grupos', 'chave']);
    expect(categoryViewsOf({ hasMatches: false, hasGroups: false })).toEqual(['chave']);
  });
});

describe('Rei/Rainha da Praia — palpites', () => {
  const duo = baseMatch({ id: 'm1', teamAId: 'duo-1', teamBId: 'duo-2' });

  it('partida do formato não é palpitável', () => {
    expect(canPredictMatch(games[1]!)).toBeFalse();
    expect(canPredictMatch(duo)).toBeTrue();
    expect(predictableMatches([...games, duo]).map((m) => m.id)).toEqual(['m1']);
  });

  it('torneio só de Rei/Rainha não mostra a aba de palpites', () => {
    expect(hasPredictableMatchup(games)).toBeFalse();
    expect(hasPredictableMatchup([...games, duo])).toBeTrue();
  });

  it('a recusa do servidor tem mensagem própria, antes da mensagem genérica do código', () => {
    const refusal = { code: 'functions/failed-precondition', details: { reason: 'kob_no_predictions' } };
    expect(predictionSaveErrorMessage(refusal)).toBe('Esta modalidade não tem palpites: as duplas mudam a cada rodada.');
    expect(predictionSaveErrorMessage({ code: 'functions/failed-precondition' })).toBe('Essa partida já começou — o palpite dela fechou.');
    expect(predictionSaveErrorMessage(null)).toBe('Tente de novo em instantes.');
  });
});

describe('Rei/Rainha da Praia — rótulos do formato e unidade', () => {
  it('o formato leva o gênero da categoria', () => {
    expect(bracketFormatLabelOf('king_of_beach', 'F')).toBe('Rainha da Praia');
    expect(bracketFormatLabelOf('king_of_beach', 'M')).toBe('Rei da Praia');
    expect(bracketFormatLabelOf('king_of_beach')).toBe('Rei/Rainha da Praia');
  });

  it('o gênero não muda o rótulo dos outros formatos', () => {
    expect(bracketFormatLabelOf('single_elimination', 'F')).toBe(bracketFormatLabelOf('single_elimination'));
  });

  it('categoria individual conta atletas, não duplas', () => {
    expect(enrolledLabelOf({ teamSize: 1 }, 8)).toBe('8 atletas inscritos');
    expect(enrolledLabelOf({ teamSize: 1 }, 1)).toBe('1 atleta inscrito');
    expect(enrolledLabelOf({ teamSize: null }, 8)).toBe('8 duplas inscritas');
    expect(enrolledLabelOf({ teamSize: null }, 1)).toBe('1 dupla inscrita');
    expect(enrolledLabelOf({ teamSize: 4 }, 3)).toBe('3 equipes inscritas');
  });

  it('o botão de inscrição só fala em dupla quando toda categoria aberta é de dupla', () => {
    expect(registrationCtaLabelOf([{ teamSize: null }, { teamSize: null }])).toBe('Inscrever minha dupla');
    expect(registrationCtaLabelOf([{ teamSize: 1 }])).toBe('Fazer minha inscrição');
    expect(registrationCtaLabelOf([{ teamSize: null }, { teamSize: 1 }])).toBe('Fazer minha inscrição');
    expect(registrationCtaLabelOf([{ teamSize: 4 }])).toBe('Inscrever minha equipe');
    expect(registrationCtaLabelOf([])).toBe('Fazer minha inscrição');
  });
});

describe('Rei/Rainha da Praia — leitura dos documentos', () => {
  it('a partida traz o estado do formato; as demais ficam com null', () => {
    const doc = {
      tournamentId: 't1',
      categoryId: 'c1',
      matchType: 'kob_round',
      round: 2,
      matchNumber: 5,
      status: 'Scheduled',
      teamAId: 'kobside_a1_a2',
      teamBId: 'kobside_a3_a4',
      teamADescription: 'Ana / Bia',
      teamBDescription: 'Cida / Duda',
      poolId: '',
      isGroupMatch: false,
      kobStage: 1,
      kobGroupId: 'A',
      kobSideA: ['a1', 'a2'],
      kobSideB: ['a3', 'a4'],
      kobSitsOut: ['a5'],
      kobTeamIds: ['a1', 'a2', 'a3', 'a4'],
    };
    const m = matchFromDoc('m5', doc);
    expect(m.kob?.sideA).toEqual(['a1', 'a2']);
    expect(m.kob?.sitsOut).toEqual(['a5']);
    expect(m.kob?.isPlaceholder).toBeFalse();
    expect(sideOf(m, new Set(['a3']))).toBe('B');
    expect(matchFromDoc('m6', { ...doc, matchType: 'semifinal' }).kob).toBeNull();
  });

  it('a categoria traz o plano do formato com o que já foi gerado em categoryOps', () => {
    const summary = tournamentSummaryFromDoc('t1', {
      name: 'Rainha da Praia',
      categories: [
        { id: 'c1', categoryName: 'Feminino', bracketFormat: 'king_of_beach', teamSize: 1, genderType: 'F', kobConfig: { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 } },
        { id: 'c2', categoryName: 'Duplas', bracketFormat: 'single_elimination' },
      ],
      categoryOps: {
        c1: {
          bracketConfig: { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 },
          groupsPreview: [{ id: 'A', teamIds: ['a1', 'a2', 'a3', 'a4'] }],
          kobStage2: { qualified: ['a1', 'a2'] },
        },
      },
    });
    const [kob, duo] = summary.categories;
    // A config efetiva da geração vence o plano do cadastro.
    expect(kob?.kob?.config.qualifiers).toBe(4);
    expect(kob?.kob?.groups).toEqual([{ id: 'A', teamIds: ['a1', 'a2', 'a3', 'a4'] }]);
    expect(kob?.kob?.builtStages).toEqual([{ stage: 2, qualified: ['a1', 'a2'], groups: [{ id: '2', teamIds: ['a1', 'a2'] }] }]);
    expect(kob?.kob?.final).toBeNull();
    expect(duo?.kob).toBeNull();
  });

  it('antes da geração vale o plano do cadastro, com grupos vazios', () => {
    const summary = tournamentSummaryFromDoc('t1', {
      categories: [{ id: 'c1', categoryName: 'Masculino', bracketFormat: 'king_of_beach', kobConfig: { groupCount: 1, groupSize: 5, qualifiers: 0, pointsPerWin: 2 } }],
    });
    expect(summary.categories[0]?.kob).toEqual({ config: { groupCount: 1, groupSize: 5, qualifiers: 0, pointsPerWin: 2 }, groups: [], builtStages: [], final: null });
  });
});

describe('fixture de partida do formato', () => {
  it('grava as chaves de lado como o servidor: ids que não são de equipe nenhuma', () => {
    const game = kobGame({ id: 'g', matchNumber: 1, round: 1, sideA: ['a1', 'a2'], sideB: ['a3', 'a4'] });
    expect(game.teamAId.startsWith('kobside_')).toBeTrue();
    expect(game.poolId).toBe('');
    expect(game.isGroupMatch).toBeFalse();
  });
});
