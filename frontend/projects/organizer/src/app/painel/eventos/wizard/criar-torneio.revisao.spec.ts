import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import { emptyCategoryDraft, emptyTournamentDraft } from '../../data/tournament-create.model';
import { CriarTorneioComponent } from './criar-torneio.component';

describe('CriarTorneioComponent · passo Revisão', () => {
  let fixture: ComponentFixture<CriarTorneioComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CriarTorneioComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: AuthService, useValue: { user: () => null } },
        { provide: BrLocationsService, useValue: { states: BR_STATES, loaded: () => true, citiesFor: () => [] } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(CriarTorneioComponent);
    const component = fixture.componentInstance;
    component['draft'].set({
      ...emptyTournamentDraft(),
      name: 'Copa VH',
      locationName: 'Vegeton Beach Club',
      categories: [{ ...emptyCategoryDraft('c1'), spots: 16 }],
    });
    component['step'].set('review');
    component['maxStepReached'].set(6);
    fixture.detectChanges();
    await fixture.whenStable();
  });

  const root = () => fixture.nativeElement as HTMLElement;

  it('mostra o checklist com o selo de etapas e o resumo fixo da publicação', () => {
    expect(root().querySelector('.og-review-steps-badge')?.textContent).toMatch(/\d de 6 etapas completas/);
    const aside = root().querySelector('og-revisao-resumo')!;
    expect(aside.textContent).toContain('Copa VH');
    expect(aside.textContent).toContain('1 categoria · 16 vagas');
    expect(aside.textContent).toContain('Público');
  });

  it('"Editar" da linha leva ao passo dela', async () => {
    const row = [...root().querySelectorAll<HTMLElement>('og-review-row')].find((r) => r.textContent?.includes('Local & datas'))!;
    row.querySelector<HTMLButtonElement>('button')!.click();
    await fixture.whenStable();

    expect(fixture.componentInstance['step']()).toBe('location');
  });

  it('o card "Por link" troca a visibilidade e o selo da capa', async () => {
    const byLink = [...root().querySelectorAll<HTMLButtonElement>('[role="radio"]')].find((b) => b.textContent?.includes('Por link'))!;
    byLink.click();
    await fixture.whenStable();

    expect(fixture.componentInstance['draft']().visibility).toBe('linkOnly');
    expect(byLink.getAttribute('aria-checked')).toBe('true');
    expect(root().querySelector('.og-review-aside-badge')?.textContent?.trim()).toBe('Por link');
  });
});
