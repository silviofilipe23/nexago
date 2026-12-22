import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { kobRegistrationPlan } from './kob-registration-plan';

/** Rei/Rainha da Praia nas inscrições: antes dos grupos, quantas atletas pagaram e o plano da
 *  categoria; depois de publicada, por que não existe troca de atleta. */
@Component({
  selector: 'og-kob-inscricoes-plano',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink],
  template: `
    <section class="plan" [attr.aria-label]="'Plano de ' + category().name">
      @if (published()) {
        <p class="text">Grupos gerados. Neste formato, quem sai perde os jogos por W.O.</p>
      } @else {
        <div class="numbers">
          <p class="paid">{{ paidLabel() }}</p>
          <p class="text">Plano da categoria: {{ plan().groups }} ({{ plan().planned }} no total). {{ plan().hint }}</p>
        </div>
        <a class="og-mini-btn og-mini-btn-primary go" [routerLink]="['/painel/eventos', tournamentId(), 'categorias', category().id, 'seeds']">
          Gerar grupos
        </a>
      }
    </section>
  `,
  styles: `
    .plan {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px 20px;
      padding: 16px 20px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }
    .numbers {
      flex: 1 1 260px;
      min-width: 0;
    }
    p {
      margin: 0;
    }
    .paid {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 17px;
      color: var(--nx-text);
    }
    .text {
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .paid + .text {
      margin-top: 4px;
    }
    .go {
      min-height: 40px;
    }
  `,
})
export class OgKobInscricoesPlanoComponent {
  readonly tournamentId = input.required<string>();
  readonly category = input.required<OrganizerTournamentCategory>();
  /** Atletas que entrariam nos grupos agora: pagas e fora da fila de espera. */
  readonly paidCount = input.required<number>();

  protected readonly published = computed(() => !!this.category().bracketStatus);
  protected readonly plan = computed(() => kobRegistrationPlan(this.category().kobConfig, this.paidCount()));
  protected readonly paidLabel = computed(() => {
    const paid = this.paidCount();
    const adjective = this.category().gender === 'female' ? 'paga' : 'pago';
    return paid === 1 ? `1 atleta ${adjective}` : `${paid} atletas ${adjective}s`;
  });
}
