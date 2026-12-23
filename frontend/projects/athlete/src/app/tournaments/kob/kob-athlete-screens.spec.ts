import { NO_ERRORS_SCHEMA, provideZonelessChangeDetection, signal, type Type } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, Router, RouterLink, convertToParamMap, provideRouter, type Routes } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { of } from 'rxjs';
import { AuthService } from '../../auth/auth.service';
import { TournamentLiveStreamSource } from '../../data/tournament-live-stream.source';
import type { TournamentMatch } from '../../data/matches-repository';
import type { TournamentSummary } from '../../data/tournaments-repository';
import { CategoryPhasesComponent } from '../category/category-phases.component';
import { CategoryShellComponent } from '../category/category-shell.component';
import { CategoryStandingsComponent } from '../category/category-standings.component';
import { FocusJourneyComponent } from '../focus/journey/focus-journey.component';
import { FocusNowComponent } from '../focus/now/focus-now.component';
import { MatchDetailComponent } from '../match/match-detail.component';
import { MatchPointEventsGateway } from '../match/match-point-events.gateway';
import type { ShareCardData } from '../match/match-share-card';
import { MatchShareDialogComponent } from '../match/match-share-dialog.component';
import { TournamentLiveStore } from '../tournament-live.store';
import { KobJourneyCardComponent } from './kob-journey-card.component';
import { baseMatch, kobFinal, kobGroupGames } from './kob-testing';

/**
 * As telas do atleta ligadas ao store de verdade: o que as funções puras não pegam é a fiação
 * (quem é "eu", de qual categoria, em qual tela o cartão entra).
 */

const NAMES: Record<string, string> = { a1: 'Ana', a2: 'Bia', a3: 'Cida', a4: 'Duda' };
const GROUP = Object.keys(NAMES);
const groupGames = kobGroupGames({ athletes: GROUP, scores: ['21-10'] });
const finishedGroup = kobGroupGames({ athletes: GROUP, scores: ['21-10', '21-12', '21-19'] });
const final = kobFinal({ matchNumber: 4, sideA: ['a1', 'a3'], sideB: ['a2', 'a4'] });
const finishedFinal = kobFinal({ matchNumber: 4, sideA: ['a1', 'a3'], sideB: ['a2', 'a4'], score: '21-12' });

const CATEGORIES = [
  { id: 'c1', categoryName: 'Feminino', bracketFormat: 'king_of_beach', genderType: 'F', teamSize: 1, kob: { config: { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 }, groups: [], builtStages: [], final: null } },
  { id: 'c2', categoryName: 'Duplas', bracketFormat: 'single_elimination', genderType: 'F', teamSize: null, kob: null },
];

interface StoreInternals {
  teams: { set(value: ReadonlyMap<string, unknown>): void };
  profiles: { set(value: ReadonlyMap<string, unknown>): void };
}

function setup(me: string, matches: readonly TournamentMatch[], matchId = '', routes: Routes | null = null): TournamentLiveStore {
  const params = convertToParamMap({ id: 't1', matchId, categoriaId: 'c1' });
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      provideRouter(routes ?? []),
      TournamentLiveStore,
      { provide: AuthService, useValue: { user: signal(null), devEmail: signal(null) } },
      { provide: TournamentLiveStreamSource, useValue: { watch: () => () => undefined } },
      { provide: MatchPointEventsGateway, useValue: { watch: () => () => undefined } },
      // Com rotas de verdade é o roteador quem entrega os parâmetros.
      ...(routes ? [] : [{ provide: ActivatedRoute, useValue: { paramMap: of(params), snapshot: { paramMap: params } } }]),
    ],
  });
  for (const screen of [MatchDetailComponent, FocusNowComponent, FocusJourneyComponent] as Type<unknown>[]) {
    TestBed.overrideComponent(screen, { set: { imports: [RouterLink, KobJourneyCardComponent], schemas: [NO_ERRORS_SCHEMA] } });
  }
  const store = TestBed.inject(TournamentLiveStore);
  spyOn(store, 'load').and.resolveTo();
  spyOn(store, 'acquireLive').and.returnValue(() => undefined);
  store.loading.set(false);
  store.tournament.set({ id: 't1', name: 'Open', categories: CATEGORIES, tournamentPrizes: [{ position: 1, value: 500, label: null }, { position: 2, value: 200, label: null }] } as unknown as TournamentSummary);
  store.matches.set([...matches]);
  // Sem login o store zera as inscrições no primeiro ciclo dos effects: as do teste entram depois.
  TestBed.tick();
  store.myRegistrations.set([{ id: 'r1', tournamentId: 't1', categoryId: me === 'duo-1' ? 'c2' : 'c1', teamId: me }] as never);
  const internals = store as unknown as StoreInternals;
  internals.teams.set(new Map(GROUP.map((id) => [id, { id, player1Id: `u-${id}`, player2Id: '', teamSize: 1, memberUids: [`u-${id}`], teamName: null }])));
  internals.profiles.set(new Map(GROUP.map((id) => [`u-${id}`, { userId: `u-${id}`, displayName: NAMES[id], avatarUrl: `https://fotos.test/${id}.jpg`, photoURL: null }])));
  return store;
}

async function htmlOf(screen: Type<unknown>): Promise<HTMLElement> {
  const fixture = TestBed.createComponent(screen);
  await fixture.whenStable();
  return fixture.nativeElement as HTMLElement;
}

function textOf(element: Element | null): string {
  return (element?.textContent ?? '').replace(/\s+/g, ' ').trim();
}

afterEach(() => TestBed.resetTestingModule());

describe('partida aberta no Rei/Rainha da Praia', () => {
  it('quem joga no lado B vê o próprio lado, com quem joga e a própria campanha', async () => {
    setup('a3', groupGames, groupGames[0]!.id);
    const html = await htmlOf(MatchDetailComponent);
    const [left, right] = Array.from(html.querySelectorAll('.md-team'));
    expect(textOf(left!)).not.toContain('você');
    expect(textOf(right!)).toContain('com Bia · você');
    expect(textOf(html.querySelector('.kj'))).toContain('Rodada 2: você joga com Duda contra Ana / Bia.');
    expect(Array.from(html.querySelectorAll('.md-set-label')).map(textOf)).toEqual(['Adversário venceu']);
  });

  it('mostra a campanha individual dos quatro, sem duplas nem chave de lado na tela', async () => {
    setup('a1', groupGames, groupGames[0]!.id);
    const html = await htmlOf(MatchDetailComponent);
    expect(Array.from(html.querySelectorAll('.md-campaign-name')).map(textOf)).toEqual(['Ana · você', 'Duda', 'Bia', 'Cida']);
    expect(html.innerHTML).not.toContain('kobside_');
    expect(textOf(html)).not.toContain('Como cada dupla chegou');
    expect(textOf(html)).not.toContain('Quem vencer pega');
  });

  it('quem está de fora continua como espectador', async () => {
    setup('fora', groupGames, groupGames[0]!.id);
    const html = await htmlOf(MatchDetailComponent);
    expect(html.querySelector('.kj')).toBeNull();
    expect(html.querySelector('.md-team .md-you')).toBeNull();
    expect(html.querySelectorAll('.md-campaign').length).toBe(4);
  });

  it('partida de dupla fixa não ganha nada do formato', async () => {
    const duo = baseMatch({ id: 'd1', categoryId: 'c2', matchType: 'knockout', teamAId: 'duo-1', teamBId: 'duo-2' });
    setup('duo-1', [duo], 'd1');
    const html = await htmlOf(MatchDetailComponent);
    expect(html.querySelector('.kj')).toBeNull();
    expect(textOf(html)).toContain('Como cada dupla chegou até aqui');
  });
});

describe('pôster da partida no Rei/Rainha da Praia', () => {
  function cardOf(match: TournamentMatch): ShareCardData {
    const fixture = TestBed.createComponent(MatchShareDialogComponent);
    fixture.componentRef.setInput('match', match);
    return (fixture.componentInstance as unknown as { cardData(): ShareCardData }).cardData();
  }

  it('leva nome e foto dos dois atletas de cada lado', () => {
    setup('a1', groupGames);
    const data = cardOf(groupGames[0]!);
    expect([data.teamA.name, data.teamB.name]).toEqual(['Ana / Duda', 'Bia / Cida']);
    expect([...data.teamA.players, ...data.teamB.players].map((p) => p.photo)).toEqual(['a1', 'a4', 'a2', 'a3'].map((id) => `https://fotos.test/${id}.jpg`));
    expect(data.winner).toBe('A');
    expect(data.phaseLabel).toBe('Classificatória · Rodada 1');
  });

  it('a final fica na arte comum: o título não é da dupla', () => {
    setup('a1', [...finishedGroup, finishedFinal]);
    const data = cardOf(finishedFinal);
    expect([data.stage, data.phaseLabel, data.winner]).toEqual(['game', 'Final', 'A']);
  });
});

describe('Modo Focus no Rei/Rainha da Praia', () => {
  it('Agora: posição individual e a regra de quem passa, sem repetir o próximo jogo', async () => {
    setup('a1', groupGames);
    const card = textOf((await htmlOf(FocusNowComponent)).querySelector('.kj'));
    expect(card).toContain('Você está em 1º lugar entre 4.');
    expect(card).toContain('As 2 primeiras vão à final.');
    expect(card).not.toContain('você joga com');
  });

  it('Trajetória da finalista: jogos dela, prêmio garantido e sem contagem até o título', async () => {
    setup('a1', [...finishedGroup, final]);
    const html = await htmlOf(FocusJourneyComponent);
    expect(textOf(html.querySelector('.kj'))).toContain('Você está na final!');
    expect(html.querySelector('.jr-headline')).toBeNull();
    expect(textOf(html)).toContain('Seus jogos');
    expect(textOf(html)).not.toContain('Caminho até a final');
    expect(textOf(html.querySelector('.jr-path'))).toContain('500');
  });

  it('Trajetória da parceira: joga a final, mas o prêmio de campeã não é dela', async () => {
    setup('a3', [...finishedGroup, final]);
    const html = await htmlOf(FocusJourneyComponent);
    expect(textOf(html.querySelector('.kj'))).toContain('Você joga a final com Ana.');
    expect(textOf(html.querySelector('.jr-path'))).not.toContain('500');
  });

  it('dupla fixa: a trajetória segue como era', async () => {
    setup('duo-1', [baseMatch({ id: 'd1', categoryId: 'c2', matchType: 'knockout', teamAId: 'duo-1', teamBId: 'duo-2' })]);
    const html = await htmlOf(FocusJourneyComponent);
    expect(html.querySelector('.kj')).toBeNull();
    expect(textOf(html)).toContain('Caminho até a final');
  });
});

describe('Aba Tabela no Rei/Rainha da Praia', () => {
  it('mostra a pontuação por rodada com a linha da atleta em destaque', async () => {
    setup('a2', groupGames);
    const html = await htmlOf(CategoryStandingsComponent);
    const mine = html.querySelector('[data-mine="true"]')!;
    expect(mine.textContent).toContain('Bia');
    expect(mine.textContent).toContain('Rodada 1: derrota, 10 pontos');
    expect(html.querySelectorAll('.st-athlete').length).toBe(4);
    expect(html.querySelector('.st-final')).toBeNull();
  });

  it('com a final montada, leva para ela', async () => {
    setup('a1', [...finishedGroup, final]);
    const html = await htmlOf(CategoryStandingsComponent);
    expect(html.querySelector('.st-final a')?.getAttribute('href')).toMatch(/\/categorias\/c1\/fases$/);
  });

  describe('entrada da categoria', () => {
    const ROUTES: Routes = [
      {
        path: 'torneios/:id/categorias/:categoriaId',
        component: CategoryShellComponent,
        children: [
          { path: 'tabela', component: CategoryStandingsComponent },
          { path: 'fases', component: CategoryPhasesComponent },
        ],
      },
    ];

    async function entryOf(matches: readonly TournamentMatch[]): Promise<{ url: string; labels: string[] }> {
      setup('a1', matches, '', ROUTES);
      const harness = await RouterTestingHarness.create('/torneios/t1/categorias/c1');
      await harness.fixture.whenStable();
      const labels = Array.from(harness.routeNativeElement!.querySelectorAll('.cat-seg a')).map((link) => textOf(link));
      return { url: TestBed.inject(Router).url, labels };
    }

    it('abre na Tabela enquanto a pontuação muda', async () => {
      const { url, labels } = await entryOf(groupGames);
      expect(url).toBe('/torneios/t1/categorias/c1/tabela');
      expect(labels).toEqual(['Tabela', 'Partidas', 'Fases']);
    });

    it('abre em Fases quando a final já tem elenco', async () => {
      expect((await entryOf([...finishedGroup, final])).url).toBe('/torneios/t1/categorias/c1/fases');
    });
  });
});
