import { provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { TournamentInscription } from '../data/inscriptions-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { tournamentFromDoc } from '../data/tournaments-repository';
import { InscricoesComponent } from './inscricoes.component';
import type { InscricaoAction } from './inscricoes.model';

interface Internals {
  tournament: WritableSignal<OrganizerTournament | null>;
  inscriptions: WritableSignal<TournamentInscription[]>;
  categoryFilter: WritableSignal<string | null>;
  actionsFor: WritableSignal<string | null>;
  pendingConfirm: () => { message: string } | null;
  onAction: (action: InscricaoAction) => void;
  rows: () => InscricaoAction['row'][];
}

const RAINHA = {
  id: 'rainha',
  categoryName: 'Rainha B',
  genderType: 'female',
  teamSize: 1,
  bracketFormat: 'king_of_beach',
  kobConfig: { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 },
};
const DUPLAS = { id: 'open', categoryName: 'Open', bracketFormat: 'groups_knockout' };

function tournament(categories: unknown[], categoryOps: Record<string, unknown> = {}): OrganizerTournament {
  return tournamentFromDoc('t1', { name: 'Open de Verão', categories, categoryOps }, null);
}

function solo(id: string, name: string, over: Partial<TournamentInscription> = {}): TournamentInscription {
  return {
    id,
    tournamentId: 't1',
    categoryId: 'rainha',
    teamId: `team-${id}`,
    teamName: name,
    customTeamName: null,
    participants: [{ uid: `u-${id}`, name, photoUrl: null, levelsBySport: {}, legacyLevel: null }],
    participantNames: [name],
    paymentStatus: 'paid',
    paid: true,
    paidByOrganizer: true,
    needsVerification: false,
    sharePaidCount: 0,
    sharePaidUids: [],
    organizerConfirmedShareUids: [],
    partnerPending: false,
    lgpdAcceptedUids: [],
    uniformPlayer1: null,
    uniformPlayer2: null,
    uniformByUid: {},
    teamSize: 1,
    captainUid: null,
    viaQualify: false,
    paidAmount: 0,
    onWaitlist: false,
    cancellationRequest: null,
    createdAt: new Date('2026-12-01T10:00:00Z'),
    ...over,
  } as unknown as TournamentInscription;
}

describe('Inscrições na categoria Rei/Rainha da Praia', () => {
  let fixture: ComponentFixture<InscricoesComponent>;
  let screen: Internals;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [InscricoesComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(InscricoesComponent);
    screen = fixture.componentInstance as unknown as Internals;
    await fixture.whenStable();
  });

  async function show(t: OrganizerTournament, list: TournamentInscription[]): Promise<HTMLElement> {
    screen.tournament.set(t);
    screen.inscriptions.set(list);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const attributesOf = (host: HTMLElement): string =>
    [...host.querySelectorAll('[aria-label],[placeholder],[title]')]
      .map((el) => ['aria-label', 'placeholder', 'title'].map((name) => el.getAttribute(name) ?? '').join(' '))
      .join(' ');

  it('fala de atletas, sem dupla nem equipe em texto ou rótulo', async () => {
    const host = await show(tournament([RAINHA]), [solo('a', 'Ana Lima'), solo('b', 'Bia Reis')]);
    screen.actionsFor.set('a');
    await fixture.whenStable();
    expect(host.textContent).toContain('2 atletas');
    expect(`${host.textContent} ${attributesOf(host)}`.toLowerCase()).not.toMatch(/dupla|equipe|parceir|\bkob\b/);
  });

  it('antes dos grupos: atletas pagas, plano e link para gerar', async () => {
    const list = [solo('a', 'Ana'), solo('b', 'Bia', { paid: false, paymentStatus: 'pending' })];
    const host = await show(tournament([RAINHA]), list);
    const plan = host.querySelector('og-kob-inscricoes-plano')!;
    expect(plan.textContent).toContain('1 atleta paga');
    expect(plan.textContent).toContain('2 grupos de 4 atletas');
    expect(plan.querySelector('a')!.getAttribute('href')).toBe('/painel/eventos/t1/categorias/rainha/seeds');
  });

  it('com a chave publicada, explica o W.O. no lugar do plano', async () => {
    const host = await show(tournament([RAINHA], { rainha: { bracketStatus: 'published' } }), [solo('a', 'Ana')]);
    const plan = host.querySelector('og-kob-inscricoes-plano')!;
    expect(plan.textContent).toContain('Neste formato, quem sai perde os jogos por W.O.');
    expect(plan.querySelector('a')).toBeNull();
  });

  it('com outras categorias, só muda quando a do formato está em foco', async () => {
    const host = await show(tournament([RAINHA, DUPLAS]), [solo('a', 'Ana')]);
    expect(host.querySelector('og-kob-inscricoes-plano')).toBeNull();
    expect(host.querySelector('input[type=search]')!.getAttribute('placeholder')).toContain('dupla');
    screen.categoryFilter.set('rainha');
    await fixture.whenStable();
    expect(host.querySelector('og-kob-inscricoes-plano')).not.toBeNull();
    expect(host.querySelector('input[type=search]')!.getAttribute('placeholder')).not.toContain('dupla');
  });

  it('reverter pagamento fala da vaga da atleta', async () => {
    await show(tournament([RAINHA]), [solo('a', 'Ana')]);
    screen.onAction({ kind: 'revert-payment', row: screen.rows()[0]! } as InscricaoAction);
    expect(screen.pendingConfirm()!.message).toContain('A vaga continua com a atleta');
    expect(screen.pendingConfirm()!.message).not.toContain('dupla');
  });

  it('pagamento declarado concorda com uma atleta só', async () => {
    await show(tournament([RAINHA]), [solo('a', 'Ana', { needsVerification: true })]);
    const row = screen.rows()[0]!;
    expect(`${row.payNote} ${row.payTitle}`).not.toContain('atletas');
  });
});
