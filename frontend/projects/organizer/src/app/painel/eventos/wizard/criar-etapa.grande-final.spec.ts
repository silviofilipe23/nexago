import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { BR_STATES, BrLocationsService } from '@nexago/br-locations';
import { AuthService } from '../../../auth/auth.service';
import { emptyStageDraft, type PublishedLeagueForStageAdd } from '../../data/league-create.model';
import { PanelContextService } from '../../shell/panel-context.service';
import { CriarEtapaComponent } from './criar-etapa.component';

/** Switch "É a Grande Final" da nova etapa: grava no rascunho (que o `saveLeagueStage` já
 *  leva para `isGrandFinal` da liga e `isGrandFinalStage` do torneio) e a coluna
 *  "Status da etapa" acompanha o tipo escolhido. */
describe('CriarEtapaComponent · Grande Final', () => {
  let fixture: ComponentFixture<CriarEtapaComponent>;
  let host: HTMLElement;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CriarEtapaComponent],
      providers: [
        // O portal roda zoneless: sem este provider o TestBed falha com NG0908.
        provideZonelessChangeDetection(),
        provideRouter([]),
        // Sem uid o construtor não busca as ligas do organizador — a tela não faz I/O.
        { provide: AuthService, useValue: { user: () => null } },
        { provide: PanelContextService, useValue: { leagueId: () => null } },
        { provide: BrLocationsService, useValue: { states: BR_STATES, loaded: () => true, citiesFor: () => [] } },
      ],
    }).compileComponents();
    fixture = TestBed.createComponent(CriarEtapaComponent);
    host = fixture.nativeElement as HTMLElement;
    await fixture.whenStable();
  });

  function statusType(): string {
    const rows = [...host.querySelectorAll('.og-step-summary-row')];
    const row = rows.find((r) => r.querySelector('dt')?.textContent?.trim() === 'Tipo');
    return row?.querySelector('dd')?.textContent?.trim() ?? '';
  }

  function grandFinalToggle(): HTMLElement {
    const row = [...host.querySelectorAll<HTMLElement>('og-toggle-row')].find((r) => r.textContent?.includes('É a Grande Final'));
    if (!row) throw new Error('switch "É a Grande Final" não encontrado');
    return row;
  }

  it('nasce como etapa classificatória', () => {
    expect(statusType()).toBe('Etapa classificatória');
    expect(fixture.componentInstance['stage']().isGrandFinal).toBeFalse();
  });

  it('marcar o switch grava no rascunho e o status mostra Grande Final', async () => {
    grandFinalToggle().click();
    await fixture.whenStable();

    expect(fixture.componentInstance['stage']().isGrandFinal).toBeTrue();
    expect(statusType()).toBe('Grande Final');
    expect(grandFinalToggle().querySelector('.og-toggle')?.classList).toContain('on');
  });

  it('desmarcar volta para etapa classificatória', async () => {
    grandFinalToggle().click();
    await fixture.whenStable();
    grandFinalToggle().click();
    await fixture.whenStable();

    expect(fixture.componentInstance['stage']().isGrandFinal).toBeFalse();
    expect(statusType()).toBe('Etapa classificatória');
  });

  /** Liga publicada com etapas já gravadas — o que `getPublishedLeagueForStageAdd` devolve. */
  function leagueWith(stages: PublishedLeagueForStageAdd['existingStages']): PublishedLeagueForStageAdd {
    return {
      leagueId: 'l1',
      leagueName: 'Copa Goiás',
      sport: 'beachTennis',
      sportRaw: null,
      city: 'Goiânia',
      state: 'GO',
      defaultPriceCents: 22000,
      rankingTableId: 'state_circuit',
      paymentMode: 'appPixCard',
      categoriesRaw: [],
      existingStages: stages,
    };
  }

  describe('liga que já tem Grande Final', () => {
    beforeEach(async () => {
      const final = { ...emptyStageDraft(3), id: 's3', name: 'Final de Goiânia', isGrandFinal: true };
      fixture.componentInstance['league'].set(leagueWith([{ ...emptyStageDraft(1), id: 's1' }, final]));
      await fixture.whenStable();
    });

    it('trava o switch e diz qual etapa já é a final', () => {
      const toggle = grandFinalToggle();
      expect(toggle.getAttribute('aria-disabled')).toBe('true');
      expect(toggle.textContent).toContain('Esta liga já tem uma Grande Final: Final de Goiânia.');
    });

    it('clicar no switch não marca a nova etapa', async () => {
      grandFinalToggle().click();
      await fixture.whenStable();

      expect(fixture.componentInstance['stage']().isGrandFinal).toBeFalse();
      expect(statusType()).toBe('Etapa classificatória');
    });
  });

  it('liga sem Grande Final deixa o switch livre', async () => {
    fixture.componentInstance['league'].set(leagueWith([{ ...emptyStageDraft(1), id: 's1' }]));
    await fixture.whenStable();

    expect(grandFinalToggle().getAttribute('aria-disabled')).toBeNull();
    grandFinalToggle().click();
    await fixture.whenStable();
    expect(fixture.componentInstance['stage']().isGrandFinal).toBeTrue();
  });
});
