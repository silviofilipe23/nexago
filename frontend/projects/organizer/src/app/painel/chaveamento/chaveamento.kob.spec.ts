import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { TournamentMatch } from '../data/matches-repository';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { ChaveamentoComponent } from './chaveamento.component';
import { KobFasesComponent } from './kob-fases.component';
import { kobGroup, kobStageMatches } from './kob-fases.fixtures';

@Component({ selector: 'og-kob-fases', template: '{{ matches().length }}' })
class FasesStubComponent {
  readonly tournamentId = input.required<string>();
  readonly category = input.required<unknown>();
  readonly matches = input.required<readonly TournamentMatch[]>();
}

@Component({ selector: 'og-page-header', template: '<ng-content select="[title-badge]" /><ng-content />' })
class HeaderStubComponent {
  readonly title = input('');
  readonly subtitle = input('');
}

describe('ChaveamentoComponent · Rei/Rainha da Praia', () => {
  async function mount(matches: TournamentMatch[], isLoading = false): Promise<HTMLElement> {
    const tournament = { id: 't1', name: 'Copa', qualifyLinks: [], categories: [{ id: 'c1', name: 'Feminino', bracketFormat: 'king_of_beach' }] };
    const ctx = {
      loadingTournaments: signal(isLoading), loadingMatches: signal(false), tournament: signal(tournament), tournaments: signal([tournament]),
      selectedTournamentId: signal('t1'), selectedCategoryId: signal('c1'), categoryName: signal('Feminino'), matches: signal(matches), matchesFiltered: signal(matches),
    };
    await TestBed.configureTestingModule({
      imports: [ChaveamentoComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: ChaveamentoContextService, useValue: ctx }],
    })
      .overrideComponent(ChaveamentoComponent, {
        remove: { imports: [KobFasesComponent, OgPageHeaderComponent] },
        add: { imports: [FasesStubComponent, HeaderStubComponent] },
      })
      .compileComponents();
    const fixture = TestBed.createComponent(ChaveamentoComponent);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('gerada: mostra as fases no lugar da árvore, sem zoom, e conta os jogos ao vivo', async () => {
    const el = await mount(kobStageMatches(1, kobGroup('A'), [[21, 10], 'live']), true);
    expect(el.querySelector('og-kob-fases')!.textContent).toBe('3');
    expect(el.querySelector('.og-de-canvas, .og-bracket-zoom')).toBeNull();
    expect(el.textContent).toContain('1 jogo ao vivo');
    expect(el.textContent).not.toContain('Carregando');
  });

  it('ainda sem jogos: segue o vazio de sempre, e o caminho é gerar os grupos', async () => {
    const el = await mount([]);
    expect(el.querySelector('og-kob-fases')).toBeNull();
    expect(el.textContent).toContain('Chave ainda não gerada');
    expect(el.querySelector('a[href$="/seeds"]')!.textContent).toContain('Gerar grupos');
    expect(el.textContent).not.toContain('Sortear chave');
  });
});
