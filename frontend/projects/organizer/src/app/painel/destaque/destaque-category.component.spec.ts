import { Component, provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { VotingStandings, VotingTally } from '../data/tournament-voting';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgBellComponent } from '../shell/og-bell.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueApi } from './destaque.api';
import { DestaqueCategoryComponent } from './destaque-category.component';
import { standingFixture, tallyFixture, tallyRow } from './destaque-fixtures';

@Component({ selector: 'og-bell', template: '' })
class OgBellStub {}

interface Internals {
  tournament: WritableSignal<Pick<OrganizerTournament, 'name' | 'startAt' | 'categories'> | null>;
  standing: WritableSignal<VotingStandings | null | undefined>;
  tallies: WritableSignal<Record<string, VotingTally>>;
}

// 2026-12-20 21:50 UTC = 18:50 em São Paulo.
const ANNOUNCED_MS = Date.UTC(2026, 11, 20, 21, 50);
const CLOSED_MS = Date.UTC(2026, 11, 20, 21, 42);

const CATEGORY = { id: 'c3', name: 'Intermediário Feminino', gender: 'female' } as OrganizerTournamentCategory;

function closedTally(extra: Partial<VotingTally> = {}): VotingTally {
  return tallyFixture({
    rows: [
      tallyRow('h', 'Helena Prates', 52, 36, 3, 'dupla com Bia Rocha'),
      tallyRow('l', 'Lívia Antunes', 41, 29, 1),
      tallyRow('s', 'Sofia Camargo', 22, 15, 2),
    ],
    totalPoints: 143,
    athleteVoters: 21,
    athleteTotal: 24,
    publicVoters: 80,
    winnerUids: ['h'],
    closedBy: 'final',
    closedAtMs: CLOSED_MS,
    ...extra,
  });
}

describe('DestaqueCategoryComponent (O3)', () => {
  let fixture: ComponentFixture<DestaqueCategoryComponent>;
  let el: HTMLElement;
  let announce: jasmine.Spy;

  async function mount(standing: VotingStandings | null, tally: VotingTally | null): Promise<void> {
    announce = jasmine.createSpy('announce').and.resolveTo();
    const api = {
      announce,
      watchTournament: () => () => undefined,
      watchStanding: () => () => undefined,
      watchTallies: () => () => undefined,
    };
    TestBed.configureTestingModule({
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: DestaqueApi, useValue: api }],
    });
    TestBed.overrideComponent(OgPageHeaderComponent, { remove: { imports: [OgBellComponent] }, add: { imports: [OgBellStub] } });
    fixture = TestBed.createComponent(DestaqueCategoryComponent);
    fixture.componentRef.setInput('id', 't1');
    fixture.componentRef.setInput('categoryId', 'c3');
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set({ name: 'Copa Areia Dourada', startAt: new Date(ANNOUNCED_MS), categories: [CATEGORY] });
    internals.standing.set(standing);
    internals.tallies.set(tally ? { c3: tally } : {});
    await fixture.whenStable();
    el = fixture.nativeElement as HTMLElement;
  }

  const buttonByText = (text: string): HTMLButtonElement | undefined =>
    Array.from(el.querySelectorAll('button')).find((b) => (b.textContent ?? '').trim() === text);

  it('encerrada: mostra a vencedora e "Marcar como anunciado" pede confirmação e chama a callable', async () => {
    await mount(standingFixture('c3', 'closed', { awardLabel: 'Melhor jogadora da competição' }), closedTally());
    expect(el.textContent).toContain('Helena Prates');
    expect(el.textContent).toContain('Intermediário Feminino · dupla com Bia Rocha');
    expect(el.textContent).toContain('Resultado ainda não é público');
    expect(el.textContent).toContain('Fechou às 18:42, quando o placar da final foi lançado');
    expect(el.querySelector('og-confirm-dialog')).toBeNull();

    buttonByText('Marcar como anunciado')!.click();
    await fixture.whenStable();
    expect(announce).not.toHaveBeenCalled();
    expect(el.querySelector('og-confirm-dialog')).not.toBeNull();

    (el.querySelector('og-confirm-dialog .og-mini-btn-primary') as HTMLButtonElement).click();
    await fixture.whenStable();
    expect(announce).toHaveBeenCalledOnceWith('t1', 'c3');
    expect(el.querySelector('og-confirm-dialog')).toBeNull();
  });

  it('erro ao anunciar vira texto amigável, nunca o cru', async () => {
    await mount(standingFixture('c3', 'closed'), closedTally());
    announce.and.rejectWith({ code: 'functions/failed-precondition', message: 'FAILED_PRECONDITION', details: { reason: 'not_closed' } });
    buttonByText('Marcar como anunciado')!.click();
    await fixture.whenStable();
    (el.querySelector('og-confirm-dialog .og-mini-btn-primary') as HTMLButtonElement).click();
    await fixture.whenStable();
    expect(el.textContent).toContain('A votação desta categoria ainda não fechou.');
    expect(el.textContent).not.toContain('FAILED_PRECONDITION');
  });

  it('anunciada: "Anunciado às HH:mm" e sem o botão de anunciar', async () => {
    await mount(standingFixture('c3', 'announced', { announcedAtMs: ANNOUNCED_MS }), closedTally());
    expect(el.textContent).toContain('Anunciado às 18:50');
    expect(buttonByText('Marcar como anunciado')).toBeUndefined();
    expect(buttonByText('Baixar card do destaque')).toBeDefined();
  });

  it('prêmio dividido lista os dois nomes e o selo', async () => {
    await mount(
      standingFixture('c3', 'closed'),
      closedTally({ winnerUids: ['h', 'l'], sharedPrize: true }),
    );
    const hero = el.querySelector('.ct-hero')!;
    expect(hero.textContent).toContain('Helena Prates');
    expect(hero.textContent).toContain('Lívia Antunes');
    expect(hero.textContent).toContain('Prêmio dividido');
  });

  it('encerrada sem votos: avisa no destaque, esconde o card e mantém "Marcar como anunciado"', async () => {
    await mount(standingFixture('c3', 'closed'), closedTally({ rows: [tallyRow('h', 'Helena Prates', 0, 0)], winnerUids: [], totalPoints: 0 }));
    expect(el.querySelector('.ct-hero')!.textContent).toContain('Ninguém votou nesta categoria');
    expect(buttonByText('Baixar card do destaque')).toBeUndefined();
    expect(el.querySelector('.ct-formats')).toBeNull();
    expect(buttonByText('Marcar como anunciado')).toBeDefined();
  });

  it('anunciada sem votos: avisa e não oferece o card', async () => {
    await mount(standingFixture('c3', 'announced', { announcedAtMs: ANNOUNCED_MS }), null);
    expect(el.querySelector('.ct-hero')!.textContent).toContain('Ninguém votou nesta categoria');
    expect(buttonByText('Baixar card do destaque')).toBeUndefined();
  });

  it('cabeçalho traz categoria e prêmio; ranking mostra o total de votos e a apuração final', async () => {
    await mount(standingFixture('c3', 'closed', { awardLabel: 'Melhor jogadora da competição' }), closedTally());
    expect(el.querySelector('og-page-header')!.textContent).toContain('Intermediário Feminino · Melhor jogadora da competição');
    expect(el.querySelector('.ct-rank-head')!.textContent).toContain('Apuração final');
    expect(el.querySelector('.ct-count')!.textContent!.trim()).toBe('101 votos');
  });

  it('encerrada sem nenhum voto: o ranking explica que nada foi registrado', async () => {
    await mount(standingFixture('c3', 'closed'), closedTally({ rows: [], winnerUids: [], totalPoints: 0, athleteVoters: 0, publicVoters: 0 }));
    expect(el.querySelector('.ct-empty')!.textContent).toContain('Nenhum voto foi registrado antes do encerramento da votação.');
    expect(el.querySelector('.ct-count')!.textContent!.trim()).toBe('0 votos');
  });

  it('ainda aberta: parcial ao vivo, sem anunciar', async () => {
    await mount(standingFixture('c3', 'final_stretch'), closedTally({ winnerUids: [], closedBy: null, closedAtMs: null }));
    expect(el.textContent).toContain('PLACAR ESCONDIDO');
    expect(el.textContent).toContain('Helena Prates');
    expect(el.textContent).toContain('36%');
    expect(buttonByText('Marcar como anunciado')).toBeUndefined();
  });
});
