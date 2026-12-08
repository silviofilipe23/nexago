import { BRACKET_ROUNDS, BRACKET_TEAMS, FINAL_X, matchOf, matchY, slotY, teamPath } from './open-bracket-paths';

describe('open-bracket-paths', () => {
  it('junta duplas vizinhas no mesmo jogo da primeira rodada', () => {
    expect(matchOf(0, 0)).toBe(0);
    expect(matchOf(1, 0)).toBe(0);
    expect(matchOf(2, 0)).toBe(1);
    expect(matchOf(15, 0)).toBe(7);
  });

  it('leva todas as duplas ao mesmo jogo na final', () => {
    for (let team = 0; team < BRACKET_TEAMS; team++) expect(matchOf(team, BRACKET_ROUNDS - 1)).toBe(0);
  });

  it('põe cada jogo no meio das duplas que chegam nele', () => {
    expect(matchY(0, 0)).toBe((slotY(0) + slotY(1)) / 2);
    expect(matchY(1, 1)).toBe((slotY(4) + slotY(7)) / 2);
    expect(matchY(3, 0)).toBe((slotY(0) + slotY(15)) / 2);
  });

  it('desenha o caminho da vaga até a ponta da final', () => {
    const path = teamPath(5);
    expect(path.startsWith(`M150 ${slotY(5)}`)).toBeTrue();
    expect(path.endsWith(`V${matchY(3, 0)} H${FINAL_X}`)).toBeTrue();
    expect(path.match(/V/g)?.length).toBe(BRACKET_ROUNDS);
  });
});
