import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { APP_TOURNAMENTS_URL, BATCHES, SIGNUP_FACTS, type SignupPhase, countdownTarget, countdownTo, signupPhase } from './open-data';

const HEADLINE: Readonly<Record<SignupPhase, string>> = {
  before: 'As inscrições abrem em 11 de janeiro.',
  'first-batch': 'Inscrições abertas. 1º lote até 07/02.',
  'second-batch': 'Últimas semanas. Inscrições até 28/02.',
  closed: 'Inscrições encerradas. Nos vemos na areia.',
};

function pad(value: number): string {
  return String(value).padStart(2, '0');
}

/**
 * INSCRIÇÃO: o bloco final. Preço por dupla dos dois lotes, o prazo com contagem e o botão que
 * leva aos torneios do app (`APP_TOURNAMENTS_URL`). A fase das inscrições troca o título e destaca
 * o lote da vez sem novo deploy.
 */
@Component({
  selector: 'app-open-signup',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'block' },
  template: `
    <section id="inscricao" class="o3-section" aria-labelledby="signup-title">
      <div class="o3-wrap">
        <p class="o3-label">07 — Inscrição</p>
        <h2 id="signup-title" class="o3-title title">{{ headline() }}</h2>

        <div class="grid">
          <ul class="batches">
            @for (batch of batches; track batch.name) {
              <li [class.is-current]="batch.phase === phase()">
                <span class="o3-label">
                  @if (batch.phase === phase()) {
                    <span class="o3-dot"></span>
                  }
                  {{ batch.name }} · {{ batch.period }}
                </span>
                <span class="o3-title price">{{ batch.perTeam }}</span>
                <span class="o3-mono">por dupla · {{ batch.perAthlete }}</span>
              </li>
            }
          </ul>

          <div class="side">
            <p class="o3-label">{{ countdown().label }}</p>
            <p class="o3-title clock tabular-nums" aria-live="off">{{ countdown().value }}</p>
            <ul class="facts">
              @for (fact of facts; track fact) {
                <li class="o3-mono">{{ fact }}</li>
              }
            </ul>
            <a class="o3-cta cta" [href]="url">
              Inscrever dupla
              <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6" /></svg>
            </a>
          </div>
        </div>
      </div>
    </section>
  `,
  styles: `
    .title {
      max-width: 62rem;
      margin-top: 1.5rem;
      font-size: clamp(2.6rem, 7.4vw, 7.5rem);
    }

    .grid {
      display: grid;
      gap: 3rem;
      margin-top: clamp(3rem, 7vw, 6rem);
    }

    .batches {
      display: grid;
      border-top: 1px solid var(--o3-ink);
    }

    .batches li {
      display: grid;
      gap: 0.7rem;
      padding: 1.8rem 0;
      border-bottom: 1px solid var(--o3-line);
      color: var(--o3-mute);
    }

    .batches li.is-current {
      color: var(--o3-ink);
    }

    .price {
      font-size: clamp(3.2rem, 6vw, 5.6rem);
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
      color: var(--o3-ink);
    }

    .side {
      display: grid;
      align-content: start;
      gap: 1rem;
    }

    .clock {
      font-size: clamp(1.8rem, 3.2vw, 2.9rem);
    }

    .facts {
      margin: 1rem 0 1.5rem;
      border-top: 1px solid var(--o3-line);
    }

    .facts li {
      padding: 0.75rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .cta {
      justify-self: start;
    }

    .cta svg {
      width: 1.1rem;
      height: 1.1rem;
      fill: none;
      stroke: currentColor;
      stroke-width: 2;
      stroke-linecap: round;
      stroke-linejoin: round;
    }

    @media (min-width: 900px) {
      .grid {
        grid-template-columns: 1.5fr 1fr;
        gap: 5rem;
      }

      .batches {
        grid-template-columns: 1fr 1fr;
      }

      .batches li {
        padding-right: 2rem;
        border-bottom: 0;
      }

      .batches li + li {
        padding-left: 2rem;
        border-left: 1px solid var(--o3-line);
      }
    }
  `,
})
export class OpenSignup {
  protected readonly batches = BATCHES;
  protected readonly facts = SIGNUP_FACTS;
  protected readonly url = APP_TOURNAMENTS_URL;

  private readonly now = signal(new Date());
  protected readonly phase = computed(() => signupPhase(this.now()));
  protected readonly headline = computed(() => HEADLINE[this.phase()]);
  protected readonly countdown = computed(() => {
    const { label, target } = countdownTarget(this.phase());
    const left = countdownTo(target, this.now());
    return { label, value: `${left.days}d ${pad(left.hours)}h ${pad(left.minutes)}m ${pad(left.seconds)}s` };
  });

  constructor() {
    const timer = setInterval(() => this.now.set(new Date()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(timer));
  }
}
