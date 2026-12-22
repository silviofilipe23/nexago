import type { GroupStanding } from '../../data/matches-repository';
import { focusSectionsOf } from '../focus/focus-shell.component';
import { knockoutRounds, tournamentNumbersOf, winsToTitleOf } from '../focus/focus-journey';
import { matchSideIdentityOf, nextMatchViewOf, timelineOf, liveRowsOf, type FocusViewContext } from '../focus/focus-views';
import { crossingRowsOf } from '../focus/group/focus-group.component';
import { bracketWorstPlaceOf, journeyPathOf, journeyStepsOf, possibleOpponentsOf } from '../focus/journey/focus-journey.component';
import { nowStateOf } from '../focus/now/focus-now.component';
import { baseMatch, kobGroupGames, kobVacancy } from './kob-testing';

const NAMES: Record<string, string> = { a1: 'Ana', a2: 'Bia', a3: 'Cida', a4: 'Duda' };
const ME = new Set(['a1']);
/** Rodízio de 4: (a1,a4)×(a2,a3), (a1,a2)×(a3,a4), (a1,a3)×(a2,a4). */
const games = kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], scores: ['21-15'] });
const vacancy = kobVacancy({ id: 'v', matchNumber: 9, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });

function ctxOf(partial: Partial<FocusViewContext> = {}): FocusViewContext {
  return {
    matches: games,
    myTeamIds: ME,
    duoNameOf: (teamId, fallback) => fallback ?? `Dupla ${teamId}`,
    duoPlayersOf: () => [
      { initial: '—', photo: null },
      { initial: '—', photo: null },
    ],
    isMyTeam: () => false,
    standingsOf: (): GroupStanding[] => [],
    nextMatch: null,
    matchSideOf: (m, side) => {
      const ids = (side === 'A' ? m.kob?.sideA : m.kob?.sideB) ?? [];
      return {
        name: ids.map((id) => NAMES[id]).join(' / '),
        players: [
          { initial: 'X', photo: null },
          { initial: 'Y', photo: null },
        ],
        mine: ids.includes('a1'),
        tbd: ids.length === 0,
      };
    },
    athleteNameOf: (id) => NAMES[id] ?? id,
    ...partial,
  };
}

describe('Focus com categoria de Rei/Rainha da Praia — navegação', () => {
  it('troca "Chave" por "Fases" na mesma rota e tira "Grupo"', () => {
    expect(focusSectionsOf(true)).toEqual([
      { id: 'agora', label: 'Agora' },
      { id: 'trajetoria', label: 'Trajetória' },
      { id: 'chave', label: 'Fases' },
    ]);
  });

  it('as outras categorias seguem com as quatro seções', () => {
    expect(focusSectionsOf(false).map((section) => section.label)).toEqual(['Agora', 'Trajetória', 'Grupo', 'Chave']);
  });
});

describe('Focus com categoria de Rei/Rainha da Praia — Agora', () => {
  it('a próxima partida mostra os dois atletas de cada lado e marca o lado do atleta', () => {
    const view = nextMatchViewOf(ctxOf({ nextMatch: games[1]! }), new Date())!;
    expect([view.sideA.name, view.sideB.name]).toEqual(['Ana / Bia', 'Cida / Duda']);
    expect([view.sideA.isMe, view.sideB.isMe]).toEqual([true, false]);
    expect(view.kicker).toBe('Sua próxima partida · Classificatória · Grupo A · Rodada 2');
  });

  it('a ordem do dia diz com quem e contra quem, e o resultado sob a ótica do atleta', () => {
    const [done, next] = timelineOf(ctxOf({ nextMatch: games[1]! }), games);
    expect(done?.title).toBe('#1 · Classificatória · Grupo A · Rodada 1 · com Duda · vs Bia / Cida');
    expect(done?.outcome).toBe('win');
    expect(done?.clickable).toBeTrue();
    expect(next?.title).toBe('#2 · Classificatória · Grupo A · Rodada 2 · com Bia · vs Cida / Duda');
    expect(next?.state).toBe('next');
  });

  it('o "em quadra agora" usa os nomes dos atletas', () => {
    const live = { ...games[1]!, status: 'In Progress' };
    const rows = liveRowsOf(ctxOf({ matches: [live] }), 'c1');
    expect([rows[0]?.nameA, rows[0]?.nameB]).toEqual(['Ana / Bia', 'Cida / Duda']);
    expect(rows[0]?.context).toBe('Classificatória · Grupo A · Rodada 2');
  });

  it('sem próxima partida e sem mata-mata, o estado é "idle" — nunca "mata-mata sendo definido"', () => {
    expect(nowStateOf(null, null, false)).toBe('idle');
  });

  it('sem `matchSideOf` (literais de teste antigos) vale a dupla do lado', () => {
    const duo = baseMatch({ id: 'm1', teamAId: 'duo-1', teamBId: '' , teamBDescription: 'Vencedor do jogo 3' });
    const ctx = ctxOf({ matchSideOf: undefined, isMyTeam: (teamId) => teamId === 'duo-1' });
    expect(matchSideIdentityOf(ctx, duo, 'A')).toEqual(jasmine.objectContaining({ name: 'Dupla duo-1', mine: true, tbd: false }));
    expect(matchSideIdentityOf(ctx, duo, 'B')).toEqual(jasmine.objectContaining({ name: 'Vencedor do jogo 3', mine: false, tbd: true }));
  });
});

describe('Focus com categoria de Rei/Rainha da Praia — Trajetória e Grupo', () => {
  const all = [...games, vacancy];

  it('não há rodadas de mata-mata, contagem até o título, colocação garantida nem cruzamento', () => {
    expect(knockoutRounds(all, 'c1')).toEqual([]);
    expect(winsToTitleOf(all, 'c1', ME)).toBeNull();
    expect(bracketWorstPlaceOf(all, 'c1', ME)).toBeNull();
    expect(possibleOpponentsOf(all, 'c1', ME, () => '', () => [{ initial: '', photo: null }, { initial: '', photo: null }])).toEqual([]);
    expect(crossingRowsOf(all, 'c1')).toEqual([]);
  });

  it('o caminho lista as partidas do atleta com a fase certa, o parceiro e os adversários', () => {
    const path = journeyPathOf(all, 'c1', ME);
    expect(path.mine.length).toBe(3);
    expect(path.future).toEqual([]);
    const steps = journeyStepsOf(ctxOf({ matches: all }), path, [], games[1]!.id, null);
    expect(steps.map((step) => [step.phaseLabel, step.opponentName, step.status])).toEqual([
      ['Classificatória · Grupo A · Rodada 1', 'Você e Duda × Bia / Cida', 'win'],
      ['Classificatória · Grupo A · Rodada 2', 'Você e Bia × Cida / Duda', 'next'],
      ['Classificatória · Grupo A · Rodada 3', 'Você e Cida × Bia / Duda', 'upcoming'],
    ]);
    expect(steps[0]?.scoreLabel).toBe('1 – 0');
    expect(steps[0]?.detailLabel).toBe('21-15');
    expect(steps.every((step) => step.matchId != null)).toBeTrue();
  });

  it('os números do torneio contam os pontos do lado em que o atleta jogou', () => {
    const numbers = tournamentNumbersOf(games, new Set(['a2']));
    expect([numbers.matches, numbers.setsWon, numbers.setsLost, numbers.points, numbers.pointsAgainst]).toEqual([1, 0, 1, 15, 21]);
  });
});
