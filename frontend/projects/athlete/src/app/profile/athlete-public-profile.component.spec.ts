import { provideZonelessChangeDetection, signal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap, provideRouter } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { AthleteGamificationService } from './athlete-gamification.service';
import { AthletePublicProfileComponent, type PublicAthleteProfile } from './athlete-public-profile.component';
import { VOTING_AWARDS_API, votingAwardFromRaw, type VotingAwardDoc, type VotingAwardsApi } from './voting-awards';

const ATHLETE_UID = 'u-rafael';

function award(): VotingAwardDoc {
  return votingAwardFromRaw('t1_c1_u-rafael', {
    uid: ATHLETE_UID,
    tournamentId: 't1',
    tournamentName: 'Copa Areia Dourada',
    categoryId: 'c1',
    categoryName: 'Iniciante Masculino',
    awardLabel: 'Melhor jogador da competição',
    sharedPrize: false,
    announcedAt: { toDate: () => new Date(2027, 2, 14) },
  })!;
}

function athleteProfile(): PublicAthleteProfile {
  return {
    uid: ATHLETE_UID,
    fullName: 'Rafael Moura',
    handle: 'rafael',
    headline: '',
    bio: 'Bio',
    city: 'Goiânia',
    state: 'GO',
    country: 'BR',
    locationLabel: 'Goiânia, GO',
    coverPhotoUrl: null,
    profilePhotoUrl: null,
    highlightPhotoUrls: [],
    sports: [],
    primarySport: null,
    level: 'Iniciante',
    category: null,
    favoritePosition: null,
    dominantHand: null,
    heightLabel: null,
    preferredCourtSide: null,
    partnerName: null,
    instagram: null,
    instagramUrl: null,
    availabilityNote: null,
    availabilitySlots: [],
    goals: null,
    achievements: [],
    lookingForPartner: false,
    openToTournaments: false,
    openToCasualGames: false,
    completionScore: 60,
    profileStrength: 'media',
    rankings: [],
  } as unknown as PublicAthleteProfile;
}

describe('AthletePublicProfileComponent — Destaques', () => {
  let fixture: ComponentFixture<AthletePublicProfileComponent>;

  async function settle(): Promise<void> {
    await fixture.whenStable();
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  }

  /** Visitante sem sessão: o perfil público abre para qualquer pessoa. */
  async function render(load: VotingAwardsApi['load']): Promise<string> {
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: VOTING_AWARDS_API, useValue: { load } },
        // Sem handle o carregamento real do perfil nem sai (sem leitura no Firestore); o spec injeta o perfil.
        {
          provide: ActivatedRoute,
          useValue: { snapshot: { paramMap: convertToParamMap({}), queryParamMap: convertToParamMap({}) } },
        },
        { provide: AuthService, useValue: { user: signal(null), authReady: signal(true), isAuthenticated: signal(false), devEmail: signal(null) } },
        { provide: AthleteGamificationService, useValue: {} },
      ],
    });
    fixture = TestBed.createComponent(AthletePublicProfileComponent);
    await settle();
    (fixture.componentInstance as unknown as { profile: { set(p: PublicAthleteProfile): void } }).profile.set(athleteProfile());
    (fixture.componentInstance as unknown as { loading: { set(v: boolean): void } }).loading.set(false);
    (fixture.componentInstance as unknown as { error: { set(v: null): void } }).error.set(null);
    await settle();
    return (fixture.nativeElement as HTMLElement).textContent!.replace(/\s+/g, ' ');
  }

  afterEach(() => TestBed.resetTestingModule());

  it('perfil de outro atleta (sem login) mostra "Destaques" com o selo e "Eleito por votação"', async () => {
    const load = jasmine.createSpy('load').and.resolveTo([award()]);
    const text = await render(load);
    expect(load).toHaveBeenCalledWith(ATHLETE_UID);
    expect(text).toContain('Destaques');
    expect(text).toContain('Melhor jogador da competição · Copa Areia Dourada · Iniciante Masculino · 2027');
    expect(text).toContain('Eleito por votação');
  });

  it('sem prêmios a seção some', async () => {
    const text = await render(() => Promise.resolve([]));
    expect(text).toContain('Rafael Moura');
    expect(text).not.toContain('Destaques');
  });

  it('erro ao ler os prêmios: seção oculta e o resto do perfil segue', async () => {
    const text = await render(() => Promise.reject(new Error('permission-denied')));
    expect(text).toContain('Rafael Moura');
    expect(text).not.toContain('Destaques');
  });
});
