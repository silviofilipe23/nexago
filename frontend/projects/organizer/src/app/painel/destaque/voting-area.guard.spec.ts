import { Component, provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter, Router } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import type { TournamentRole } from '../data/tournament.model';
import { StaffRoleLookup } from '../shell/staff-role-lookup';
import { VotingMenuService } from '../shell/voting-menu.service';
import { canUseVotingArea } from '../data/media-access';
import { votingAreaGuard } from './voting-area.guard';

@Component({ template: '' })
class VazioComponent {}

/** Espelha o contrato REAL: `roleIn` só devolve papel de equipe (nunca 'owner'); o dono vem de
 *  `effectiveRoleIn`, que olha o `managerId` do torneio PRIMEIRO (dono com doc de equipe segue dono). */
class FakeLookup {
  constructor(
    private readonly staffRole: TournamentRole | null,
    private readonly managerId: string,
  ) {}
  roleIn(): Promise<TournamentRole | null> {
    return Promise.resolve(this.staffRole);
  }
  effectiveRoleIn(): Promise<TournamentRole | null> {
    return Promise.resolve(this.managerId === 'u1' ? 'owner' : this.staffRole);
  }
}

async function navegar(staffRole: TournamentRole | null, flag: boolean, managerId = 'outro') {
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
      { provide: StaffRoleLookup, useValue: new FakeLookup(staffRole, managerId) },
      { provide: VotingMenuService, useValue: { isEnabled: () => Promise.resolve(flag) } },
    ],
  });
  const harness = await RouterTestingHarness.create();
  await harness.navigateByUrl('/painel/eventos/t1/destaque');
  return TestBed.inject(Router).url;
}

describe('votingAreaGuard', () => {
  it('dono SEM doc de equipe (managerId == uid) entra', async () => {
    expect(await navegar(null, true, 'u1')).toBe('/painel/eventos/t1/destaque');
  });
  it('dono que também tem doc de equipe como mídia entra (dono vence o papel de equipe)', async () => {
    expect(await navegar('media', true, 'u1')).toBe('/painel/eventos/t1/destaque');
  });
  it('sem doc de equipe e managerId de outro: volta pra visão geral', async () => {
    expect(await navegar(null, true, 'outro')).toBe('/painel/eventos/t1');
  });
  it('menu e guarda concordam no caso do dono (papel efetivo = o que o contexto resolve)', async () => {
    const lookup = new FakeLookup(null, 'u1');
    expect(canUseVotingArea(await lookup.effectiveRoleIn())).toBeTrue();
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
    expect(await navegar(null, false, 'u1')).toBe('/painel/eventos/t1');
  });
});
