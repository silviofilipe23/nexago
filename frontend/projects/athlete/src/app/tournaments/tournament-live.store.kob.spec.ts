import { provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { AuthService } from '../auth/auth.service';
import { TournamentLiveStreamSource } from '../data/tournament-live-stream.source';
import type { TournamentSummary } from '../data/tournaments-repository';
import { baseMatch, kobGroupGames, kobVacancy } from './kob/kob-testing';
import { TournamentLiveStore } from './tournament-live.store';

/** Sem Firestore: a live do YouTube nunca chega. */
const NO_LIVE_STREAM = { provide: TournamentLiveStreamSource, useValue: { watch: () => () => undefined } };

const KOB_PLAN = { config: { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 }, groups: [], stage2Qualified: null, final: null };

describe('TournamentLiveStore — Rei/Rainha da Praia', () => {
  const games = kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'], categoryId: 'cat-kob' });
  const vacancy = {
    ...kobVacancy({ id: 'v', matchNumber: 9, round: 1, stage: null, descriptionA: '1º classificado / parceiro', descriptionB: '2º classificado / parceiro' }),
    categoryId: 'cat-kob',
  };
  const duo = baseMatch({ id: 'm1', categoryId: 'cat-duo', teamAId: 'duo-1', teamBId: '', teamBDescription: 'Vencedor do jogo 3' });

  function setup(): TournamentLiveStore {
    TestBed.configureTestingModule({
      providers: [provideZonelessChangeDetection(), TournamentLiveStore, { provide: AuthService, useValue: { user: signal(null) } }, NO_LIVE_STREAM],
    });
    const store = TestBed.inject(TournamentLiveStore);
    store.tournament.set({
      id: 't1',
      categories: [
        { id: 'cat-kob', categoryName: 'Feminino', bracketFormat: 'king_of_beach', genderType: 'F', teamSize: 1, kob: KOB_PLAN },
        { id: 'cat-duo', categoryName: 'Duplas', bracketFormat: 'single_elimination', genderType: 'M', teamSize: null, kob: null },
      ],
    } as unknown as TournamentSummary);
    store.matches.set([...games, vacancy, duo]);
    // No formato, a inscrição do atleta é uma equipe solo: o id dela é o id dele nas rodadas.
    store.myRegistrations.set([{ id: 'r1', tournamentId: 't1', categoryId: 'cat-kob', teamId: 'a4' }] as never);
    return store;
  }

  afterEach(() => TestBed.resetTestingModule());

  it('reconhece a categoria do formato', () => {
    const store = setup();
    expect(store.isKingOfBeachCategory('cat-kob')).toBeTrue();
    expect(store.isKingOfBeachCategory('cat-duo')).toBeFalse();
    expect(store.isKingOfBeachCategory(null)).toBeFalse();
  });

  it('acha a próxima partida do atleta pelo elenco e o "meu time" é a inscrição solo', () => {
    const store = setup();
    expect(store.nextMatch()?.id).toBe(games[0]!.id);
    expect(store.mySideOf(games[0]!)).toBe('A');
    expect(store.mySideOf(games[1]!)).toBe('B');
    expect(store.myTeamIdInFocus()).toBe('a4');
    // Sem `poolId` não existe "grupo de duplas" em foco: a tabela mora na visão Fases.
    expect(store.focusPoolId()).toBeNull();
  });

  it('enquanto equipes e perfis não chegam, o lado mostra o que o servidor gravou — nunca vazio', () => {
    const store = setup();
    const side = store.matchSideOf(games[0]!, 'A');
    expect(side.name).toBe('a1 / a4');
    expect(side.mine).toBeTrue();
    expect(side.tbd).toBeFalse();
    expect(store.matchSideOf(games[0]!, 'B').mine).toBeFalse();
    expect(store.athleteNameOf('a1')).toBe('Atleta');
  });

  it('vaga mostra o rótulo no gênero da categoria e não é de ninguém', () => {
    const store = setup();
    const side = store.matchSideOf(vacancy, 'A');
    expect(side.name).toBe('1ª classificada e parceira');
    expect(side.tbd).toBeTrue();
    expect(side.mine).toBeFalse();
  });

  it('partida comum segue pela dupla do lado, com o rótulo do slot vazio', () => {
    const store = setup();
    expect(store.matchSideOf(duo, 'B')).toEqual(jasmine.objectContaining({ name: 'Vencedor do jogo 3', tbd: true, mine: false }));
    expect(store.matchSideOf(duo, 'A').tbd).toBeFalse();
  });

  it('torneio com partida de dupla definida mostra palpites; só de Rei/Rainha, não', () => {
    const store = setup();
    store.matches.set([...games, vacancy]);
    expect(store.hasDefinedMatchups()).toBeFalse();
    store.matches.set([...games, baseMatch({ id: 'm2', categoryId: 'cat-duo', teamAId: 'duo-1', teamBId: 'duo-2' })]);
    expect(store.hasDefinedMatchups()).toBeTrue();
  });
});
