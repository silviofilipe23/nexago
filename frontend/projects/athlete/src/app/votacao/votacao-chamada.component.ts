import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { VOTING_API } from './data/voting-api';
import { watchUntilDestroyed } from './data/watch-until-destroyed';
import type { VotingStandings } from './voting.logic';

const CALL_PHASES = ['open', 'final_stretch'] as const;
const RESULT_PHASE = 'announced';

/**
 * Card da votação do destaque na "Visão geral" do torneio (canvas A1). Só aparece quando alguma
 * categoria está em votação (`open`/`final_stretch`) ou com resultado (`announced`); sem votação,
 * sem permissão ou sem Firebase, some sem ruído.
 */
@Component({
  selector: 'app-votacao-chamada',
  imports: [RouterLink],
  template: `
    @if (view(); as v) {
      <section class="vc-card" aria-label="Votação do destaque">
        <span class="vc-tag" [class.vc-tag--result]="v.kind === 'result'">
          {{ v.kind === 'vote' ? 'Votação aberta' : 'Resultado' }}
        </span>
        <h2 class="vc-title">{{ v.awardLabel }}</h2>
        <p class="vc-text">
          @if (v.kind === 'vote') {
            Quem joga na categoria vale 3 votos nela. O público vale 1. O voto é secreto.
          } @else {
            A votação fechou. Veja quem foi eleito.
          }
        </p>
        <a class="vc-btn" [routerLink]="['/votacao', tournamentId()]">
          {{ v.kind === 'vote' ? 'Votar agora' : 'Ver resultado' }}
        </a>
      </section>
    }
  `,
  styles: `
    :host {
      /* Sem card, o host não ocupa lugar (nem gap) no flex da visão geral. */
      display: contents;
    }
    .vc-card {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 8px;
      padding: 16px 18px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-5);
      background: var(--nx-surface-0);
    }
    .vc-tag {
      padding: 3px 10px;
      border-radius: var(--nx-r-pill);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      letter-spacing: 0.04em;
      text-transform: uppercase;
      color: var(--nx-win);
      border: 1px solid currentColor;
    }
    .vc-tag--result {
      color: var(--nx-text-mute);
    }
    .vc-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 18px;
      color: var(--nx-text);
    }
    .vc-text {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .vc-btn {
      display: inline-flex;
      align-items: center;
      min-height: 40px;
      padding: 0 18px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-orange-500);
      color: #fff;
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 14px;
      text-decoration: none;
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class VotacaoChamadaComponent {
  private readonly api = inject(VOTING_API);
  private readonly destroyRef = inject(DestroyRef);

  readonly tournamentId = input.required<string>();

  private readonly byCat = signal<Record<string, VotingStandings>>({});

  protected readonly view = computed(() => {
    const all = Object.values(this.byCat());
    const voting = all.find((s) => (CALL_PHASES as readonly string[]).includes(s.phase));
    if (voting) return { kind: 'vote' as const, awardLabel: voting.awardLabel };
    const result = all.find((s) => s.phase === RESULT_PHASE);
    return result ? { kind: 'result' as const, awardLabel: result.awardLabel } : null;
  });

  constructor() {
    const api = this.api;
    if (!api) return;
    effect((onCleanup) => {
      const id = this.tournamentId();
      if (!id) return;
      const stop = watchUntilDestroyed(
        api.watchStandings(id, (byCat) => this.byCat.set(byCat), () => this.byCat.set({})),
        this.destroyRef,
        () => this.byCat.set({}),
      );
      onCleanup(stop);
    });
  }
}
