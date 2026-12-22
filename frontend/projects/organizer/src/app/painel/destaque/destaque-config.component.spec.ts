import { Component, provideZonelessChangeDetection, type WritableSignal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import type { VotingConfig, VotingPhase, VotingStandings } from '../data/tournament-voting';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgBellComponent } from '../shell/og-bell.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueConfigApi } from './destaque-config.api';
import { DestaqueConfigComponent } from './destaque-config.component';
import { friendlyVotingError } from './destaque-config.logic';
import { votingRulesText } from './voting-rules-text';

@Component({ selector: 'og-bell', template: '' })
class OgBellStub {}

interface Internals {
  tournament: WritableSignal<Pick<OrganizerTournament, 'categories' | 'qualifyLinks'> | null>;
  config: WritableSignal<VotingConfig | null | undefined>;
  standings: WritableSignal<Record<string, VotingStandings>>;
}

function category(id: string, name: string, gender: OrganizerTournamentCategory['gender']): OrganizerTournamentCategory {
  return { id, name, gender } as OrganizerTournamentCategory;
}

function standing(categoryId: string, phase: VotingPhase): VotingStandings {
  return { categoryId, phase, candidateCount: 8 } as VotingStandings;
}

const CATEGORIES = [
  category('c1', 'Iniciante Masculino', 'male'),
  category('c2', 'Iniciante Feminino', 'female'),
  category('c3', 'Misto Livre', 'mixed'),
  category('q1', 'Qualify Open', 'male'),
  category('c4', 'Open Masculino', 'male'),
];
const QUALIFY_LINKS = [{ qualifyCategoryId: 'q1', mainCategoryId: 'c4', spots: 2, directSpots: 0, promotedCount: 0, withdrawn: [], promoteAll: false }];

describe('DestaqueConfigComponent', () => {
  let fixture: ComponentFixture<DestaqueConfigComponent>;
  let el: HTMLElement;
  let save: jasmine.Spy;

  async function mount(opts: { config?: VotingConfig | null; standings?: Record<string, VotingStandings> } = {}): Promise<void> {
    save = jasmine.createSpy('save').and.resolveTo({ opened: [], cancelled: [] });
    const api = {
      save,
      watchTournament: () => () => undefined,
      watchConfig: () => () => undefined,
      watchStandings: () => () => undefined,
    };
    TestBed.configureTestingModule({
      providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: DestaqueConfigApi, useValue: api }],
    });
    TestBed.overrideComponent(OgPageHeaderComponent, { remove: { imports: [OgBellComponent] }, add: { imports: [OgBellStub] } });
    fixture = TestBed.createComponent(DestaqueConfigComponent);
    fixture.componentRef.setInput('id', 't1');
    const internals = fixture.componentInstance as unknown as Internals;
    internals.tournament.set({ categories: CATEGORIES, qualifyLinks: QUALIFY_LINKS } as never);
    internals.config.set(opts.config === undefined ? null : opts.config);
    internals.standings.set(opts.standings ?? {});
    await fixture.whenStable();
    el = fixture.nativeElement as HTMLElement;
  }

  const rowText = (): string[] => Array.from(el.querySelectorAll('tbody tr')).map((r) => r.textContent ?? '');
  const click = async (selector: string): Promise<void> => {
    (el.querySelector(selector) as HTMLElement).click();
    await fixture.whenStable();
  };
  const buttonByText = (text: string): HTMLButtonElement =>
    Array.from(el.querySelectorAll('button')).find((b) => (b.textContent ?? '').includes(text)) as HTMLButtonElement;

  it('lista só categorias que não são qualify', async () => {
    await mount();
    const rows = rowText();
    expect(rows.length).toBe(4);
    expect(rows.some((r) => r.includes('Qualify Open'))).toBeFalse();
    expect(rows.some((r) => r.includes('Open Masculino'))).toBeTrue();
  });

  it('categoria feminina mostra a dica "Melhor jogadora da competição"', async () => {
    await mount();
    const female = Array.from(el.querySelectorAll('tbody tr')).find((r) => (r.textContent ?? '').includes('Iniciante Feminino'))!;
    expect(female.textContent).toContain('Melhor jogadora da competição');
    const male = Array.from(el.querySelectorAll('tbody tr')).find((r) => (r.textContent ?? '').includes('Iniciante Masculino'))!;
    expect(male.textContent).not.toContain('Melhor jogadora');
  });

  it('categoria mista mostra o campo de nome próprio; as demais não', async () => {
    await mount();
    expect(el.querySelectorAll('input[aria-label^="Nome do prêmio em"]').length).toBe(1);
    expect(el.querySelector('input[aria-label="Nome do prêmio em Misto Livre"]')).not.toBeNull();
  });

  it('Salvar chama saveTournamentVotingConfig com o payload certo', async () => {
    await mount();
    await click('button[aria-label="Votação do destaque"]');
    await click('button[aria-label="Votação no Iniciante Masculino"]');
    const prize = el.querySelector('input[aria-label="Prêmio do Iniciante Masculino"]') as HTMLInputElement;
    prize.value = '  R$ 200,00 + Medalha ';
    prize.dispatchEvent(new Event('input'));
    const custom = el.querySelector('input[aria-label="Nome do prêmio em Misto Livre"]') as HTMLInputElement;
    custom.value = 'Craque da Areia';
    custom.dispatchEvent(new Event('input'));
    await fixture.whenStable();

    await click('button.og-save');

    expect(save).toHaveBeenCalledTimes(1);
    expect(save.calls.mostRecent().args[0]).toEqual({
      tournamentId: 't1',
      enabled: true,
      awardName: 'Melhor jogador da competição',
      categories: {
        c1: { enabled: true, prizeText: 'R$ 200,00 + Medalha', customAwardName: null },
        c2: { enabled: false, prizeText: '', customAwardName: null },
        c3: { enabled: false, prizeText: '', customAwardName: 'Craque da Areia' },
        c4: { enabled: false, prizeText: '', customAwardName: null },
      },
    });
    expect(el.textContent).toContain('Configuração salva.');
  });

  it('categoria closed/announced/cancelled aparece travada e fica fora do payload', async () => {
    await mount({
      config: {
        enabled: true,
        awardName: 'Melhor jogador da competição',
        categories: { c1: { enabled: true, prizeText: 'X', customAwardName: null }, c2: { enabled: true, prizeText: 'Y', customAwardName: null } },
      },
      standings: { c1: standing('c1', 'closed'), c2: standing('c2', 'announced'), c3: standing('c3', 'cancelled') },
    });
    for (const name of ['Iniciante Masculino', 'Iniciante Feminino', 'Misto Livre']) {
      expect(el.querySelector(`button[aria-label="Votação no ${name}"]`)?.hasAttribute('disabled')).toBeTrue();
      expect(el.querySelector(`input[aria-label="Prêmio do ${name}"]`)?.hasAttribute('disabled')).toBeTrue();
    }
    expect(rowText()[2]).toContain('Cancelada');
    await click('button.og-save');
    const categories = save.calls.mostRecent().args[0].categories;
    expect(Object.keys(categories)).toEqual(['c4']);
  });

  it('desligar categoria aberta pede confirmação antes de salvar', async () => {
    await mount({
      config: { enabled: true, awardName: 'Melhor jogador da competição', categories: { c1: { enabled: true, prizeText: '', customAwardName: null } } },
      standings: { c1: standing('c1', 'open') },
    });
    await click('button[aria-label="Votação no Iniciante Masculino"]');
    await click('button.og-save');
    expect(save).not.toHaveBeenCalled();
    expect(el.querySelector('og-confirm-dialog')?.textContent).toContain('Desligar cancela a votação');

    await click('og-confirm-dialog .og-mini-btn-danger');
    expect(save).toHaveBeenCalledTimes(1);
  });

  it('erro do servidor vira texto amigável, nunca o erro cru', async () => {
    await mount();
    save.and.rejectWith({ code: 'functions/failed-precondition', message: 'FAILED_PRECONDITION', details: { reason: 'flag_off' } });
    await click('button.og-save');
    expect(el.textContent).toContain('A votação do destaque ainda não está disponível.');
    expect(el.textContent).not.toContain('FAILED_PRECONDITION');
  });

  it('copia o texto do regulamento com o nome do prêmio', async () => {
    await mount();
    const writeText = jasmine.createSpy('writeText').and.resolveTo();
    spyOnProperty(navigator, 'clipboard', 'get').and.returnValue({ writeText } as unknown as Clipboard);
    await click('button.og-copy-rules');
    expect(writeText).toHaveBeenCalledWith(votingRulesText('Melhor jogador da competição'));
    expect(el.textContent).toContain('Texto copiado.');
  });

  it('sem permissão do navegador, avisa e mostra o texto pra copiar à mão', async () => {
    await mount();
    spyOnProperty(navigator, 'clipboard', 'get').and.returnValue({ writeText: () => Promise.reject(new Error('denied')) } as unknown as Clipboard);
    await click('button.og-copy-rules');
    expect(el.textContent).toContain('copie manualmente');
    expect((el.querySelector('textarea.og-rules-manual') as HTMLTextAreaElement).value).toBe(votingRulesText('Melhor jogador da competição'));
  });

  it('mostra o estado da votação e quantas categorias estão ativas', async () => {
    await mount();
    expect(el.querySelector('.dc-switch-card .dc-tag')?.textContent?.trim()).toBe('Desligada');
    expect(el.querySelector('.dc-count')?.textContent?.trim()).toBe('0 de 4 ativas');

    await click('button[aria-label="Votação do destaque"]');
    await click('button[aria-label="Votação no Open Masculino"]');

    expect(el.querySelector('.dc-switch-card .dc-tag')?.textContent?.trim()).toBe('Ligada');
    expect(el.querySelector('og-card.dc-switch-card')?.classList).toContain('on');
    expect(el.querySelector('.dc-count')?.textContent?.trim()).toBe('1 de 4 ativas');
  });

  it('aviso de sucesso some sozinho; o de erro fica até fechar', async () => {
    await mount();
    jasmine.clock().install();
    try {
      await click('button.og-save');
      expect(el.querySelector('.dc-toast')?.textContent).toContain('Configuração salva.');
      jasmine.clock().tick(3000);
      await fixture.whenStable();
      expect(el.querySelector('.dc-toast')).toBeNull();

      save.and.rejectWith({ code: 'functions/internal', message: 'INTERNAL' });
      await click('button.og-save');
      jasmine.clock().tick(10_000);
      await fixture.whenStable();
      expect(el.querySelector('.dc-toast.error')).not.toBeNull();

      await click('button[aria-label="Fechar aviso"]');
      expect(el.querySelector('.dc-toast')).toBeNull();
    } finally {
      jasmine.clock().uninstall();
    }
  });
});

describe('friendlyVotingError', () => {
  it('mapeia o motivo flag_off', () => {
    expect(friendlyVotingError({ code: 'failed-precondition', message: 'x', details: { reason: 'flag_off' } })).toBe('A votação do destaque ainda não está disponível.');
  });
  it('cai no genérico quando não reconhece', () => {
    expect(friendlyVotingError({ code: 'internal', message: 'INTERNAL' })).toBe('Não foi possível salvar a votação. Tente de novo em instantes.');
  });
});
