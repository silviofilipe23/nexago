import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import type { TournamentInscription } from '../data/inscriptions-repository';
import type { TeamLevelScore } from '../data/team-level-score';
import type { OrganizerTournament } from '../data/tournament.model';
import { QualifyRebalanceComponent } from './qualify-rebalance.component';

const tournament = {
  id: 't1',
  qualifyLinks: [{ qualifyCategoryId: 'open-q', mainCategoryId: 'open', spots: 2, directSpots: 2, promotedCount: 0 }],
  categories: [
    { id: 'open', name: 'Open Masculino', entryFee: 0, bracketStatus: null },
    { id: 'open-q', name: 'Open Masculino · Qualify', entryFee: 0, bracketStatus: null },
    { id: 'inic', name: 'Iniciante', entryFee: 0, bracketStatus: null },
  ],
} as unknown as OrganizerTournament;

function insc(id: string, categoryId: string): TournamentInscription {
  return { id, categoryId, teamName: id, viaQualify: false, paymentStatus: 'paid', paidAmount: 0, onWaitlist: false } as TournamentInscription;
}

const score = (points: number): TeamLevelScore => ({ points, rating: null, members: [] });

describe('QualifyRebalanceComponent', () => {
  let fixture: ComponentFixture<QualifyRebalanceComponent>;

  async function mount(categoryId: string): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [QualifyRebalanceComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(QualifyRebalanceComponent);
    fixture.componentRef.setInput('tournament', tournament);
    fixture.componentRef.setInput('categoryId', categoryId);
    fixture.componentRef.setInput('inscriptions', [insc('Forte', 'open'), insc('Fraca', 'open-q')]);
    fixture.componentRef.setInput('scores', new Map([['Forte', score(12)], ['Fraca', score(4)]]));
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('"Distribuir por nível" só aparece em categoria com qualify', async () => {
    expect((await mount('open')).querySelector('[data-testid="distribute-by-level"]')).not.toBeNull();
    TestBed.resetTestingModule();
    expect((await mount('inic')).querySelector('[data-testid="distribute-by-level"]')).toBeNull();
  });

  it('troca que contraria a pontuação avisa e continua liberada', async () => {
    const el = await mount('open');
    fixture.componentInstance.openSwap('Forte');
    await fixture.whenStable();

    const select = el.querySelector('[data-testid="swap-target"]') as HTMLSelectElement;
    expect([...select.options].map((o) => o.textContent?.trim())).toContain('Fraca · 4 pts');
    select.value = 'Fraca';
    select.dispatchEvent(new Event('change'));
    await fixture.whenStable();

    expect(el.querySelector('[data-testid="swap-warning"]')?.textContent).toContain('contraria a pontuação de nível');
    expect((el.querySelector('[data-testid="confirm-swap"]') as HTMLButtonElement).disabled).toBeFalse();
  });
});
