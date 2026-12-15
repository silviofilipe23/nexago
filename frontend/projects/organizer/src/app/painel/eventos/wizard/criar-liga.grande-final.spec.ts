import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import { emptyLeagueDraft, emptyStageDraft, type LeagueStageDraft } from '../../data/league-create.model';
import { CriarLigaComponent } from './criar-liga.component';

/** Editor de etapa do wizard de liga ("Editar etapa"): a liga tem no máximo uma Grande Final.
 *  Com outra etapa do calendário já marcada, o switch trava; a própria final continua editável. */
describe('CriarLigaComponent · Grande Final única', () => {
  let fixture: ComponentFixture<CriarLigaComponent>;
  let host: HTMLElement;

  const final: LeagueStageDraft = { ...emptyStageDraft(3), id: 's3', name: 'Final de Goiânia', isGrandFinal: true };
  const qualifying: LeagueStageDraft = { ...emptyStageDraft(1), id: 's1' };

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CriarLigaComponent],
      providers: [
        // O portal roda zoneless: sem este provider o TestBed falha com NG0908.
        provideZonelessChangeDetection(),
        provideRouter([]),
        // Sem uid o wizard não busca as regras padrão do organizador — a tela não faz I/O.
        { provide: AuthService, useValue: { user: () => null } },
        { provide: BrLocationsService, useValue: { states: BR_STATES, loaded: () => true, citiesFor: () => [] } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(CriarLigaComponent);
    host = fixture.nativeElement as HTMLElement;
  });

  /** Passo Etapas com o calendário dado e o editor aberto na etapa `editing`. */
  async function openEditor(stages: LeagueStageDraft[], editing: LeagueStageDraft): Promise<void> {
    const c = fixture.componentInstance;
    c['draft'].set({ ...emptyLeagueDraft(), name: 'Copa Goiás', stages });
    c['step'].set(5);
    c['stage'].set({ ...editing });
    c['subView'].set('etapa');
    fixture.detectChanges();
    await fixture.whenStable();
  }

  function grandFinalToggle(): HTMLElement {
    const row = [...host.querySelectorAll<HTMLElement>('og-toggle-row')].find((r) => r.textContent?.includes('É a Grande Final'));
    if (!row) throw new Error('switch "É a Grande Final" não encontrado');
    return row;
  }

  it('nova etapa numa liga que já tem final: switch travado e diz qual é a final', async () => {
    await openEditor([qualifying, final], emptyStageDraft(3));

    expect(grandFinalToggle().getAttribute('aria-disabled')).toBe('true');
    expect(grandFinalToggle().textContent).toContain('Esta liga já tem uma Grande Final: Final de Goiânia.');

    grandFinalToggle().click();
    await fixture.whenStable();
    expect(fixture.componentInstance['stage']().isGrandFinal).toBeFalse();
  });

  it('reabrir a própria final deixa o switch livre para desmarcar', async () => {
    await openEditor([qualifying, final], final);

    expect(grandFinalToggle().getAttribute('aria-disabled')).toBeNull();
    grandFinalToggle().click();
    await fixture.whenStable();
    expect(fixture.componentInstance['stage']().isGrandFinal).toBeFalse();
  });

  it('liga sem final deixa marcar a etapa', async () => {
    await openEditor([qualifying], emptyStageDraft(2));

    grandFinalToggle().click();
    await fixture.whenStable();
    expect(fixture.componentInstance['stage']().isGrandFinal).toBeTrue();
  });

  it('salvar uma segunda final é recusado e o calendário não muda', async () => {
    const second: LeagueStageDraft = { ...emptyStageDraft(3), id: 'novo', isGrandFinal: true };
    await openEditor([qualifying, final], second);

    fixture.componentInstance['onCta']();
    await fixture.whenStable();

    expect(fixture.componentInstance['draft']().stages.map((s) => s.id)).toEqual(['s1', 's3']);
    expect(fixture.componentInstance['subView']()).toBe('etapa');
    expect(host.querySelector('.og-banner')?.textContent).toContain('Esta liga já tem uma Grande Final.');
  });
});
