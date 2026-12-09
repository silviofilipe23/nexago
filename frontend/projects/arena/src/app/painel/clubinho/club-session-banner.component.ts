import { ChangeDetectionStrategy, Component, input, output, signal } from '@angular/core';
import { arenaFunctions } from '../data/functions';
import type { ArenaClubSession } from './club.model';
import { reopenClubSession } from './clubs-repository';

/** Faixa de sessão cancelada (com Reativar / Cadastrar outra no mesmo horário) e de sessão que
 *  reativou uma cancelada. Reativar abre outra sessão no mesmo dia/horário com a config da
 *  cancelada: os estornos já feitos ficam, e quem estava na lista é avisado para entrar de novo. */
@Component({
  selector: 'ar-club-session-banner',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @let s = session();
    @if (s.status === 'canceled') {
      <div class="banner">
        <span>Sessão cancelada — os PIX dos confirmados foram estornados automaticamente.</span>
        @if (s.reopenedAsSessionId; as reopenedId) {
          <div class="actions">
            <span>Esta sessão já foi reativada.</span>
            <button type="button" class="ar-mini-btn ar-mini-btn-primary" (click)="openSession.emit(reopenedId)">
              Ver sessão reativada
            </button>
          </div>
        } @else if (!readOnly()) {
          <div class="actions">
            <button type="button" class="ar-mini-btn ar-mini-btn-primary" [disabled]="reopening()" (click)="reopen()">
              {{ reopening() ? 'Reativando…' : 'Reativar sessão' }}
            </button>
            <button type="button" class="ar-mini-btn" (click)="createAnother.emit()">Cadastrar outra no mesmo horário</button>
          </div>
          <span class="hint">
            Reativar abre a lista de novo com a mesma configuração e avisa quem estava nela. Os
            estornos já feitos não são desfeitos: cada atleta entra e paga de novo.
          </span>
        }
        @if (error(); as err) {
          <span class="error">{{ err }}</span>
        }
      </div>
    } @else if (s.reopenedFromSessionId; as previousId) {
      <div class="banner">
        <span>Sessão reativada a partir de uma cancelada.</span>
        <div class="actions">
          <button type="button" class="ar-mini-btn" (click)="openSession.emit(previousId)">Ver a cancelada</button>
        </div>
      </div>
    }
  `,
  styles: `
    .banner {
      display: flex;
      flex-direction: column;
      gap: 10px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line-strong);
      background: var(--nx-surface-1);
      padding: 10px 14px;
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }

    .actions {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 10px;
    }

    .actions .ar-mini-btn {
      min-height: 40px;
    }

    .hint {
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }

    .error {
      color: var(--nx-live);
    }
  `,
})
export class ClubSessionBannerComponent {
  readonly session = input.required<ArenaClubSession>();
  readonly readOnly = input(false);
  readonly openSession = output<string>();
  readonly createAnother = output<void>();

  protected readonly reopening = signal(false);
  protected readonly error = signal<string | null>(null);

  protected async reopen(): Promise<void> {
    if (this.reopening() || this.readOnly()) return;
    this.reopening.set(true);
    this.error.set(null);
    try {
      const result = await reopenClubSession(arenaFunctions(), this.session().id);
      this.openSession.emit(result.sessionId);
    } catch (err) {
      this.error.set(err instanceof Error ? err.message : 'Não foi possível reativar a sessão.');
    } finally {
      this.reopening.set(false);
    }
  }
}
