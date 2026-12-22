import { baseMatch, kobFinal, kobGame, kobVacancy } from './kob-testing';
import { kobHistoryTextOf, matchRosterTeamIds } from './kob-history';

const NAMES: Record<string, string> = { a1: 'Ana', a2: 'Bia', a3: 'Cida', a4: 'Duda' };
const nameOf = (id: string): string | null => NAMES[id] ?? null;

describe('kobHistoryTextOf', () => {
  const game = kobGame({ id: 'g', matchNumber: 1, round: 1, stage: 2, groupId: '2', sideA: ['a1', 'a4'], sideB: ['a2', 'a3'], score: '21-15' });

  it('diz a fase, com quem e contra quem, dos dois lados da rede', () => {
    expect(kobHistoryTextOf(game, new Set(['a1']), nameOf)).toEqual({ phaseLabel: 'Segunda fase', partnerLabel: 'com Duda', opponentName: 'Bia / Cida' });
    expect(kobHistoryTextOf(game, new Set(['a3']), nameOf)).toEqual({ phaseLabel: 'Segunda fase', partnerLabel: 'com Bia', opponentName: 'Ana / Duda' });
  });

  it('sem o perfil, usa o nome que o servidor gravou no jogo, na ordem do elenco', () => {
    const written = { ...game, teamADescription: 'Ana Lima / Duda Reis', teamBDescription: 'Bia Melo / Cida Sá' };
    expect(kobHistoryTextOf(written, new Set(['a1']), () => null)).toEqual({ phaseLabel: 'Segunda fase', partnerLabel: 'com Duda Reis', opponentName: 'Bia Melo / Cida Sá' });
  });

  it('na final a fase é "Final"', () => {
    const final = kobFinal({ matchNumber: 9, sideA: ['a1', 'a2'], sideB: ['a3', 'a4'], score: '21-10' });
    expect(kobHistoryTextOf(final, new Set(['a2']), nameOf)?.phaseLabel).toBe('Final');
  });

  it('partida comum, vaga e jogo de outros atletas não têm esse texto', () => {
    const vacancy = kobVacancy({ id: 'v', matchNumber: 2, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });
    expect(kobHistoryTextOf(baseMatch({ id: 'm', teamAId: 'a1' }), new Set(['a1']), nameOf)).toBeNull();
    expect(kobHistoryTextOf(vacancy, new Set(['a1']), nameOf)).toBeNull();
    expect(kobHistoryTextOf(game, new Set(['fora']), nameOf)).toBeNull();
  });

  it('para dar nome, pede as inscrições dos atletas e nunca a chave do lado', () => {
    expect(matchRosterTeamIds(game)).toEqual(['a1', 'a4', 'a2', 'a3']);
    expect(matchRosterTeamIds(baseMatch({ id: 'm', teamAId: 'duo', teamBId: '' }))).toEqual(['duo']);
  });
});
