import { inject, Injectable } from '@angular/core';
import { AuthService } from '../../auth/auth.service';
import type { TournamentRole } from '../data/tournament.model';

/** Leituras do repositório que o lookup usa (import dinâmico; trocável nos testes). */
export interface StaffRoleRepo {
  readMyStaffRole(uid: string, tournamentId: string): Promise<TournamentRole | null>;
  readIsTournamentOwner(uid: string, tournamentId: string): Promise<boolean | null>;
}

/** Papel de quem está logado num torneio, para o guard da mídia. Fica num serviço próprio
 *  (e não no contexto do chaveamento) por dois motivos:
 *  - o contexto, ao carregar, auto-seleciona o 1º torneio e baixa todas as partidas dele —
 *    disparado de um guard, isso corria com a seleção do torneio da rota;
 *  - o guard mora em `app.routes.ts` (bundle inicial): o Firestore entra por import dinâmico.
 *  Resultado positivo fica em cache na sessão; falha não (tenta de novo na próxima navegação). */
@Injectable({ providedIn: 'root' })
export class StaffRoleLookup {

  private readonly auth = inject(AuthService);
  private readonly ownerCache = new Map<string, boolean>();
  private readonly cache = new Map<string, TournamentRole | null>();

  /** O Firestore entra por import dinâmico (o guard mora no bundle inicial). */
  protected repo(): Promise<StaffRoleRepo> {
    return import('../data/staff-role-repository');
  }

  async roleIn(tournamentId: string): Promise<TournamentRole | null> {
    const uid = this.auth.user()?.uid;
    if (!uid || !tournamentId) return null;
    const key = `${uid}/${tournamentId}`;
    if (this.cache.has(key)) return this.cache.get(key)!;
    const role = await (await this.repo()).readMyStaffRole(uid, tournamentId);
    this.cache.set(key, role);
    return role;
  }

  /** Papel efetivo, dono primeiro (`managerId == uid` → 'owner'), como `listMyTournaments`
   *  resolve o `myRole` do menu: o dono que também tem doc de equipe (media/eventAdmin) não perde
   *  a área do dono. Sem ser dono, vale o papel de equipe. Falha ao ler o torneio = segue com o
   *  papel de equipe (não cacheia o dono). */
  async effectiveRoleIn(tournamentId: string): Promise<TournamentRole | null> {
    const uid = this.auth.user()?.uid;
    if (!uid || !tournamentId) return null;
    if ((await this.ownsTournament(uid, tournamentId)) === true) return 'owner';
    return this.roleIn(tournamentId);
  }

  private async ownsTournament(uid: string, tournamentId: string): Promise<boolean | null> {
    const key = `${uid}/${tournamentId}`;
    if (this.ownerCache.has(key)) return this.ownerCache.get(key)!;
    const isOwner = await (await this.repo()).readIsTournamentOwner(uid, tournamentId);
    if (isOwner !== null) this.ownerCache.set(key, isOwner);
    return isOwner;
  }
}
