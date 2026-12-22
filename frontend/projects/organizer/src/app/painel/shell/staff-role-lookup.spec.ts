import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { AuthService } from '../../auth/auth.service';
import type { TournamentRole } from '../data/tournament.model';
import { StaffRoleLookup, type StaffRoleRepo } from './staff-role-lookup';

/** Lookup com o repositório trocado: sem Firestore, conta as leituras. */
class TestLookup extends StaffRoleLookup {
  staffReads = 0;
  ownerReads = 0;
  staffRole: TournamentRole | null = null;
  isOwner: boolean | null = false;

  protected override repo(): Promise<StaffRoleRepo> {
    return Promise.resolve({
      readMyStaffRole: () => {
        this.staffReads += 1;
        return Promise.resolve(this.staffRole);
      },
      readIsTournamentOwner: () => {
        this.ownerReads += 1;
        return Promise.resolve(this.isOwner);
      },
    });
  }
}

function lookup(): TestLookup {
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      { provide: AuthService, useValue: { user: () => ({ uid: 'u1' }) } },
      { provide: StaffRoleLookup, useClass: TestLookup },
    ],
  });
  return TestBed.inject(StaffRoleLookup) as TestLookup;
}

describe('StaffRoleLookup.effectiveRoleIn', () => {
  it('dono que também tem doc de equipe (media/eventAdmin) continua dono', async () => {
    for (const staff of ['media', 'eventAdmin'] as const) {
      TestBed.resetTestingModule();
      const l = lookup();
      l.isOwner = true;
      l.staffRole = staff;
      expect(await l.effectiveRoleIn('t1')).toBe('owner');
    }
  });

  it('não é dono: vale o papel de equipe', async () => {
    const l = lookup();
    l.isOwner = false;
    l.staffRole = 'manager';
    expect(await l.effectiveRoleIn('t1')).toBe('manager');
  });

  it('nem dono nem equipe: null', async () => {
    const l = lookup();
    expect(await l.effectiveRoleIn('t1')).toBeNull();
  });

  it('falha ao ler o torneio: cai no papel de equipe e não cacheia o dono', async () => {
    const l = lookup();
    l.isOwner = null;
    l.staffRole = 'media';
    expect(await l.effectiveRoleIn('t1')).toBe('media');
    l.isOwner = true;
    expect(await l.effectiveRoleIn('t1')).toBe('owner');
  });

  it('dono fica em cache na sessão', async () => {
    const l = lookup();
    l.isOwner = true;
    await l.effectiveRoleIn('t1');
    await l.effectiveRoleIn('t1');
    expect(l.ownerReads).toBe(1);
  });
});
