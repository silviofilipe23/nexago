import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { VOTING_API, type VotingApi } from './data/voting-api';
import { VotacaoChamadaComponent } from './votacao-chamada.component';
import { votingStandingsFromRaw, type VotingStandings } from './voting.logic';

const TID = 't1';

function standings(categoryId: string, phase: string): VotingStandings {
  return votingStandingsFromRaw({
    tournamentId: TID,
    categoryId,
    phase,
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidates: [],
  })!;
}

describe('VotacaoChamadaComponent', () => {
  let fixture: ComponentFixture<VotacaoChamadaComponent>;
  let next: ((byCat: Record<string, VotingStandings>) => void) | null;
  let onError: ((e: unknown) => void) | undefined;
  let unsubscribe: jasmine.Spy;

  async function settle(): Promise<void> {
    await fixture.whenStable();
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  }

  async function render(byCat: Record<string, VotingStandings> | 'none', api: 'ok' | 'null' = 'ok'): Promise<HTMLElement> {
    const fake: Partial<VotingApi> = {
      watchStandings: (_tid, cb, err) => {
        next = cb;
        onError = err;
        return Promise.resolve(unsubscribe);
      },
    };
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: VOTING_API, useValue: api === 'ok' ? fake : null },
      ],
    });
    fixture = TestBed.createComponent(VotacaoChamadaComponent);
    fixture.componentRef.setInput('tournamentId', TID);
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
    unsubscribe = jasmine.createSpy('unsubscribe');
  });

  afterEach(() => TestBed.resetTestingModule());

  it('sem votação (nenhuma categoria): oculta', async () => {
    const host = await render({});
    expect(host.querySelector('a')).toBeNull();
    expect(text(host)).toBe('');
  });

  it('só categorias em breve/canceladas: oculta', async () => {
    const host = await render({ c1: standings('c1', 'waiting'), c2: standings('c2', 'cancelled'), c3: standings('c3', 'closed') });
    expect(text(host)).toBe('');
  });

  it('com categoria aberta: card "Votação aberta" que leva a /votacao/:tid', async () => {
    const host = await render({ c1: standings('c1', 'open'), c2: standings('c2', 'waiting') });
    expect(text(host)).toContain('Votação aberta');
    expect(text(host)).toContain('Melhor jogador da competição');
    const link = host.querySelector<HTMLAnchorElement>('a')!;
    expect(link.getAttribute('href')).toBe(`/votacao/${TID}`);
    expect(link.textContent).toContain('Votar agora');
  });

  it('reta final também chama para votar', async () => {
    const host = await render({ c1: standings('c1', 'final_stretch') });
    expect(host.querySelector('a')!.textContent).toContain('Votar agora');
  });

  it('só resultado anunciado: card com "Ver resultado"', async () => {
    const host = await render({ c1: standings('c1', 'announced') });
    const link = host.querySelector<HTMLAnchorElement>('a')!;
    expect(link.getAttribute('href')).toBe(`/votacao/${TID}`);
    expect(link.textContent).toContain('Ver resultado');
    expect(text(host)).not.toContain('Votar agora');
  });

  it('erro do listener: oculta, sem barulho', async () => {
    const host = await render('none');
    onError?.({ code: 'permission-denied' });
    await settle();
    expect(text(host)).toBe('');
  });

  it('sem Firebase configurado: oculta', async () => {
    const host = await render('none', 'null');
    expect(text(host)).toBe('');
  });

  it('desliga o listener ao destruir a tela', async () => {
    await render({ c1: standings('c1', 'open') });
    fixture.destroy();
    expect(unsubscribe).toHaveBeenCalled();
  });
});
