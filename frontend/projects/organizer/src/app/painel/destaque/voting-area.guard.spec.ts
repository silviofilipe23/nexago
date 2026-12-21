import { Component, provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter, Router } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import type { TournamentRole } from '../data/tournament.model';
import { StaffRoleLookup } from '../shell/staff-role-lookup';
import { VotingMenuService } from '../shell/voting-menu.service';
import { votingAreaGuard } from './voting-area.guard';

@Component({ template: '' })
class VazioComponent {}

class FakeLookup {
  constructor(private readonly role: TournamentRole | null) {}
  roleIn(): Promise<TournamentRole | null> {
    return Promise.resolve(this.role);
  }
}

async function navegar(role: TournamentRole | null, flag: boolean) {
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      provideRouter([
        {
          path: 'painel/eventos/:id',
          children: [
            { path: '', component: VazioComponent },
            { path: 'destaque', canActivate: [votingAreaGuard], component: VazioComponent },
          ],
        },
      ]),
      { provide: StaffRoleLookup, useValue: new FakeLookup(role) },
      { provide: VotingMenuService, useValue: { isEnabled: () => Promise.resolve(flag) } },
    ],
  });
  const harness = await RouterTestingHarness.create();
  await harness.navigateByUrl('/painel/eventos/t1/destaque');
  return TestBed.inject(Router).url;
}

describe('votingAreaGuard', () => {
  it('dono com a flag ligada entra', async () => {
    expect(await navegar('owner', true)).toBe('/painel/eventos/t1/destaque');
  });
  it('gestor com a flag ligada entra', async () => {
    expect(await navegar('manager', true)).toBe('/painel/eventos/t1/destaque');
  });
  it('administrador do evento volta pra visão geral', async () => {
    expect(await navegar('eventAdmin', true)).toBe('/painel/eventos/t1');
  });
  it('mídia volta pra visão geral', async () => {
    expect(await navegar('media', true)).toBe('/painel/eventos/t1');
  });
  it('flag desligada: nem o dono entra', async () => {
    expect(await navegar('owner', false)).toBe('/painel/eventos/t1');
  });
});
