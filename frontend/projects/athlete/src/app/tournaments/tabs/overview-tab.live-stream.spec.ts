import { provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { TournamentLiveStream } from '@nexago/live-stream';
import { AuthService } from '../../auth/auth.service';
import type { TournamentMatch } from '../../data/matches-repository';
import { PublicTournamentReviewsSource } from '../../data/public-tournament-reviews.source';
import { TournamentLiveStreamSource } from '../../data/tournament-live-stream.source';
import type { TournamentSummary } from '../../data/tournaments-repository';
import { TournamentLiveStore } from '../tournament-live.store';
import { OverviewTabComponent } from './overview-tab.component';

const RESUMO = {
  id: 't1',
  name: 'Etapa Areia',
  location: 'Arena Sul',
  city: 'Goiânia',
  dateLabel: '21/04',
  startAt: null,
  endAt: null,
  categories: [],
  format: 'Dupla',
  capacity: null,
  enrolledCount: 0,
  liveMatchesNow: 0,
  featured: false,
  rawStatus: 'completed',
  isCancelled: false,
  isDraftOrCancelled: false,
  leagueId: null,
  leagueStageId: null,
  leagueStageOrder: null,
  leagueStageName: null,
  coverUrl: null,
  managerId: null,
  regulationsText: null,
  sport: 'beachVolleyball',
  paymentMode: 'appPixCard',
  organizerPix: null,
  waitlistEnabled: true,
  requireFormedPair: false,
  registrationHoldMinutes: 30,
  registrationOpensAt: null,
  registrationClosesAt: null,
  tournamentPrizes: [],
} as unknown as TournamentSummary;

describe('Visão geral — live do YouTube', () => {
  afterEach(() => TestBed.resetTestingModule());

  function mount() {
    TestBed.configureTestingModule({
      imports: [OverviewTabComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        TournamentLiveStore,
        { provide: AuthService, useValue: { user: signal(null) } },
        {
          provide: PublicTournamentReviewsSource,
          useValue: { watchSummary: () => () => undefined, watchReputation: () => () => undefined, fetchOrganizerName: () => Promise.resolve(null) },
        },
        { provide: TournamentLiveStreamSource, useValue: { watch: () => () => undefined } },
      ],
    });
    const store = TestBed.inject(TournamentLiveStore);
    store.tournament.set(RESUMO);
    const fixture = TestBed.createComponent(OverviewTabComponent);
    fixture.detectChanges();
    return { host: fixture.nativeElement as HTMLElement, store, fixture };
  }

  const LIVE: TournamentLiveStream = { provider: 'youtube', videoId: 'dQw4w9WgXcQ', courtId: 'q1', startedAtMs: null };

  it('sem live: nenhum player', () => {
    const { host } = mount();
    expect(host.querySelector('nx-live-stream-player')).toBeNull();
    expect(host.querySelector('iframe')).toBeNull();
  });

  it('com live: player logo abaixo do herói, com a quadra das partidas', () => {
    const { host, store, fixture } = mount();
    store.matches.set([{ id: 'm1', courtId: 'q1', courtName: 'Quadra Central' } as unknown as TournamentMatch]);
    store.liveStream.set(LIVE);
    fixture.detectChanges();

    const player = host.querySelector('nx-live-stream-player');
    expect(player?.previousElementSibling?.classList.contains('tdv-hero')).toBeTrue();
    expect(player?.querySelector('iframe')?.getAttribute('src')).toBe(
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?playsinline=1&rel=0',
    );
    expect(player?.querySelector('.caption')?.textContent?.trim()).toBe('Quadra Central');
  });

  it('a live encerra e o player some', () => {
    const { host, store, fixture } = mount();
    store.liveStream.set(LIVE);
    fixture.detectChanges();
    expect(host.querySelector('nx-live-stream-player')).not.toBeNull();
    store.liveStream.set(null);
    fixture.detectChanges();
    expect(host.querySelector('nx-live-stream-player')).toBeNull();
  });
});
