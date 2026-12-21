import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap, provideRouter } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { VOTING_API, type VotingApi } from './data/voting-api';
import { VotacaoTorneioComponent } from './votacao-torneio.component';
import { votingStandingsFromRaw, type VotingStandings } from './voting.logic';
import type { VotingTournamentInfo } from './voting-view.logic';

@Component({ selector: 'app-at-panel-shell', template: '<ng-content />' })
class PanelShellStubComponent {
  readonly userName = input('Atleta');
  readonly guest = input(false);
}

const TID = 't1';

function standings(categoryId: string, phase: string, prizeText = 'R$ 200,00 + Medalha'): VotingStandings {
  return votingStandingsFromRaw({
    tournamentId: TID,
    categoryId,
    phase,
    awardLabel: 'Melhor jogador da competição',
    prizeText,
    candidates: [],
  })!;
}

const INFO: VotingTournamentInfo = {
  name: 'Copa Areia Dourada',
  categoryNames: { c1: 'Iniciante Masculino', c2: 'Intermediário Masculino', c3: 'Open Feminino' },
  categoryOrder: ['c1', 'c2', 'c3'],
};

describe('VotacaoTorneioComponent', () => {
  let fixture: ComponentFixture<VotacaoTorneioComponent>;
  let next: ((byCat: Record<string, VotingStandings>) => void) | null;
  let onError: ((e: unknown) => void) | undefined;
  let info: VotingTournamentInfo | null;
  let unsubscribe: jasmine.Spy;

  async function settle(): Promise<void> {
    await fixture.whenStable();
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  }

  async function render(byCat: Record<string, VotingStandings> | 'none'): Promise<HTMLElement> {
    const api: Partial<VotingApi> = {
      watchStandings: (_tid, cb, err) => {
        next = cb;
        onError = err;
        return Promise.resolve(unsubscribe);
      },
      fetchTournamentInfo: () => Promise.resolve(info),
    };
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: VOTING_API, useValue: api },
        {
          provide: AuthService,
          useValue: { user: signal(null), authReady: signal(true), isAuthenticated: signal(false) },
        },
        { provide: ActivatedRoute, useValue: { snapshot: { paramMap: convertToParamMap({ tournamentId: TID }) } } },
      ],
    }).overrideComponent(VotacaoTorneioComponent, {
      remove: { imports: [AtPanelShellComponent] },
      add: { imports: [PanelShellStubComponent] },
    });
    fixture = TestBed.createComponent(VotacaoTorneioComponent);
    await settle();
    if (byCat !== 'none') {
      next?.(byCat);
      await settle();
    }
    return fixture.nativeElement as HTMLElement;
  }

  const text = (host: HTMLElement) => host.textContent!.replace(/\s+/g, ' ');

  beforeEach(() => {
    next = null;
    onError = undefined;
    info = INFO;
    unsubscribe = jasmine.createSpy('unsubscribe');
  });

  it('lista as categorias com votação, com o nome do torneio, e cada uma leva à sua página', async () => {
    const host = await render({
      c1: standings('c1', 'open'),
      c2: standings('c2', 'waiting'),
      c3: standings('c3', 'cancelled'),
    });
    expect(text(host)).toContain('Copa Areia Dourada');
    expect(text(host)).toContain('Iniciante Masculino');
    expect(text(host)).toContain('Melhor jogador da competição · R$ 200,00 + Medalha');
    expect(text(host)).toContain('Intermediário Masculino');
    expect(text(host)).toContain('Abre quando a chave for publicada');
    expect(text(host)).toContain('Em breve');
    expect(text(host)).not.toContain('Open Feminino');

    const links = Array.from(host.querySelectorAll<HTMLAnchorElement>('a.vt-cat'));
    expect(links.map((a) => a.getAttribute('href'))).toEqual([`/votacao/${TID}/c1`]);
    expect(links[0].textContent).toContain('Votar');
  });

  it('sem categoria com votação: "Esta votação não está disponível"', async () => {
    const host = await render({ c3: standings('c3', 'cancelled') });
    expect(text(host)).toContain('Esta votação não está disponível');
  });

  it('torneio inexistente: "Esta votação não está disponível"', async () => {
    info = null;
    const host = await render({ c1: standings('c1', 'open') });
    expect(text(host)).toContain('Esta votação não está disponível');
  });

  it('erro do listener sai do carregando', async () => {
    const host = await render('none');
    onError!({ code: 'unavailable' });
    await settle();
    expect(host.querySelector('.rf-spinner')).toBeNull();
    expect(text(host)).toContain('Tentar de novo');
  });

  it('para de ouvir ao sair da tela', async () => {
    await render({});
    fixture.destroy();
    expect(unsubscribe).toHaveBeenCalled();
  });
});
