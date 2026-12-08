import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { ATTRACTIONS, EVENT_NAME, EVENT_VENUE, EVENT_YEAR, FORMAT_STEPS, GAME_COURTS, MAIN_DRAW_TEAMS, MANIFESTO, OPEN_CASH_PRIZES, STATS, TICKER } from './open-data';

interface SpecRow {
  readonly label: string;
  readonly value: string;
}

/** Ficha técnica do torneio: só o que o plano já definiu. */
const SPECS: readonly SpecRow[] = [
  { label: 'Data', value: 'Sábado, 13 de março de 2027' },
  { label: 'Local', value: `${EVENT_VENUE} · Goiânia` },
  { label: 'Categorias', value: 'Iniciante Fem. · Iniciante Masc. · Open Fem. · Open Masc.' },
  { label: 'Formato', value: `Dupla eliminatória · ${FORMAT_STEPS.join(' → ')}` },
  { label: 'Chave', value: `${MAIN_DRAW_TEAMS} duplas por categoria · ${MAIN_DRAW_TEAMS * 4} no total` },
  { label: 'Quadras', value: `${GAME_COURTS} de jogo + 1 de aquecimento` },
  { label: 'Premiação Open', value: `${OPEN_CASH_PRIZES[1]} · ${OPEN_CASH_PRIZES[2]} · ${OPEN_CASH_PRIZES[3]} · anel · medalhas` },
  { label: 'Premiação Iniciante', value: 'Medalhas do 1º ao 3º lugar' },
  { label: 'Transmissão', value: 'Quadra central ao vivo no YouTube' },
  { label: 'Bola oficial', value: 'Mikasa Beach Pro' },
  { label: 'Idade mínima', value: '16 anos' },
  { label: 'Inscrição', value: 'Pelo app nexaGO · Pix ou cartão' },
];

/**
 * TORNEIO: o texto editorial (a frase do manifesto), os números, a ficha técnica em duas colunas
 * mono e as atrações em lista numerada.
 */
@Component({
  selector: 'app-open-torneio',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section id="torneio" class="o3-section" aria-labelledby="torneio-title">
      <div class="o3-wrap">
        <div class="lead-grid">
          <p class="o3-label">01 — Torneio</p>
          <div>
            <h2 id="torneio-title" class="o3-title manifesto">
              @for (item of manifesto; track $index) {
                <span [class.is-hot]="item.hot">{{ item.word }} </span>
              }
            </h2>
            <p class="o3-body intro" nxReveal>
              O {{ name }} {{ year }} é o torneio de vôlei de praia da nexaGO. Um sábado inteiro de jogo no {{ venue }}, do primeiro saque às 08h00 às finais às 18h00, com tudo o que um torneio grande tem: transmissão, premiação, show e a
              chave no seu celular.
            </p>
          </div>
        </div>

        <ul class="stats">
          @for (stat of stats; track stat.label; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 70">
              <span class="o3-title stat-value">{{ stat.value }}</span>
              <span class="o3-label">{{ stat.label }}</span>
            </li>
          }
        </ul>

        <div class="spec-grid">
          <p class="o3-label">Ficha técnica</p>
          <dl class="specs">
            @for (row of specs; track row.label) {
              <div>
                <dt class="o3-label">{{ row.label }}</dt>
                <dd class="o3-mono">{{ row.value }}</dd>
              </div>
            }
          </dl>
        </div>

        <div class="spec-grid">
          <p class="o3-label">O que tem</p>
          <ol class="features">
            @for (item of attractions; track item.title; let index = $index) {
              <li nxReveal>
                <span class="o3-label">{{ index + 1 < 10 ? '0' + (index + 1) : index + 1 }} · {{ item.tag }}</span>
                <h3 class="o3-title">{{ item.title }}</h3>
                <p class="o3-body">
                  {{ item.text }}
                  @if (item.detail) {
                    {{ item.detail }}
                  }
                </p>
              </li>
            }
          </ol>
        </div>
      </div>

      <p class="ticker o3-label" aria-hidden="true">
        <span>
          @for (pass of [0, 1]; track pass) {
            @for (item of ticker; track item) {
              {{ item }} <i class="o3-dot"></i>
            }
          }
        </span>
      </p>
    </section>
  `,
  styles: `
    .lead-grid,
    .spec-grid {
      display: grid;
      gap: 1.5rem;
    }

    .spec-grid {
      margin-top: clamp(4rem, 9vw, 8rem);
    }

    .manifesto {
      max-width: 62rem;
      font-size: clamp(2.3rem, 5.6vw, 5.6rem);
    }

    .manifesto .is-hot {
      color: var(--o3-ocean);
      text-decoration: underline;
      text-decoration-color: var(--o3-sun);
      text-decoration-thickness: 0.06em;
      text-underline-offset: 0.14em;
    }

    .intro {
      max-width: 36rem;
      margin: 2.5rem 0 0 auto;
    }

    .stats {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      margin-top: clamp(3.5rem, 8vw, 7rem);
      border-top: 1px solid var(--o3-line);
    }

    .stats li {
      display: grid;
      gap: 0.6rem;
      padding: 1.6rem 1rem 1.6rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .stat-value {
      font-size: clamp(3.2rem, 7vw, 6.5rem);
      font-variant-numeric: tabular-nums;
    }

    .specs {
      display: grid;
      margin: 0;
      border-top: 1px solid var(--o3-ink);
    }

    .specs div {
      display: grid;
      grid-template-columns: 9.5rem 1fr;
      gap: 1rem;
      padding: 0.95rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .specs dd {
      margin: 0;
    }

    .features {
      border-top: 1px solid var(--o3-ink);
    }

    .features li {
      display: grid;
      gap: 0.75rem;
      padding: 1.8rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .features h3 {
      font-size: clamp(1.5rem, 2.4vw, 2.2rem);
    }

    .ticker {
      overflow: hidden;
      margin: clamp(4rem, 9vw, 8rem) calc(clamp(1.25rem, 4vw, 3.5rem) * -1) 0;
      padding: 1rem 0;
      border-block: 1px solid var(--o3-line);
      white-space: nowrap;
    }

    .ticker span {
      display: inline-block;
      animation: ticker 48s linear infinite;
    }

    .ticker i {
      margin: 0 1.4rem;
      vertical-align: middle;
    }

    @keyframes ticker {
      to {
        transform: translateX(-50%);
      }
    }

    @media (min-width: 900px) {
      .lead-grid,
      .spec-grid {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }

      .stats {
        grid-template-columns: repeat(4, minmax(0, 1fr));
        margin-left: 17rem;
      }

      .specs {
        grid-template-columns: 1fr 1fr;
        column-gap: 3rem;
      }

      .features li {
        grid-template-columns: 13rem 1fr 1.3fr;
        gap: 2rem;
        align-items: baseline;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .ticker span {
        animation: none;
      }
    }
  `,
})
export class OpenTorneio {
  protected readonly name = EVENT_NAME;
  protected readonly year = EVENT_YEAR;
  protected readonly venue = EVENT_VENUE;
  protected readonly manifesto = MANIFESTO;
  protected readonly stats = STATS;
  protected readonly specs = SPECS;
  protected readonly attractions = ATTRACTIONS;
  protected readonly ticker = TICKER;
}
