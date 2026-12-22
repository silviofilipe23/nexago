import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter, Router } from '@angular/router';
import { ChaveamentoContextService } from '../chaveamento/chaveamento-context.service';
import type { TournamentInscription } from '../data/inscriptions-repository';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { PersonPhotoService } from '../ui/person-photo.service';
import { KobGruposEditorComponent } from './kob-grupos-editor.component';

type GenerateCall = jasmine.Spy<(params: Record<string, unknown>) => Promise<unknown>>;

const NAMES = ['Ana Lima', 'Bia Costa', 'Carla Dias', 'Duda Reis', 'Eva Melo', 'Fernanda Sá', 'Gabi Nunes', 'Helena Paz', 'Ilana Cruz', 'Júlia Rocha', 'Karen Luz', 'Lara Pires', 'Marina Reis'];

function paid(count: number): TournamentInscription[] {
  return NAMES.slice(0, count).map(
    (name, i) =>
      ({ id: `i${i + 1}`, teamId: `t${i + 1}`, teamName: name, participants: [{ uid: `u${i + 1}`, name, photoUrl: null }] }) as unknown as TournamentInscription,
  );
}

function category(over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return {
    id: 'c1',
    name: 'Rainha da Praia',
    gender: 'female',
    bracketFormat: 'king_of_beach',
    bestOf: 'singleSet',
    kobConfig: { groupCount: 3, groupSize: 4, qualifiers: 4, pointsPerWin: 3 },
    ...over,
  } as OrganizerTournamentCategory;
}

describe('KobGruposEditorComponent', () => {
  let fixture: ComponentFixture<KobGruposEditorComponent>;
  let generate: GenerateCall;
  let navigate: jasmine.Spy;
  let ctx: jasmine.SpyObj<Pick<ChaveamentoContextService, 'selectTournament' | 'selectCategory' | 'reloadTournaments' | 'reloadMatches'>>;

  async function render(count = 13, over: Partial<OrganizerTournamentCategory> = {}): Promise<void> {
    ctx = jasmine.createSpyObj('ctx', ['selectTournament', 'selectCategory', 'reloadTournaments', 'reloadMatches']);
    ctx.reloadTournaments.and.resolveTo();
    ctx.reloadMatches.and.resolveTo();
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: ChaveamentoContextService, useValue: ctx },
        { provide: PersonPhotoService, useValue: { open: () => undefined } },
      ],
    });
    navigate = spyOn(TestBed.inject(Router), 'navigate').and.resolveTo(true);
    fixture = TestBed.createComponent(KobGruposEditorComponent);
    fixture.componentRef.setInput('tournament', { id: 'tour1' } as OrganizerTournament);
    fixture.componentRef.setInput('category', category(over));
    fixture.componentRef.setInput('inscriptions', paid(count));
    generate = jasmine.createSpy('generate').and.resolveTo({ matchCount: 15 }) as unknown as GenerateCall;
    (fixture.componentInstance as unknown as { generateCall: GenerateCall }).generateCall = generate;
    await fixture.whenStable();
  }

  const host = (): HTMLElement => fixture.nativeElement as HTMLElement;
  const text = (): string => host().textContent!.replace(/\s+/g, ' ');
  function button(label: string): HTMLButtonElement {
    const found = [...host().querySelectorAll('button')].find(
      (b) => b.getAttribute('aria-label') === label || b.textContent!.replace(/\s+/g, ' ').trim() === label,
    );
    if (!found) throw new Error(`botão não encontrado: ${label}`);
    return found;
  }
  async function click(label: string): Promise<void> {
    button(label).click();
    await fixture.whenStable();
  }
  const groupNames = (id: string): string[] =>
    [...host().querySelectorAll(`[aria-label="Grupo ${id}"] .og-kgc-name`)].map((el) => el.textContent!.trim());
  const publishButton = (): HTMLButtonElement => host().querySelector<HTMLButtonElement>('og-kob-publicar-card button')!;
  const refusal = (reason: string, message = 'x') => ({ code: 'functions/failed-precondition', message, details: { reason } });

  it('propõe a serpentina com os pagos e explica a diferença para o planejado', async () => {
    await render();
    expect(groupNames('A')).toEqual(['Ana Lima', 'Fernanda Sá', 'Gabi Nunes', 'Lara Pires', 'Marina Reis']);
    expect(text()).toContain('13 atletas pagas · set único até 21 · 3 pontos por vitória');
    expect(text()).toContain('Pagaram 13 atletas. O planejado eram 12.');
    expect(text()).toContain('Divisão: 5 · 4 · 4');
    expect(text()).toContain('Passam as três 1ªs e a melhor 2ª');
    expect(host().querySelector('.og-kpc-total strong')!.textContent).toBe('15');
    expect(publishButton().disabled).toBeFalse();
  });

  it('sem diferença para o planejado não há aviso', async () => {
    await render(12);
    expect(host().querySelector('.og-kge-notice')).toBeNull();
  });

  it('concorda com a categoria masculina', async () => {
    await render(13, { gender: 'male' });
    expect(text()).toContain('13 atletas pagos');
    expect(text()).toContain('Toque em um atleta');
    expect(text()).toContain('Ninguém repete parceiro.');
  });

  it('tocar e mover muda de grupo, leva o foco junto e bloqueia grupo fora de 4 a 8', async () => {
    await render();
    await click('Helena Paz, posição 8 na semeadura');
    expect(button('Helena Paz, posição 8 na semeadura').getAttribute('aria-pressed')).toBe('true');
    expect(host().querySelector('[aria-label="Grupo B"] .og-kgc-drop')).toBeNull();

    await click('Mover Helena para o Grupo A');

    expect(groupNames('A').at(-1)).toBe('Helena Paz');
    expect(document.activeElement?.getAttribute('data-athlete')).toBe('t8');
    expect(host().querySelector('[role="alert"]')!.textContent).toContain('O Grupo B está com 3 atletas');
    expect(publishButton().disabled).toBeTrue();

    await click('Refazer a serpentina');
    expect(groupNames('B')).toContain('Helena Paz');
    expect(publishButton().disabled).toBeFalse();
  });

  it('quantidade de grupos que não fecha explica e bloqueia', async () => {
    await render();
    expect(button('Mais grupos').disabled).toBeTrue();
    await click('Menos grupos');
    expect(text()).toContain('Divisão: 7 · 6');
    await click('Menos grupos');
    expect(text()).toContain('13 atletas em 1 grupo não fecha');
    expect(publishButton().disabled).toBeTrue();
    expect(button('Menos grupos').disabled).toBeTrue();
  });

  it('publica as fases escolhidas e os placares planejados', async () => {
    const finalScoring = { bestOf: 3, setTarget: 21, decidingSetTarget: 15 };
    await render(13, { kobConfig: { groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3, finalScoring } });
    await click('Adicionar fase');
    publishButton().click();
    await fixture.whenStable();
    expect(generate.calls.mostRecent().args[0]['bracketConfig']).toEqual({
      groupCount: 3, groupSize: 5, qualifiers: 5, pointsPerWin: 3, finalScoring,
      stages: [{ groupCount: 1, qualifiers: 4 }, { groupCount: 1, qualifiers: 2 }],
    });
  });

  it('publica os grupos montados e vai para o Chaveamento', async () => {
    await render();
    await click('Mais classificados para a segunda fase');
    await click('Mais classificados para a segunda fase');
    publishButton().click();
    await fixture.whenStable();

    const params = generate.calls.mostRecent().args[0];
    expect(params).toEqual(
      jasmine.objectContaining({
        tournamentId: 'tour1',
        categoryId: 'c1',
        format: 'king_of_beach',
        seeds: paid(13).map((i) => i.teamId),
        bracketConfig: { groupCount: 3, groupSize: 5, qualifiers: 6, pointsPerWin: 3 },
        force: false,
      }),
    );
    expect((params['groupsPreview'] as { id: string }[]).map((g) => g.id)).toEqual(['A', 'B', 'C']);
    expect(navigate).toHaveBeenCalledWith(['/painel/eventos', 'tour1', 'categorias', 'c1', 'chave']);
  });

  it('falha ao recarregar depois de publicar não vira erro de publicação', async () => {
    await render();
    spyOn(console, 'warn');
    ctx.reloadMatches.and.rejectWith(new Error('rede'));
    publishButton().click();
    await fixture.whenStable();
    expect(host().querySelector('[role="alert"]')).toBeNull();
    expect(navigate).toHaveBeenCalled();
  });

  it('recusa do servidor vira mensagem clara e não navega', async () => {
    await render();
    generate.and.rejectWith(refusal('kob_invalid_layout'));
    publishButton().click();
    await fixture.whenStable();
    expect(host().querySelector('[role="alert"]')!.textContent).toContain('não fecham com as inscrições pagas de agora');
    expect(navigate).not.toHaveBeenCalled();
    expect(publishButton().disabled).toBeFalse();
  });

  it('enquanto publica, trava os controles e mostra o progresso', async () => {
    await render();
    generate.and.returnValue(new Promise(() => undefined));
    publishButton().click();
    await fixture.whenStable();
    expect(publishButton().disabled).toBeTrue();
    expect(publishButton().textContent).toContain('Publicando');
    expect(button('Refazer a serpentina').disabled).toBeTrue();
    expect(button('Cancelar').disabled).toBeTrue();
  });

  it('com grupos publicados confirma antes; com jogo iniciado confirma de novo e só então força', async () => {
    await render(13, { bracketStatus: 'published' } as Partial<OrganizerTournamentCategory>);
    publishButton().click();
    await fixture.whenStable();
    expect(generate).not.toHaveBeenCalled();
    expect(text()).toContain('Refazer os grupos e jogos?');

    generate.and.rejectWith(refusal('bracket_has_results', 'Regerar vai apagar 3 resultados.'));
    await click('Refazer grupos');
    expect(generate.calls.mostRecent().args[0]['force']).toBeFalse();
    expect(text()).toContain('Regerar vai apagar 3 resultados.');

    generate.and.resolveTo({ matchCount: 15 });
    await click('Refazer e apagar');
    expect(generate.calls.mostRecent().args[0]['force']).toBeTrue();
    expect(navigate).toHaveBeenCalled();
  });

  it('menos de 4 pagos: explica e não mostra o botão', async () => {
    await render(3);
    expect(text()).toContain('Faltam atletas para montar os grupos');
    expect(text()).toContain('Por enquanto: 3 atletas pagas.');
    expect(host().querySelector('og-kob-publicar-card')).toBeNull();
  });

  it('a prévia troca de grupo e some quando o grupo não fecha', async () => {
    await render();
    expect(host().querySelectorAll('og-kob-rodadas-previa li').length).toBe(5);
    await click('Grupo B');
    expect(host().querySelectorAll('og-kob-rodadas-previa li').length).toBe(3);
    await click('Helena Paz, posição 8 na semeadura');
    await click('Mover Helena para o Grupo C');
    expect(host().querySelectorAll('og-kob-rodadas-previa li').length).toBe(0);
    expect(text()).toContain('O rodízio aparece quando o grupo tiver de 4 a 8 atletas.');
  });

  it('nenhum texto nem nome acessível mostra o nome interno do formato', async () => {
    await render();
    const labels = [...host().querySelectorAll('[aria-label]')].map((el) => el.getAttribute('aria-label')!);
    expect(`${text()} ${labels.join(' ')}`).not.toMatch(/\bkob\b|king_of_beach|—/i);
  });
});
