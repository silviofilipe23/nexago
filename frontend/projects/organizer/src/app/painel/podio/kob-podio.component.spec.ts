import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import type { KobMatchState } from '../data/kob';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { OgKobPodioComponent } from './kob-podio.component';

const FINAL: KobMatchState = {
  stage: null,
  groupId: '',
  sideA: ['ma', 'na'],
  sideB: ['bi', 'lu'],
  sitsOut: [],
  slots: null,
  finalists: { A: 'ma', B: 'bi' },
  isFinal: true,
  isPlaceholder: false,
};

function finalMatch(status: TournamentMatch['status']): TournamentMatch {
  return {
    id: 'f', tournamentId: 't1', categoryId: 'cat', status, winnerSide: status === 'completed' ? 1 : null,
    team1Label: 'Marina Costa / Nanda Maria Reis', team2Label: 'Bia Lopes / Lu Prado',
    teamAId: 'x', teamBId: 'y', sets: [{ a: 21, b: 19 }], matchType: 'kob_final', bestOf: 1,
    roundNumber: 1, matchNumber: 1, matchEndedAt: null, scheduledAt: null, kob: FINAL,
  } as unknown as TournamentMatch;
}

const CATEGORY = {
  id: 'cat',
  gender: 'female',
  bracketFormat: 'king_of_beach',
  kobOps: {
    config: null,
    groups: [{ id: 'A', teamIds: ['ma', 'bi', 'na', 'lu'] }],
    stage2Qualified: null,
    final: { finalists: ['ma', 'bi'], partners: ['na', 'lu'], third: 'na' },
  },
} as unknown as OrganizerTournamentCategory;

async function mount(match: TournamentMatch): Promise<HTMLElement> {
  await TestBed.configureTestingModule({ imports: [OgKobPodioComponent], providers: [provideZonelessChangeDetection()] }).compileComponents();
  const fixture = TestBed.createComponent(OgKobPodioComponent);
  // Perfis vêm da rede: o teste fica com os nomes que a partida gravou.
  spyOn(fixture.componentInstance as unknown as { loadSources: () => Promise<void> }, 'loadSources').and.resolveTo();
  fixture.componentRef.setInput('matches', [match]);
  fixture.componentRef.setInput('category', CATEGORY);
  await fixture.whenStable();
  return fixture.nativeElement as HTMLElement;
}

describe('OgKobPodioComponent', () => {
  it('desenha 2º, 1º e 3º com nomes de atletas', async () => {
    const host = await mount(finalMatch('completed'));
    expect([...host.querySelectorAll('.steps .name')].map((el) => el.textContent)).toEqual(['Bia Lopes', 'Marina Costa', 'Nanda Reis']);
    expect(host.querySelector('.champion .role')!.textContent).toBe('Rainha da Praia');
    expect(host.textContent).toContain('Campanha da Rainha');
    expect(host.textContent).toContain('Quem entrou só como parceira');
  });

  it('as iniciais são as do nome inteiro, iguais às do resto da aba', async () => {
    const host = await mount(finalMatch('completed'));
    expect(host.querySelector('.steps li:last-child og-avatar')!.textContent).toContain('NM');
    expect(host.querySelector('.partners og-avatar')!.textContent).toContain('NM');
  });

  it('final por jogar: diz quando o pódio aparece', async () => {
    const host = await mount(finalMatch('scheduled'));
    expect(host.querySelector('.podio')).toBeNull();
    expect(host.textContent).toContain('quando a final tiver uma vencedora');
  });
});
