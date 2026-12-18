import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import type { OrganizerTournament } from '../data/tournament.model';
import { EventosListComponent } from './eventos-list.component';
import { torneio } from './eventos-list.capa-padrao.spec';

/** `user()` nulo faz o construtor sair cedo: a lista é alimentada direto pelos signals. */
function fakeAuth(): Partial<AuthService> {
  return {
    user: signal(null).asReadonly() as unknown as AuthService['user'],
    isSuperAdmin: signal(false).asReadonly() as unknown as AuthService['isSuperAdmin'],
  };
}

interface Internals {
  tournaments: WritableSignal<OrganizerTournament[]>;
  inscritosPorTorneio: WritableSignal<Map<string, number>>;
  query: WritableSignal<string>;
}

async function montar(): Promise<{ fixture: ComponentFixture<EventosListComponent>; inst: Internals }> {
  TestBed.resetTestingModule();
  await TestBed.configureTestingModule({
    imports: [EventosListComponent],
    providers: [provideZonelessChangeDetection(), provideRouter([]), { provide: AuthService, useValue: fakeAuth() }],
  }).compileComponents();
  const fixture = TestBed.createComponent(EventosListComponent);
  const inst = fixture.componentInstance as unknown as Internals;
  inst.tournaments.set([
    torneio({ id: 'a', name: 'Goiânia Open', status: 'concluido' }),
    torneio({ id: 'b', name: 'Qualify seed', status: 'inscricoes' }),
  ]);
  inst.inscritosPorTorneio.set(new Map([['a', 46], ['b', 16]]));
  return { fixture, inst };
}

function nomes(fixture: ComponentFixture<EventosListComponent>): string[] {
  return Array.from(fixture.nativeElement.querySelectorAll('.og-evento-card-name')).map((el) =>
    (el as HTMLElement).textContent!.trim(),
  );
}

function texto(fixture: ComponentFixture<EventosListComponent>, sel: string): string {
  return (fixture.nativeElement.querySelector(sel) as HTMLElement | null)?.textContent?.trim() ?? '';
}

describe('EventosListComponent — busca e resumo', () => {
  it('filtra os cartões pelo nome, sem acento, e atualiza a contagem', async () => {
    const { fixture, inst } = await montar();
    inst.query.set('goiania');
    fixture.detectChanges();
    expect(nomes(fixture)).toEqual(['Goiânia Open']);
    expect(texto(fixture, '.og-eventos-count')).toBe('1 EVENTO');
  });

  it('busca sem resultado mostra o estado vazio de filtro, não o de "crie seu primeiro"', async () => {
    const { fixture, inst } = await montar();
    inst.query.set('inexistente');
    fixture.detectChanges();
    expect(nomes(fixture)).toEqual([]);
    expect(texto(fixture, '.og-eventos-empty-title')).toBe('Nenhum evento encontrado');
  });

  it('o total arrecadado traz quantos eventos e inscritos a aba tem', async () => {
    const { fixture } = await montar();
    fixture.detectChanges();
    const hints = Array.from(fixture.nativeElement.querySelectorAll('.og-eventos-kpi-hint')).map((el) =>
      (el as HTMLElement).textContent!.trim(),
    );
    expect(hints).toContain('2 eventos · 62 inscritos');
  });

  it('destaca só o evento com inscrições abertas', async () => {
    const { fixture } = await montar();
    fixture.detectChanges();
    const destacados = Array.from(fixture.nativeElement.querySelectorAll('.og-evento-card.highlight')).map((el) =>
      (el as HTMLElement).querySelector('.og-evento-card-name')!.textContent!.trim(),
    );
    expect(destacados).toEqual(['Qualify seed']);
  });
});
