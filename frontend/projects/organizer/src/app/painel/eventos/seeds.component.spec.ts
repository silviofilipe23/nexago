import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Title } from '@angular/platform-browser';
import { provideRouter } from '@angular/router';
import { EMPTY_INSCRIPTION_UNIFORM, type InscriptionParticipant, type TournamentInscription } from '../data/inscriptions-repository';
import { EMPTY_TOURNAMENT_COLLECTED } from '../data/tournament-collected';
import { kocPhaseLabelAt, type KocPhaseSpec } from '../data/koc-phase-plan';
import type { OrganizerTournament } from '../data/tournament.model';
import { PersonPhotoService } from '../ui/person-photo.service';
import { ChaveamentoContextService } from '../chaveamento/chaveamento-context.service';
import { SeedsComponent, bracketFormatFromSaved } from './seeds.component';

function participant(over: Partial<InscriptionParticipant> = {}): InscriptionParticipant {
  return {
    uid: 'a1',
    name: 'Ana Paula',
    photoUrl: null,
    levelsBySport: { BEACH_TENNIS: 'intermediario_1' },
    legacyLevel: null,
    ...over,
  };
}

function inscription(over: Partial<TournamentInscription> = {}): TournamentInscription {
  return {
    id: 'i1',
    tournamentId: 't1',
    categoryId: 'femB',
    teamId: 'team-1',
    teamName: 'Ana Paula / Beatriz Costa',
    customTeamName: null,
    participants: [],
    participantNames: [],
    paymentStatus: 'paid',
    paid: true,
    paidByOrganizer: false,
    needsVerification: false,
    sharePaidCount: 0,
    sharePaidUids: [],
    organizerConfirmedShareUids: [],
    partnerPending: false,
    lgpdAcceptedUids: [],
    uniformPlayer1: EMPTY_INSCRIPTION_UNIFORM,
    uniformPlayer2: EMPTY_INSCRIPTION_UNIFORM,
    uniformByUid: {},
    teamSize: null,
    captainUid: null,
    viaQualify: false,
    paidAmount: 0,
    onWaitlist: false,
    cancellationRequest: null,
    createdAt: null,
    ...over,
  };
}

function tournament(): OrganizerTournament {
  return {
    id: 't1',
    name: 'Circuito Verão 2026',
    managerId: 'u1',
    sportLabel: 'Beach Tennis',
    sportId: 'beachTennis',
    coverUrl: null,
    status: 'andamento',
    visibility: 'publicListing',
    paymentMode: 'appPixCard',
    collected: EMPTY_TOURNAMENT_COLLECTED,
    startAt: null,
    endAt: null,
    city: null,
    location: null,
    qualifyLinks: [],
    categories: [
      {
        id: 'femB',
        name: 'Feminino B',
        gender: 'female',
        maxTeams: null,
        entryFee: 0,
        teamSize: null,
        bracketFormat: null,
        teamsPerGroup: 3,
        qualifiersPerGroup: 2,
        kocTeamsPerCourt: 4,
        kocRoundsPerBracket: 1,
        kocQualifiersPerRound: 2,
        kocPhases: null,
        kocMaxTeamsPerRound: 5,
        kocRoundDurationSec: 900,
        bestOf: null,
        uniformType: null,
        uniformNumberOnShirt: false,
        uniformNameOnShirt: false,
        uniformSizeOptionsTop: [],
        uniformSizeOptionsShorts: [],
      },
    ],
    capacity: null,
    waitlistEnabled: true,
    leagueId: null,
    courts: [],
    courtsCount: 0,
    matchOps: { dayStart: '08:00', dayEnd: '22:00', defaultMatchDurationMin: 30, minRestBetweenMatchesMin: 30, dynamicRescheduleEnabled: false },
    bigScreen: null,
    uniformRequired: false,
    uniformNumberOnShirt: false,
    uniformNameOnShirt: false,
    sponsors: [],
    myRole: null,
  };
}

/** Estado interno alimentado na mão: com `id` vazio o efeito de carga devolve na primeira linha
 *  (`if (!tid || !cid) return`), então nada de Firestore entra em cena. Mesmo seam do spec de
 *  `categoria-detalhe`. */
interface Internals {
  tournament: WritableSignal<OrganizerTournament | null>;
  eligible: WritableSignal<TournamentInscription[]>;
  loading: WritableSignal<boolean>;
  useSeeds: WritableSignal<boolean>;
  dragFrom: WritableSignal<number | null>;
  dragOver: WritableSignal<number | null>;
  kocPhases: WritableSignal<KocPhaseSpec[]>;
  redraw(): void;
  kocPhaseTitle(index: number): string;
  onDrop(targetIndex: number, event: DragEvent): void;
  onDragStart(index: number, event: DragEvent): void;
  onDragEnd(): void;
  shuffleTeams(): void;
  bumpGroupCount(delta: number): void;
  applyGroupFormat(choice: { groupCount: number; qualifiersPerGroup: number }): void;
  groupCount(): number;
  qualifiersPerGroup: WritableSignal<number>;
  overallQualifiers: WritableSignal<number>;
  setOverallMode(overall: boolean): void;
  setOverallQualifiers(total: number): void;
  setExtraMode(): void;
  extraChoice: WritableSignal<{ qualifiersPerGroup: number; extraQualifiers: number }>;
  groupsBracketConfig(): { qualifiersPerGroup: number; overallQualifiers?: number; extraQualifiers?: number };
  publishSummary(): string;
  canPublish(): boolean;
  groups(): Array<{ id: string; teamIds: string[] }>;
}

describe('SeedsComponent — avatares dos atletas', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(eligible: TournamentInscription[]): Promise<HTMLElement> {
    // Portal zoneless (`provideZonelessChangeDetection` no app.config) e o alvo de teste não
    // carrega zone.js — sem isso o TestBed falha com NG0908.
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(eligible);
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  function seedRowAvatars(el: HTMLElement): HTMLElement[] {
    return Array.from(el.querySelectorAll('.og-seed-row .og-seed-avatars .og-avatar'));
  }

  it('mostra um rosto por atleta da dupla, com a foto de cada um', async () => {
    const el = await mount([
      inscription({
        participants: [
          participant({ uid: 'a1', name: 'Ana Paula', photoUrl: 'https://cdn/ana.jpg' }),
          participant({ uid: 'a2', name: 'Beatriz Costa', photoUrl: 'https://cdn/bia.jpg' }),
        ],
      }),
    ]);

    const avatars = seedRowAvatars(el);
    expect(avatars.length).toBe(2);
    expect(avatars.map((a) => a.querySelector('img')?.getAttribute('src'))).toEqual(['https://cdn/ana.jpg', 'https://cdn/bia.jpg']);
  });

  it('atleta com foto vira botão de ampliar e abre o visualizador com nome, papel e contexto', async () => {
    const el = await mount([
      inscription({
        participants: [
          participant({ uid: 'a1', name: 'Ana Paula', photoUrl: 'https://cdn/ana.jpg' }),
          participant({ uid: 'a2', name: 'Beatriz Costa', photoUrl: 'https://cdn/bia.jpg' }),
        ],
      }),
    ]);

    const second = seedRowAvatars(el)[1]!;
    expect(second.getAttribute('role')).toBe('button');
    expect(second.getAttribute('aria-label')).toBe('Ver foto de Beatriz Costa');

    second.click();
    await fixture.whenStable();

    const photo = TestBed.inject(PersonPhotoService).photo();
    expect(photo?.photoUrl).toBe('https://cdn/bia.jpg');
    expect(photo?.name).toBe('Beatriz Costa');
    expect(photo?.role).toBe('Atleta');
    expect(photo?.meta).toBe('Feminino B · Ana Paula / Beatriz Costa');
  });

  /** Sem foto não há o que ampliar — o avatar segue só com as iniciais, sem afordância falsa. */
  it('atleta sem foto continua nas iniciais e não vira botão', async () => {
    const el = await mount([
      inscription({
        participants: [participant({ uid: 'a1', name: 'Ana Paula', photoUrl: null }), participant({ uid: 'a2', name: 'Beatriz Costa', photoUrl: null })],
      }),
    ]);

    const avatars = seedRowAvatars(el);
    expect(avatars.map((a) => a.textContent?.trim())).toEqual(['AP', 'BC']);
    expect(avatars.some((a) => a.getAttribute('role') === 'button')).toBe(false);
  });

  /** Inscrição cujo elenco ainda não resolveu perfil (reserva solo, parceiro pendente) cai no
   *  rótulo da equipe — as iniciais quebram por " / ", não por espaço, senão "Iris Lopes /
   *  Joana Vieira" viraria "IL" em vez de "IJ". */
  it('inscrição sem elenco resolvido cai num avatar só, com as iniciais da dupla', async () => {
    const el = await mount([inscription({ teamName: 'Iris Lopes / Joana Vieira', participants: [] })]);

    const avatars = seedRowAvatars(el);
    expect(avatars.length).toBe(1);
    expect(avatars[0]!.textContent?.trim()).toBe('IJ');
  });

  it('prévia de grupos também mostra os rostos, ampliáveis', async () => {
    const el = await mount([
      inscription({
        id: 'i1',
        teamId: 'team-1',
        participants: [participant({ uid: 'a1', name: 'Ana Paula', photoUrl: 'https://cdn/ana.jpg' })],
      }),
    ]);

    const groupAvatars = el.querySelectorAll('.og-seeds-group-team .og-seed-avatars .og-avatar');
    expect(groupAvatars.length).toBe(1);
    expect(groupAvatars[0]!.getAttribute('aria-label')).toBe('Ver foto de Ana Paula');
  });
});

describe('SeedsComponent — drag and drop da ordem de seeds', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(eligible: TournamentInscription[]): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(eligible);
    internals.loading.set(false);
    internals.useSeeds.set(true);
    internals.redraw();
    await fixture.whenStable();
    return internals;
  }

  function threeTeams(): TournamentInscription[] {
    return [
      inscription({ id: 'i1', teamId: 'team-1', teamName: 'Alpha / A' }),
      inscription({ id: 'i2', teamId: 'team-2', teamName: 'Bravo / B' }),
      inscription({ id: 'i3', teamId: 'team-3', teamName: 'Charlie / C' }),
    ];
  }

  it('mostra o handle de arraste quando a ordem de seeds está ligada', async () => {
    await mount(threeTeams());
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelectorAll('.og-seed-handle').length).toBe(3);
  });

  it('arrastar uma dupla para outro índice reordena a lista', async () => {
    const internals = await mount(threeTeams());
    internals.dragFrom.set(0);
    internals.onDrop(2, new DragEvent('drop', { bubbles: true, cancelable: true }));
    expect(internals.eligible().map((t) => t.teamId)).toEqual(['team-2', 'team-3', 'team-1']);
    expect(internals.dragFrom()).toBeNull();
    expect(internals.dragOver()).toBeNull();
  });

  it('sem seeds ligados o drop não muda a ordem', async () => {
    const internals = await mount(threeTeams());
    internals.useSeeds.set(false);
    internals.dragFrom.set(0);
    internals.onDrop(2, new DragEvent('drop', { bubbles: true, cancelable: true }));
    expect(internals.eligible().map((t) => t.teamId)).toEqual(['team-1', 'team-2', 'team-3']);
  });
});

describe('SeedsComponent — embaralhar a lista de duplas', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(eligible: TournamentInscription[]): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(eligible);
    internals.loading.set(false);
    internals.useSeeds.set(true);
    internals.redraw();
    await fixture.whenStable();
    return internals;
  }

  function teams(n: number): TournamentInscription[] {
    return Array.from({ length: n }, (_, i) =>
      inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1} / X` }),
    );
  }

  function shuffleButton(): HTMLButtonElement {
    const el = fixture.nativeElement as HTMLElement;
    return el.querySelector('button[aria-label="Embaralhar duplas"]') as HTMLButtonElement;
  }

  it('mostra o botão de embaralhar ao lado de ordenar por nível', async () => {
    await mount(teams(3));
    expect(shuffleButton()).toBeTruthy();
    expect(shuffleButton().disabled).toBeFalse();
  });

  it('embaralhar muda a ordem e mantém as mesmas duplas', async () => {
    const internals = await mount(teams(6));
    for (let round = 0; round < 20; round++) {
      const before = internals.eligible().map((t) => t.teamId);
      shuffleButton().click();
      const after = internals.eligible().map((t) => t.teamId);
      expect(after).not.toEqual(before);
      expect([...after].sort()).toEqual([...before].sort());
    }
  });

  it('com 2 duplas o embaralhar sempre troca as duas de lugar', async () => {
    const internals = await mount(teams(2));
    internals.shuffleTeams();
    expect(internals.eligible().map((t) => t.teamId)).toEqual(['team-2', 'team-1']);
  });

  it('refaz a prévia dos grupos com a nova ordem', async () => {
    const internals = await mount(teams(6));
    internals.shuffleTeams();
    await fixture.whenStable();
    const heads = internals.eligible().slice(0, 2).map((t) => t.teamName);
    const groupTitles = (fixture.nativeElement as HTMLElement).querySelectorAll('.og-seeds-group');
    expect(groupTitles.length).toBe(2);
    const firstOfEach = [...groupTitles].map((g) => g.querySelector('.og-seeds-group-team-name')?.textContent?.trim());
    expect(firstOfEach).toEqual(heads);
  });

  it('fica travado sem "Respeitar ordem de seeds" — o publish já sorteia', async () => {
    const internals = await mount(teams(3));
    internals.useSeeds.set(false);
    await fixture.whenStable();
    expect(shuffleButton().disabled).toBeTrue();
    internals.shuffleTeams();
    expect(internals.eligible().map((t) => t.teamId)).toEqual(['team-1', 'team-2', 'team-3']);
  });

  it('fica travado com uma dupla só', async () => {
    await mount(teams(1));
    expect(shuffleButton().disabled).toBeTrue();
  });
});

describe('SeedsComponent — grupos + mata-mata: grupos, classificados e contas', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(teamCount: number): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(
      Array.from({ length: teamCount }, (_, i) =>
        inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1} / X` }),
      ),
    );
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return internals;
  }

  function stepperValue(label: string): string {
    const el = fixture.nativeElement as HTMLElement;
    const stepper = Array.from(el.querySelectorAll('.og-seeds-stepper')).find((s) => s.querySelector('.lbl')?.textContent?.trim() === label);
    return stepper?.querySelector('.ctrl span')?.textContent?.trim() ?? '';
  }

  it('controla o número de grupos direto, e mostra o tamanho que resulta', async () => {
    const internals = await mount(10);
    expect(stepperValue('Grupos')).toBe('2');
    internals.bumpGroupCount(1);
    await fixture.whenStable();
    expect(stepperValue('Grupos')).toBe('3');
    expect((fixture.nativeElement as HTMLElement).querySelector('.og-seeds-stepper-note')?.textContent).toContain('1 grupo de 4 e 2 de 3');
    expect(internals.groups().map((g) => g.teamIds.length).sort()).toEqual([3, 3, 4]);
  });

  it('3 grupos × 2 classificados publica — o mata-mata sai com folgas', async () => {
    const internals = await mount(10);
    internals.applyGroupFormat({ groupCount: 3, qualifiersPerGroup: 2 });
    await fixture.whenStable();
    expect(internals.canPublish()).toBeTrue();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelector('.og-seeds-error')).toBeNull();
    expect(el.querySelector('og-groups-knockout-summary')?.textContent).toContain('2 folgas');
  });

  it('não deixa passar do que as duplas comportam', async () => {
    const internals = await mount(6);
    internals.applyGroupFormat({ groupCount: 99, qualifiersPerGroup: 99 });
    // 6 duplas: no máximo 3 grupos de 2, e grupo de 2 classifica no máximo 2.
    expect(internals.groupCount()).toBe(3);
    expect(internals.qualifiersPerGroup()).toBe(2);
  });

  it('um grupo com um classificado não publica, e a tela oferece o formato mais próximo', async () => {
    const internals = await mount(6);
    internals.applyGroupFormat({ groupCount: 1, qualifiersPerGroup: 1 });
    await fixture.whenStable();
    expect(internals.canPublish()).toBeFalse();
    const fix = (fixture.nativeElement as HTMLElement).querySelector<HTMLButtonElement>('.og-gk-fix')!;
    fix.click();
    await fixture.whenStable();
    expect(internals.qualifiersPerGroup()).toBe(2);
    expect(internals.canPublish()).toBeTrue();
  });

  it('clicar numa sugestão aplica grupos e classificados', async () => {
    const internals = await mount(16);
    const el = fixture.nativeElement as HTMLElement;
    const option = Array.from(el.querySelectorAll<HTMLButtonElement>('.og-gk-option')).find((o) => !o.classList.contains('active'))!;
    const before = `${internals.groupCount()}x${internals.qualifiersPerGroup()}`;
    option.click();
    await fixture.whenStable();
    expect(`${internals.groupCount()}x${internals.qualifiersPerGroup()}`).not.toBe(before);
    expect(internals.canPublish()).toBeTrue();
  });
});

/** Segundo modo de classificação do grupos + mata-mata: as K melhores de UMA
 *  classificação geral vão ao mata-mata, em vez de N por grupo. */
describe('SeedsComponent — grupos + mata-mata: melhores campanhas', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(teamCount: number): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(
      Array.from({ length: teamCount }, (_, i) =>
        inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1} / X` }),
      ),
    );
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return internals;
  }

  const el = (): HTMLElement => fixture.nativeElement as HTMLElement;
  const chips = (testId: string): HTMLButtonElement[] => Array.from(el().querySelectorAll<HTMLButtonElement>(`[data-testid="${testId}"] .og-chip`));
  const chipText = (chip: HTMLButtonElement): string => (chip.textContent ?? '').trim();
  const stepperLabels = (): string[] => Array.from(el().querySelectorAll('.og-seeds-stepper .lbl')).map((l) => (l.textContent ?? '').trim());

  it('por grupo é a largada: o stepper de sempre e o payload sem overallQualifiers', async () => {
    const internals = await mount(10);
    const mode = chips('qualify-mode');
    expect(mode.map(chipText)).toEqual(['Por grupo', 'Melhores campanhas', 'Por grupo + melhores colocados']);
    expect(mode.map((c) => c.classList.contains('active'))).toEqual([true, false, false]);
    expect(stepperLabels()).toEqual(['Classificação para o mata-mata', 'Grupos', 'Classificam por grupo']);
    expect(el().querySelector('[data-testid="overall-options"]')).toBeNull();
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 2 });
  });

  it('33 duplas: "Melhores campanhas" parte de 16 e manda overallQualifiers na geração', async () => {
    const internals = await mount(33);
    chips('qualify-mode')[1]!.click();
    await fixture.whenStable();
    expect(internals.overallQualifiers()).toBe(16);
    expect(stepperLabels()).toEqual(['Classificação para o mata-mata', 'Grupos', 'Classificam no total']);
    const options = chips('overall-options');
    expect(options.map(chipText)).toEqual(['4', '8', '16', '32']);
    expect(options.map((c) => c.classList.contains('active'))).toEqual([false, false, true, false]);
    expect(options.every((c) => !c.disabled)).toBeTrue();
    expect(el().textContent).toContain('As 16 melhores campanhas entre todos os grupos avançam; os confrontos seguem a ordem da campanha (1ª × 16ª…).');
    expect(el().querySelector('og-groups-knockout-summary')?.textContent).toContain('Melhor campanha');
    expect(el().querySelector('og-groups-knockout-summary')?.textContent).toContain('16ª melhor campanha');
    expect(internals.canPublish()).toBeTrue();
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 2, overallQualifiers: 16 });
  });

  it('escolher outro total troca a chave e o payload', async () => {
    const internals = await mount(33);
    internals.setOverallMode(true);
    await fixture.whenStable();
    chips('overall-options')[1]!.click();
    await fixture.whenStable();
    expect(internals.overallQualifiers()).toBe(8);
    expect(internals.groupsBracketConfig().overallQualifiers).toBe(8);
    expect(el().querySelector('og-groups-knockout-summary')?.textContent).toContain('8 melhores campanhas');
  });

  it('total acima do número de duplas fica travado', async () => {
    const internals = await mount(10);
    internals.setOverallMode(true);
    await fixture.whenStable();
    expect(internals.overallQualifiers()).toBe(4);
    expect(chips('overall-options').map((c) => c.disabled)).toEqual([false, false, true, true]);
  });

  it('total da categoria maior que as inscritas: não publica e diz por quê', async () => {
    const internals = await mount(10);
    internals.overallQualifiers.set(16);
    await fixture.whenStable();
    expect(internals.canPublish()).toBeFalse();
    expect(el().querySelector('.og-gk-error')?.textContent).toContain('Há 10 duplas — não dá para classificar as 16 melhores campanhas.');
    expect(internals.publishSummary()).toBe('Há 10 duplas: não dá para classificar as 16 melhores campanhas.');
  });

  it('voltar para "Por grupo" devolve o stepper e tira overallQualifiers do payload', async () => {
    const internals = await mount(16);
    internals.setOverallMode(true);
    await fixture.whenStable();
    chips('qualify-mode')[0]!.click();
    await fixture.whenStable();
    expect(internals.overallQualifiers()).toBe(0);
    expect(stepperLabels()).toContain('Classificam por grupo');
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 2 });
  });

  it('clicar de novo em "Melhores campanhas" não desfaz o total já escolhido', async () => {
    const internals = await mount(33);
    internals.setOverallMode(true);
    internals.setOverallQualifiers(8);
    internals.setOverallMode(true);
    expect(internals.overallQualifiers()).toBe(8);
  });
});

/** Terceiro modo: N por grupo + os X melhores (N+1)-ésimos. O servidor recebe
 *  Q = N + 1 e X (`extraQualifiers`). */
describe('SeedsComponent — grupos + mata-mata: vagas extras', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(teamCount: number): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(
      Array.from({ length: teamCount }, (_, i) =>
        inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1} / X` }),
      ),
    );
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return internals;
  }

  const el = (): HTMLElement => fixture.nativeElement as HTMLElement;
  const chips = (testId: string): HTMLButtonElement[] => Array.from(el().querySelectorAll<HTMLButtonElement>(`[data-testid="${testId}"] .og-chip`));
  const chipText = (chip: HTMLButtonElement): string => (chip.textContent ?? '').trim();

  it('33 duplas em 6 grupos: só oferece o que fecha e manda Q 3 + X 4', async () => {
    const internals = await mount(33);
    internals.applyGroupFormat({ groupCount: 6, qualifiersPerGroup: 2 });
    await fixture.whenStable();
    chips('qualify-mode')[2]!.click();
    await fixture.whenStable();
    expect(chips('qualify-mode').map((c) => c.classList.contains('active'))).toEqual([false, false, true]);
    expect(chips('extra-options').map(chipText)).toEqual(['1 por grupo + 2 melhores 2ºs', '2 por grupo + 4 melhores 3ºs']);
    expect(chips('extra-options').map((c) => c.classList.contains('active'))).toEqual([false, true]);
    expect(el().textContent).toContain('Os 2 primeiros de cada grupo passam direto; os 4 melhores 3ºs colocados entre os grupos também avançam');
    expect(el().querySelector('og-groups-knockout-summary')?.textContent).toContain('3º · 4ª melhor campanha');
    expect(internals.canPublish()).toBeTrue();
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 3, extraQualifiers: 4 });
    expect(internals.publishSummary()).toContain('33 duplas');
  });

  it('escolher a outra combinação troca o payload; voltar para "Por grupo" mantém o N', async () => {
    const internals = await mount(33);
    internals.applyGroupFormat({ groupCount: 6, qualifiersPerGroup: 2 });
    internals.setExtraMode();
    await fixture.whenStable();
    chips('extra-options')[0]!.click();
    await fixture.whenStable();
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 2, extraQualifiers: 2 });
    chips('qualify-mode')[0]!.click();
    await fixture.whenStable();
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 1 });
  });

  it('trocar o nº de grupos reajusta X para o mesmo N', async () => {
    const internals = await mount(33);
    internals.applyGroupFormat({ groupCount: 6, qualifiersPerGroup: 2 });
    internals.setExtraMode();
    internals.applyGroupFormat({ groupCount: 5, qualifiersPerGroup: 2 });
    await fixture.whenStable();
    // 5 grupos × 2 = 10 → 16 pede 6 extras, mais que os grupos; 5 × 1 + 3 = 8 fecha.
    expect(internals.groupsBracketConfig()).toEqual({ qualifiersPerGroup: 2, extraQualifiers: 3 });
    expect(internals.canPublish()).toBeTrue();
  });

  it('sem combinação que feche nos grupos atuais: avisa e não publica', async () => {
    const internals = await mount(16);
    internals.applyGroupFormat({ groupCount: 4, qualifiersPerGroup: 2 });
    internals.setExtraMode();
    await fixture.whenStable();
    expect(chips('extra-options').length).toBe(0);
    expect(el().querySelector('og-groups-knockout-summary')).toBeNull();
    expect(el().textContent).toContain('Com 4 grupos nenhuma combinação fecha o mata-mata sem folgas');
    expect(internals.canPublish()).toBeFalse();
    expect(internals.publishSummary()).toBe('Com 4 grupos não há vagas extras que fechem o mata-mata: mude o número de grupos.');
  });

  it('combinação gravada que não fecha: fica à vista com o motivo', async () => {
    const internals = await mount(33);
    internals.applyGroupFormat({ groupCount: 6, qualifiersPerGroup: 2 });
    internals.setExtraMode();
    internals.extraChoice.set({ qualifiersPerGroup: 3, extraQualifiers: 3 });
    await fixture.whenStable();
    expect(internals.canPublish()).toBeFalse();
    expect(internals.publishSummary()).toContain('15 classificados');
  });

  it('melhores campanhas desliga as vagas extras', async () => {
    const internals = await mount(33);
    internals.setExtraMode();
    internals.setOverallMode(true);
    await fixture.whenStable();
    expect(chips('qualify-mode').map((c) => c.classList.contains('active'))).toEqual([false, true, false]);
    expect(internals.groupsBracketConfig().extraQualifiers).toBeUndefined();
  });
});

/** O rótulo da fase é UMA regra, em `koc-phase-plan.ts`, chamada tanto por esta
 *  tela quanto pelo aviso de divergência do chaveamento (`koc-drift.ts`). Eram
 *  duas cópias que concordavam por acaso; este bloco é o que impede a tela de
 *  voltar a ter a sua. */
describe('SeedsComponent — rótulo da fase vem da regra compartilhada', () => {
  function phase(bracketCount: number): KocPhaseSpec {
    return {
      bracketSizes: Array.from({length: bracketCount}, () => 4),
      roundsPerBracket: 1,
      qualifiersPerRound: 1,
      durationSec: 900,
    };
  }

  async function mountWithPlan(phaseCount: number): Promise<Internals> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.loading.set(false);
    internals.kocPhases.set(Array.from({length: phaseCount}, (_, i) => phase(i + 1)));
    await fixture.whenStable();
    return internals;
  }

  it('três fases: Classificatória, Semifinal, Final — exatamente o que a regra diz', async () => {
    const internals = await mountWithPlan(3);
    const titles = [0, 1, 2].map((i) => internals.kocPhaseTitle(i));
    expect(titles).toEqual(['Classificatória', 'Semifinal', 'Final']);
    expect(titles).toEqual([0, 1, 2].map((i) => kocPhaseLabelAt(i, 3)));
  });

  it('duas fases: a primeira NÃO vira Semifinal', async () => {
    const internals = await mountWithPlan(2);
    expect([0, 1].map((i) => internals.kocPhaseTitle(i))).toEqual(['Classificatória', 'Final']);
  });
});

/** Estado extra do plano de KOTC. Separado de `Internals` porque só este bloco
 *  precisa trocar o formato e o teto na mão. */
interface KocInternals extends Internals {
  format: WritableSignal<'king_of_court'>;
  kocMaxTeamsPerRound: WritableSignal<number>;
}

/**
 * Campo que cabe numa chave só: a tela precisa OFERECER a final.
 *
 * Quando oferecer é regra pura, com teste em `koc-phase-plan.spec.ts`. O que só
 * este bloco pega é a FIAÇÃO: a linha da final é a única da tabela onde "Chaves"
 * e "Classificam" viram texto fixo, então a régua nova precisa chegar lá dentro
 * — um teste de função pura seguiria verde com a tela sem botão nenhum.
 */
describe('SeedsComponent — a final de 6 duplas pode ser partida', () => {
  function finalOf(field: number): KocPhaseSpec {
    return {bracketSizes: [field], roundsPerBracket: 1, qualifiersPerRound: 0, durationSec: 900};
  }

  async function mountKoc(field: number): Promise<{
    internals: KocInternals;
    el: HTMLElement;
    settle: () => Promise<void>;
  }> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as KocInternals;
    internals.tournament.set(tournament());
    internals.loading.set(false);
    internals.format.set('king_of_court');
    internals.kocMaxTeamsPerRound.set(6);
    internals.kocPhases.set([finalOf(field)]);
    await fixture.whenStable();
    return {
      internals,
      el: fixture.nativeElement as HTMLElement,
      settle: async () => { await fixture.whenStable(); },
    };
  }

  /** A célula "Classificam" da linha `row` da tabela de fases. */
  function qualifiersCell(el: HTMLElement, row: number): HTMLElement {
    const line = el.querySelectorAll('.og-koc-plan-row')[row];
    const cell = Array.from(line?.querySelectorAll('.og-seeds-stepper') ?? [])
      .find((c) => c.querySelector('.lbl')?.textContent?.trim() === 'Classificam');
    return cell as HTMLElement;
  }

  function buttonsOf(cell: HTMLElement): HTMLButtonElement[] {
    return Array.from(cell.querySelectorAll('button'));
  }

  it('campo de 6: a linha da final ganha os botões de Classificam, com o − travado no pódio', async () => {
    const {el} = await mountKoc(6);
    const buttons = buttonsOf(qualifiersCell(el, 0));
    expect(buttons.length).toBe(2);
    expect(buttons[0]!.disabled).toBeTrue();
    expect(qualifiersCell(el, 0).textContent).toContain('pódio');
  });

  it('campo de 4: nada muda — a final segue sendo o torneio inteiro', async () => {
    const {el} = await mountKoc(4);
    expect(buttonsOf(qualifiersCell(el, 0)).length).toBe(0);
    expect(qualifiersCell(el, 0).textContent).toContain('pódio');
  });

  it('o + na final de 6 faz nascer o funil 6→5→4→final', async () => {
    const {el, internals, settle} = await mountKoc(6);
    buttonsOf(qualifiersCell(el, 0))[1]!.click();
    await settle();

    expect(internals.kocPhases()).toEqual([
      {bracketSizes: [6], roundsPerBracket: 1, qualifiersPerRound: 5, durationSec: 900},
      {bracketSizes: [5], roundsPerBracket: 1, qualifiersPerRound: 4, durationSec: 900},
      {bracketSizes: [4], roundsPerBracket: 1, qualifiersPerRound: 0, durationSec: 900},
    ]);
    expect(el.querySelectorAll('.og-koc-plan-row').length).toBe(3);
    expect(internals.kocPhaseTitle(2)).toBe('Final');
    expect(internals.kocPhaseTitle(1)).toBe('Semifinal');
  });

  it('descer as classificadas abaixo do piso desfaz a final e volta à rodada única', async () => {
    const {el, internals, settle} = await mountKoc(6);
    buttonsOf(qualifiersCell(el, 0))[1]!.click();
    await settle();

    // 5 → 4 → 3 → 2: no 2 a cascata colapsa, porque a final ficaria abaixo do piso.
    for (const _ of [1, 2, 3]) {
      buttonsOf(qualifiersCell(el, 0))[0]!.click();
      await settle();
    }
    expect(internals.kocPhases()).toEqual([finalOf(6)]);
    expect(el.querySelectorAll('.og-koc-plan-row').length).toBe(1);
  });
});

/**
 * "Todos contra todos" já era rótulo do wizard e `TournamentBracketSystem` válido,
 * mas a tela de gerar chave só oferecia 4 formatos e o servidor recusava
 * `round_robin`. Aqui fica a ponta da tela: o chip, o resumo do tamanho do dia
 * (que é a informação que decide o formato) e o piso de 3 duplas.
 */
describe('SeedsComponent — todos contra todos', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  async function mount(teamCount: number): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.eligible.set(
      Array.from({ length: teamCount }, (_, i) =>
        inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1}` }),
      ),
    );
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  function chips(el: HTMLElement): HTMLButtonElement[] {
    return Array.from(el.querySelectorAll('.og-filter-bar .og-chip'));
  }

  async function pickRoundRobin(el: HTMLElement): Promise<void> {
    chips(el).find((c) => c.textContent?.trim() === 'Todos contra todos')!.click();
    await fixture.whenStable();
  }

  it('oferece "Todos contra todos" entre os formatos', async () => {
    const el = await mount(6);

    expect(chips(el).map((c) => c.textContent?.trim())).toContain('Todos contra todos');
  });

  it('resume o tamanho do dia: jogos da tabela, final e disputa de 3º', async () => {
    const el = await mount(6);

    await pickRoundRobin(el);

    // C(6,2) = 15. É o número que decide se o formato cabe no dia — sem ele o
    // organizador só descobre o tamanho da tabela depois de publicar a chave.
    const summary = el.querySelector('.og-seeds-rr-summary')!.textContent!;
    expect(summary).toContain('15 jogos');
    expect(summary).toContain('final');
    expect(summary).toContain('disputa de 3º');
  });

  it('não promete disputa de 3º quando a tabela tem só 3 duplas', async () => {
    const el = await mount(3);

    await pickRoundRobin(el);

    const summary = el.querySelector('.og-seeds-rr-summary')!.textContent!;
    expect(summary).toContain('3 jogos');
    expect(summary).not.toContain('disputa de 3º');
  });

  it('avisa quando a tabela fica longa demais pro dia', async () => {
    const el = await mount(10);

    await pickRoundRobin(el);

    // C(10,2) = 45 jogos numa categoria só: cabe no código, não cabe no dia.
    expect(el.querySelector('.og-seeds-rr-warning')!.textContent).toContain('45 jogos');
  });

  it('não pede configuração de grupo: a tabela é uma só', async () => {
    const el = await mount(6);

    await pickRoundRobin(el);

    expect(el.querySelectorAll('.og-seeds-stepper').length).toBe(0);
  });

  function publishButton(el: HTMLElement): HTMLButtonElement {
    return Array.from(el.querySelectorAll('button')).find((b) => b.textContent?.includes('Publicar chave'))!;
  }

  it('não deixa publicar uma tabela de 2 duplas', async () => {
    const el = await mount(2);

    await pickRoundRobin(el);

    // Com 2 duplas a "tabela" é um jogo só e a final repetiria o mesmo
    // confronto. O servidor recusa; a tela não deve nem deixar tentar.
    expect(publishButton(el).disabled).toBe(true);
  });

  it('explica por que não dá pra publicar com 2 duplas', async () => {
    const el = await mount(2);

    await pickRoundRobin(el);

    // Botão desabilitado sem texto nenhum é a pior versão: o organizador fica
    // clicando sem entender. A mensagem tem de citar o piso.
    expect(el.querySelector('.og-seeds-error')?.textContent).toContain('3 duplas');
    expect(el.querySelector('.og-seeds-rr-summary')).toBeNull();
  });

  it('libera a publicação a partir de 3 duplas', async () => {
    const el = await mount(3);

    await pickRoundRobin(el);

    expect(publishButton(el).disabled).toBe(false);
  });

  it('não fala de grupo no critério de semeadura — aqui não há grupo', async () => {
    const el = await mount(6);

    await pickRoundRobin(el);

    // O texto padrão explica "cabeças distribuídas 1 por grupo, snake": é a
    // regra de grupos + mata-mata. Numa tabela única não há grupo nenhum, e a
    // ordem de seeds só decide a SEQUÊNCIA dos jogos.
    const criterio = el.querySelector('og-toggle-row')!.textContent!;
    expect(criterio).not.toContain('por grupo');
    expect(criterio).toContain('sequência dos jogos');
  });

  it('mantém a explicação de grupos quando o formato é grupos + mata-mata', async () => {
    const el = await mount(6);

    expect(el.querySelector('og-toggle-row')!.textContent).toContain('por grupo');
  });

  it('reabre a categoria já salva como todos contra todos', () => {
    expect(bracketFormatFromSaved('round_robin')).toBe('round_robin');
  });

  it('continua reabrindo os formatos antigos, e ignora o que não conhece', () => {
    expect(bracketFormatFromSaved('single_elimination')).toBe('single_elimination');
    expect(bracketFormatFromSaved('king_of_court')).toBe('king_of_court');
    expect(bracketFormatFromSaved('formato_que_nao_existe')).toBeNull();
    expect(bracketFormatFromSaved(null)).toBeNull();
  });
});

/** Categoria de qualify (`femB` é o qualify de `main`) e a principal que espera por ele. */
describe('SeedsComponent — qualify', () => {
  let fixture: ComponentFixture<SeedsComponent>;

  function withQualify(qualifyStatus: string | null): OrganizerTournament {
    const base = tournament();
    const femB = base.categories[0]!;
    return {
      ...base,
      categories: [
        { ...femB, bracketStatus: qualifyStatus },
        { ...femB, id: 'main', name: 'Feminino A' },
      ],
      qualifyLinks: [{ qualifyCategoryId: 'femB', mainCategoryId: 'main', spots: 4, directSpots: 0, promotedCount: 0 }],
    };
  }

  async function mount(catId: string, teamCount: number, qualifyStatus: string | null = null): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', catId);
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(withQualify(qualifyStatus));
    internals.eligible.set(
      Array.from({ length: teamCount }, (_, i) =>
        inscription({ id: `i${i + 1}`, categoryId: catId, teamId: `team-${i + 1}`, teamName: `Dupla ${i + 1}` }),
      ),
    );
    internals.loading.set(false);
    internals.redraw();
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const headerButton = (el: HTMLElement): HTMLButtonElement => el.querySelector('.og-seeds-hdr-act.og-mini-btn-primary')!;

  it('formato fixo "Qualify", sem os chips, com a prévia da chave', async () => {
    const el = await mount('femB', 9);

    expect(el.querySelectorAll('.og-filter-bar .og-chip').length).toBe(0);
    expect(el.querySelector('.og-qualify-format')?.textContent?.trim()).toBe('Qualify');
    expect(el.querySelector('[data-testid="qualify-preview"]')?.textContent?.trim()).toBe(
      '4 seções · 2 rodadas · 7 folgas · 5 jogos',
    );
    expect(headerButton(el).textContent).toContain('Publicar chave');
    expect(headerButton(el).disabled).toBeFalse();
  });

  it('vaga para todos: avisa e troca o botão por "Classificar todos"', async () => {
    const el = await mount('femB', 4);

    expect(el.querySelector('[data-testid="qualify-preview"]')?.textContent?.trim()).toBe('Há vagas para todos os inscritos.');
    expect(headerButton(el).textContent).toContain('Classificar todos');
    expect(headerButton(el).disabled).toBeFalse();
  });

  it('qualify já classificado: "Classificar todos" desabilitado e avisa', async () => {
    const el = await mount('femB', 4, 'completed');

    expect(el.querySelector('[data-testid="qualify-preview"]')?.textContent?.trim()).toBe(
      'Todos os inscritos já foram classificados.',
    );
    expect(headerButton(el).textContent).toContain('Classificar todos');
    expect(headerButton(el).disabled).toBeTrue();
  });

  it('principal com o qualify em andamento: mensagem do servidor e publicação travada', async () => {
    const el = await mount('main', 6, 'published');

    expect(el.querySelector('[data-testid="qualify-pending"]')?.textContent?.trim()).toBe(
      'Aguardando o fim do qualify para sortear a chave principal.',
    );
    expect(headerButton(el).disabled).toBeTrue();
  });

  it('principal com o qualify concluído: publica normalmente', async () => {
    const el = await mount('main', 6, 'completed');

    expect(el.querySelector('[data-testid="qualify-pending"]')).toBeNull();
    expect(headerButton(el).disabled).toBeFalse();
  });
});

describe('SeedsComponent — classificar todos do qualify', () => {
  let fixture: ComponentFixture<SeedsComponent>;
  let reloadTournaments: jasmine.Spy;

  interface PromoteInternals extends Internals {
    publishing: WritableSignal<boolean>;
    promoteQualifiersCall: jasmine.Spy;
    promoteAll(): Promise<void>;
  }

  async function mount(): Promise<PromoteInternals> {
    reloadTournaments = jasmine.createSpy('reloadTournaments').and.resolveTo();
    await TestBed.configureTestingModule({
      imports: [SeedsComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: ChaveamentoContextService, useValue: { reloadTournaments, categories: () => [] } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as PromoteInternals;
    const base = tournament();
    internals.tournament.set({
      ...base,
      categories: [base.categories[0]!, { ...base.categories[0]!, id: 'main', name: 'Feminino A' }],
      qualifyLinks: [{ qualifyCategoryId: 'femB', mainCategoryId: 'main', spots: 4, directSpots: 0, promotedCount: 0 }],
    });
    internals.eligible.set(
      Array.from({ length: 3 }, (_, i) => inscription({ id: `i${i + 1}`, teamId: `team-${i + 1}` })),
    );
    internals.loading.set(false);
    await fixture.whenStable();
    return internals;
  }

  it('depois de classificar todos, recarrega o torneio do contexto', async () => {
    const internals = await mount();
    internals.promoteQualifiersCall = jasmine
      .createSpy('promoteQualifiers')
      .and.resolveTo({ created: 3, removed: 0, drift: false, decided: true });

    await internals.promoteAll();

    expect(internals.promoteQualifiersCall).toHaveBeenCalledWith({ tournamentId: 't1', categoryId: 'femB', promoteAll: true });
    expect(reloadTournaments).toHaveBeenCalledTimes(1);
  });

  const headerButton = (): HTMLButtonElement =>
    (fixture.nativeElement as HTMLElement).querySelector('.og-seeds-hdr-act.og-mini-btn-primary')!;

  it('depois de classificar todos, o botão fica desabilitado sem recarregar a tela', async () => {
    const internals = await mount();
    internals.promoteQualifiersCall = jasmine
      .createSpy('promoteQualifiers')
      .and.resolveTo({ created: 3, removed: 0, drift: false, decided: true });
    expect(headerButton().disabled).toBeFalse();

    await internals.promoteAll();
    await fixture.whenStable();

    expect(headerButton().textContent).toContain('Classificar todos');
    expect(headerButton().disabled).toBeTrue();
  });

  it('falha ao classificar: não recarrega e o botão continua habilitado', async () => {
    const internals = await mount();
    internals.promoteQualifiersCall = jasmine.createSpy('promoteQualifiers').and.rejectWith(new Error('boom'));

    await internals.promoteAll();
    await fixture.whenStable();

    expect(reloadTournaments).not.toHaveBeenCalled();
    expect(headerButton().disabled).toBeFalse();
  });

  it('o aviso de processamento fala em classificar, não em sortear', async () => {
    const internals = await mount();
    internals.publishing.set(true);
    await fixture.whenStable();

    const overlay = (fixture.nativeElement as HTMLElement).querySelector('app-nx-processing-overlay');
    expect(overlay?.textContent).toContain('Classificando…');
    expect(overlay?.textContent).toContain('Levando as duplas para a chave principal.');
    expect(overlay?.textContent).not.toContain('Sorteando a chave…');
  });
});

describe('SeedsComponent · Rei/Rainha da Praia', () => {
  async function render(over: { bracketFormat: string | null; loadFailed?: boolean }): Promise<HTMLElement> {
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: PersonPhotoService, useValue: { open: () => undefined } },
      ],
    });
    const fixture = TestBed.createComponent(SeedsComponent);
    fixture.componentRef.setInput('catId', 'femB');
    const base = tournament();
    const internals = fixture.componentInstance as unknown as Internals & { loadFailed: WritableSignal<boolean> };
    internals.tournament.set({ ...base, categories: base.categories.map((c) => ({ ...c, bracketFormat: over.bracketFormat })) });
    internals.eligible.set([1, 2, 3, 4].map((n) => inscription({ id: `i${n}`, teamId: `t${n}`, participants: [participant({ name: `Atleta ${n}` })] })));
    internals.loadFailed.set(over.loadFailed ?? false);
    internals.loading.set(false);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('abre a tela de gerar grupos no lugar das cabeças de chave', async () => {
    const host = await render({ bracketFormat: 'king_of_beach' });
    expect(host.querySelector('og-kob-grupos-editor')).not.toBeNull();
    expect(host.textContent).toContain('Gerar grupos e jogos');
    expect(host.textContent).not.toContain('Gerar chave');
    expect(TestBed.inject(Title).getTitle()).toBe('Gerar grupos — NexaGO Organizador');
  });

  it('os outros formatos seguem na tela de sempre', async () => {
    const host = await render({ bracketFormat: 'groups_knockout' });
    expect(host.querySelector('og-kob-grupos-editor')).toBeNull();
    expect(host.textContent).toContain('Gerar chave');
  });

  it('falha ao carregar mostra o erro com nova tentativa, nunca "faltam atletas"', async () => {
    const host = await render({ bracketFormat: 'king_of_beach', loadFailed: true });
    expect(host.querySelector('[role="alert"]')!.textContent).toContain('Não foi possível carregar as inscrições');
    expect(host.textContent).toContain('Tentar de novo');
    expect(host.querySelector('og-kob-grupos-editor')).toBeNull();
  });
});
