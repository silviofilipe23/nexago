import { provideZonelessChangeDetection, signal, type WritableSignal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import type { OrganizerTournament } from '../data/tournament.model';
import { EventosListComponent } from './eventos-list.component';
import { torneio } from './eventos-list.capa-padrao.spec';

/** A aba Plataforma é o acesso do super admin aos torneios de todos os organizadores.
 *  Organizador comum não pode nem ver a aba.
 *
 *  `user()` devolve null de propósito: o construtor do componente sai cedo nesse caso,
 *  então o teste não toca no Firestore. */
function fakeAuth(isSuperAdmin: boolean): Partial<AuthService> {
  return {
    user: signal(null).asReadonly() as unknown as AuthService['user'],
    isSuperAdmin: signal(isSuperAdmin).asReadonly() as unknown as AuthService['isSuperAdmin'],
  };
}

async function tabsFor(isSuperAdmin: boolean): Promise<string[]> {
  TestBed.resetTestingModule();
  // O portal roda zoneless (`provideZonelessChangeDetection` no app.config) e o alvo de
  // teste não carrega zone.js — sem isso o TestBed falha com NG0908.
  await TestBed.configureTestingModule({
    imports: [EventosListComponent],
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([]),
      { provide: AuthService, useValue: fakeAuth(isSuperAdmin) },
    ],
  }).compileComponents();

  const fixture = TestBed.createComponent(EventosListComponent);
  fixture.detectChanges();
  return Array.from(fixture.nativeElement.querySelectorAll('.og-eventos-filter button')).map((b) =>
    (b as HTMLButtonElement).textContent!.trim(),
  );
}

describe('EventosListComponent — aba Plataforma', () => {
  it('não mostra a aba para organizador comum', async () => {
    expect(await tabsFor(false)).toEqual(['Todos', 'Ativos', 'Encerrados']);
  });

  it('mostra a aba para super admin, depois das abas próprias', async () => {
    expect(await tabsFor(true)).toEqual(['Todos', 'Ativos', 'Encerrados', 'Plataforma']);
  });

  it('abre em "todos" — a lista pesada da plataforma nunca carrega sozinha', async () => {
    await tabsFor(true);
    const fixture = TestBed.createComponent(EventosListComponent);
    fixture.detectChanges();
    const active = fixture.nativeElement.querySelector('.og-eventos-filter button.active') as HTMLButtonElement;
    expect(active.textContent!.trim()).toBe('Todos');
  });
});

/** Bug: na aba Plataforma o card saía sempre com "—" em Inscritos, porque `platformCards`
 *  fixava `inscritos: null`. Os sinais são alimentados direto (sem Firestore). */
describe('EventosListComponent — inscritos na aba Plataforma', () => {
  async function inscritosDoCard(counts: ReadonlyMap<string, number>): Promise<string> {
    TestBed.resetTestingModule();
    await TestBed.configureTestingModule({
      imports: [EventosListComponent],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: AuthService, useValue: fakeAuth(true) },
      ],
    }).compileComponents();

    const fixture = TestBed.createComponent(EventosListComponent);
    const inst = fixture.componentInstance as unknown as {
      tab: WritableSignal<string>;
      allTournaments: WritableSignal<OrganizerTournament[]>;
      platformInscritos: WritableSignal<ReadonlyMap<string, number>>;
    };
    inst.tab.set('plataforma');
    inst.allTournaments.set([torneio({ id: 'bolo', managerId: 'outro', capacity: 36 })]);
    inst.platformInscritos.set(counts);
    fixture.detectChanges();

    const row = Array.from(fixture.nativeElement.querySelectorAll('span')).find(
      (el) => (el as HTMLElement).textContent!.trim() === 'Inscritos',
    ) as HTMLElement | undefined;
    return row!.parentElement!.querySelector('.val')!.textContent!.trim();
  }

  it('mostra a contagem de inscritos do torneio alheio', async () => {
    expect(await inscritosDoCard(new Map([['bolo', 24]]))).toBe('24/36');
  });

  it('mostra "—" enquanto a contagem não chegou', async () => {
    expect(await inscritosDoCard(new Map())).toBe('—/36');
  });
});
