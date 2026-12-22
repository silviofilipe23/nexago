import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Title } from '@angular/platform-browser';
import { provideRouter } from '@angular/router';
import { CategoriaDetalheComponent, categoryFormatLabel } from './categoria-detalhe.component';
import { EMPTY_INSCRIPTION_UNIFORM, type InscriptionParticipant, type TournamentInscription } from '../data/inscriptions-repository';
import { EMPTY_TOURNAMENT_COLLECTED } from '../data/tournament-collected';
import type { OrganizerTournament } from '../data/tournament.model';

function inscription(over: Partial<TournamentInscription> = {}): TournamentInscription {
  return {
    id: 'i1',
    tournamentId: 't1',
    categoryId: 'femB',
    teamId: 'team-1',
    teamName: 'Ana Paula / Beatriz Costa',
    customTeamName: null,
    participants: [],
    participantNames: ['Ana Paula', 'Beatriz Costa'],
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
        name: 'Masculino B',
        gender: 'male',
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

/** Estado interno que o teste alimenta na mão: com `id` vazio o efeito de carga devolve na
 *  primeira linha (`if (!tid || !cid) return`), então nada de Firestore entra em cena e a tela
 *  fica exatamente com os dados que este spec colocar. */
interface Internals {
  tournament: WritableSignal<OrganizerTournament | null>;
  inscriptions: WritableSignal<TournamentInscription[]>;
}

describe('CategoriaDetalheComponent — exportar lista de atletas', () => {
  let fixture: ComponentFixture<CategoriaDetalheComponent>;

  async function mount(inscriptions: TournamentInscription[]): Promise<HTMLElement> {
    // O portal roda zoneless (`provideZonelessChangeDetection` no app.config) e o alvo de teste
    // não carrega zone.js — sem isso o TestBed falha com NG0908.
    await TestBed.configureTestingModule({
      imports: [CategoriaDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(CategoriaDetalheComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.inscriptions.set(inscriptions);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('copia torneio, categoria e as equipes numeradas', async () => {
    const written: string[] = [];
    spyOn(navigator.clipboard, 'writeText').and.callFake((t: string) => {
      written.push(t);
      return Promise.resolve();
    });
    const el = await mount([
      inscription(),
      inscription({ id: 'i2', teamName: 'Pedro Lima', participantNames: ['Pedro Lima'], partnerPending: true }),
    ]);

    (el.querySelector('button.og-export-btn') as HTMLButtonElement).click();
    await fixture.whenStable();

    expect(written).toEqual([
      [
        'Circuito Verão 2026',
        'Masculino B',
        'Equipes:',
        '1 - Ana Paula e Beatriz Costa',
        '2 - Pedro Lima e parceiro',
      ].join('\n'),
    ]);
    expect(el.querySelector('.og-banner')?.textContent).toContain('2 duplas');
  });

  /** Sem área de transferência (contexto inseguro, permissão negada) o banner não pode dizer que
   *  copiou — o organizador vai colar no grupo e mandar a mensagem anterior. */
  it('área de transferência bloqueada não vira "copiada" mentiroso', async () => {
    // `callFake` (e não `returnValue`) porque a promessa rejeitada precisa nascer no clique: criada
    // no setup do spy, ela é recusada antes de qualquer `await` e o Chrome a reporta como
    // unhandled rejection, derrubando o teste por fora da asserção.
    spyOn(navigator.clipboard, 'writeText').and.callFake(() => Promise.reject(new Error('denied')));
    const el = await mount([inscription()]);

    (el.querySelector('button.og-export-btn') as HTMLButtonElement).click();
    await fixture.whenStable();

    const banner = el.querySelector('.og-banner');
    expect(banner?.classList.contains('win')).toBe(false);
    expect(banner?.textContent).toContain('Não foi possível copiar');
  });

  it('categoria sem inscrição não oferece o botão', async () => {
    const el = await mount([]);

    expect(el.querySelector('button.og-export-btn')).toBeNull();
  });
});

describe('CategoriaDetalheComponent — promover nível', () => {
  let fixture: ComponentFixture<CategoriaDetalheComponent>;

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

  async function mount(inscriptions: TournamentInscription[]): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [CategoriaDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(CategoriaDetalheComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set(tournament());
    internals.inscriptions.set(inscriptions);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  async function openDrawer(el: HTMLElement): Promise<void> {
    (el.querySelector('.og-categoria-toggle') as HTMLButtonElement).click();
    await fixture.whenStable();
  }

  it('a gaveta mostra o nível atual e o botão abre o diálogo', async () => {
    const el = await mount([inscription({ participants: [participant()] })]);
    await openDrawer(el);

    const row = el.querySelector('.og-categoria-promote-item') as HTMLElement;
    expect(row.textContent).toContain('Ana Paula');
    expect(row.textContent).toContain('Interm. 1');
    expect(el.querySelector('og-athlete-level-dialog')).toBeNull();

    (row.querySelector('button.og-mini-btn') as HTMLButtonElement).click();
    await fixture.whenStable();

    const dialog = el.querySelector('og-athlete-level-dialog');
    expect(dialog).not.toBeNull();
    expect(dialog!.querySelector('.lvl-who-name')?.textContent).toContain('Ana Paula');
  });

  /** Sem nível declarado o organizador SEMEIA o primeiro degrau — mesmo caminho do backend —,
   *  então a linha continua aparecendo, só que sem nível pra mostrar. */
  it('atleta sem nível no esporte aparece como "Sem nível"', async () => {
    const el = await mount([inscription({ participants: [participant({ levelsBySport: {} })] })]);
    await openDrawer(el);

    expect((el.querySelector('.og-categoria-promote-item') as HTMLElement).textContent).toContain('Sem nível');
  });

  /** Quem já está no topo some da lista (`promotableLevelOptions` devolve `[]`). */
  it('atleta em Open não oferece promoção', async () => {
    const el = await mount([
      inscription({ participants: [participant({ levelsBySport: { BEACH_TENNIS: 'open' } })] }),
    ]);
    await openDrawer(el);

    expect(el.querySelector('.og-categoria-promote-item')).toBeNull();
    expect(el.querySelector('.og-categoria-empty-actions')?.textContent).toContain('Nenhuma ação');
  });
});

describe('categoryFormatLabel', () => {
  it('chama o formato pelo nome que o organizador escolheu no wizard', () => {
    // O wizard oferece "Todos contra todos"; a categoria mostrava
    // "Pontos corridos" — dois nomes pro mesmo formato, na mesma jornada.
    expect(categoryFormatLabel('round_robin')).toBe('Todos contra todos');
  });

  it('não deixa formato conhecido vazar como chave crua', () => {
    // `king_of_court` caía no fallback `map[raw] ?? raw` e a tela mostrava
    // literalmente "king_of_court".
    expect(categoryFormatLabel('king_of_court')).toBe('King of the Court');
  });

  it('mantém os rótulos curtos dos demais formatos', () => {
    expect(categoryFormatLabel('groups_knockout')).toBe('Grupos + SE');
    expect(categoryFormatLabel('single_elimination')).toBe('Chave simples');
    expect(categoryFormatLabel(null)).toBe('Grupos + SE');
  });

  it('não inventa formato: o desconhecido aparece cru, não como o padrão', () => {
    // Categoria sem formato é grupos + mata-mata (o padrão da geração). Um
    // formato que a tela não conhece é outra coisa — chamá-lo de "Grupos + SE"
    // esconderia a divergência em vez de denunciá-la.
    expect(categoryFormatLabel('formato_novo_do_backend')).toBe('formato_novo_do_backend');
  });
});

describe('CategoriaDetalheComponent — qualify', () => {
  async function mount(catId: string, qualifyStatus: string | null, insc: TournamentInscription[] = []): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [CategoriaDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(CategoriaDetalheComponent);
    fixture.componentRef.setInput('catId', catId);
    await fixture.whenStable();
    const base = tournament();
    const main = { ...base.categories[0], id: 'main', name: 'Principal', maxTeams: 16 };
    const qualify = { ...base.categories[0], id: 'q', name: 'Qualify', bracketStatus: qualifyStatus };
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set({
      ...base,
      categories: [main, qualify],
      qualifyLinks: [{ qualifyCategoryId: 'q', mainCategoryId: 'main', spots: 4, directSpots: 12, promotedCount: 0 }],
    });
    internals.inscriptions.set(insc);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('principal aguardando: avisa, mostra KPI e desabilita o sorteio', async () => {
    const el = await mount('main', 'published');
    expect(el.textContent).toContain('Aguardando 4 classificados do qualify');
    expect(el.textContent).toContain('12 diretas + 4 via qualify');
    const btn = Array.from(el.querySelectorAll('button')).find((b) => b.textContent?.includes('Sortear chave'));
    expect(btn?.disabled).toBe(true);
    expect(btn?.getAttribute('title')).toBe('Disponível quando o qualify terminar');
  });

  it('qualify encerrado: sem aviso e sorteio liberado (link)', async () => {
    const el = await mount('main', 'completed', [
      inscription({ id: 'a', categoryId: 'main' }),
      inscription({ id: 'b', categoryId: 'main' }),
    ]);
    expect(el.textContent).not.toContain('Aguardando');
    expect(el.querySelector('button[disabled]')).toBeNull();
    expect(el.querySelector('a[href$="/seeds"]')).not.toBeNull();
  });

  it('Editar do qualify leva ao wizard na principal', async () => {
    const el = await mount('q', null);
    const edit = Array.from(el.querySelectorAll('a')).find((a) => a.textContent?.includes('Editar'));
    expect(edit?.getAttribute('href')).toContain('categoria=main');
  });

  it('equipe promovida ganha o selo "via qualify"', async () => {
    const el = await mount('main', 'completed', [inscription({ id: 'p1', categoryId: 'main', viaQualify: true })]);
    expect(el.textContent).toContain('via qualify');
  });
});

describe('CategoriaDetalheComponent · Rei/Rainha da Praia', () => {
  async function mount(inscriptions: TournamentInscription[]): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [CategoriaDetalheComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    const fixture = TestBed.createComponent(CategoriaDetalheComponent);
    fixture.componentRef.setInput('catId', 'femB');
    await fixture.whenStable();
    const internals = fixture.componentInstance as unknown as Internals;
    const base = tournament();
    internals.tournament.set({
      ...base,
      categories: [
        {
          ...base.categories[0]!,
          name: 'Rainha Open',
          gender: 'female',
          teamSize: 1,
          maxTeams: 15,
          bracketFormat: 'king_of_beach',
          kobConfig: { groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3 },
        },
      ],
    });
    internals.inscriptions.set(inscriptions);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('mostra o plano do formato, no gênero da categoria', async () => {
    const el = await mount([]);
    const plan = el.querySelector('og-kob-plano')!.textContent!;
    expect(plan).toContain('Rainha da Praia');
    expect(plan).toContain('Passam as três 1ªs e a melhor 2ª');
    expect(el.textContent).toContain('Rei/Rainha da Praia');
    expect(el.textContent).not.toMatch(/dupla completa|kob/i);
    expect(TestBed.inject(Title).getTitle()).toBe('Atletas — NexaGO Organizador');
  });

  it('só libera gerar os grupos com 4 confirmados', async () => {
    const three = ['a', 'b', 'c'].map((id) => inscription({ id, teamSize: 1 }));
    expect((await mount(three)).querySelector('a[href$="/seeds"]')).toBeNull();
    TestBed.resetTestingModule();
    const link = (await mount([...three, inscription({ id: 'd', teamSize: 1 })])).querySelector('a[href$="/seeds"]');
    expect(link?.textContent).toContain('Gerar grupos');
  });
});
