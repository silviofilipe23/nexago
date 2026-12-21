import { Injectable, effect, inject, signal } from '@angular/core';
import { AuthService } from '../../auth/auth.service';

/** Item "Destaque" do menu: aceso só com `appConfig/tournamentVoting.enabled`, lido uma vez por
 *  uid. A flag só segura a entrada; o papel (dono/gestor) é checado à parte. Falha de leitura =
 *  apagado (`loadVotingFlag` já devolve `false`). O Firestore entra por import dinâmico porque a
 *  guarda da rota mora em `app.routes.ts` (bundle inicial) e usa `isEnabled()`. */
@Injectable({ providedIn: 'root' })
export class VotingMenuService {
  private readonly auth = inject(AuthService);

  readonly enabled = signal(false);
  private loadedUid: string | null = null;

  constructor() {
    effect(() => {
      const uid = this.auth.user()?.uid ?? null;
      if (uid === this.loadedUid) return;
      this.loadedUid = uid;
      this.enabled.set(false);
      if (!uid) return;
      void this.isEnabled().then((on) => {
        if (uid === this.loadedUid) this.enabled.set(on);
      });
    });
  }

  /** Lê a flag ao vivo (a guarda não confia no cache do menu). */
  async isEnabled(): Promise<boolean> {
    const { loadVotingFlag } = await import('../data/tournament-voting-repository');
    return loadVotingFlag();
  }
}
