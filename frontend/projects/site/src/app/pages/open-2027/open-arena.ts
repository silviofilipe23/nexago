import { ChangeDetectionStrategy, Component, signal } from '@angular/core';
import { EVENT_VENUE, GAME_COURTS } from './open-data';

interface MapPoint {
  readonly id: string;
  readonly label: string;
  readonly detail: string;
  readonly x: number;
  readonly y: number;
}

/** Os mesmos lugares do roteiro da bola, vistos de cima. A disposição é ilustrativa. */
const POINTS: readonly MapPoint[] = [
  { id: 'central', label: 'Quadra central', detail: 'Finais às 18h00, ao vivo no YouTube', x: 310, y: 250 },
  { id: 'jogo', label: 'Quadras de jogo', detail: `${GAME_COURTS} no total, contando a central`, x: 640, y: 170 },
  { id: 'aquecimento', label: 'Quadra de aquecimento', detail: 'Para entrar no jogo já quente', x: 815, y: 330 },
  { id: 'tempo', label: 'Cadeiras e cooler', detail: 'Água gelada em toda quadra · Gelo Mineral', x: 250, y: 128 },
  { id: 'frutas', label: 'Mesa de frutas', detail: 'Para os atletas, o dia todo', x: 110, y: 120 },
  { id: 'acai', label: 'Açaí', detail: 'Máquina da Fast Açaí', x: 60, y: 225 },
  { id: 'podio', label: 'Pódio', detail: 'Anéis, medalhas, confetes e espumante', x: 70, y: 345 },
  { id: 'palco', label: 'Palco', detail: 'Premiação e show ao vivo às 19h00', x: 220, y: 440 },
  { id: 'kit', label: 'Kit e brindes', detail: 'Retirada na sexta e no sábado', x: 400, y: 420 },
];

const COURTS: readonly { readonly x: number; readonly y: number; readonly warmup?: boolean }[] = [
  { x: 190, y: 190 },
  { x: 520, y: 110 },
  { x: 520, y: 250 },
  { x: 700, y: 110 },
  { x: 700, y: 270, warmup: true },
];

/**
 * ARENA: planta estilizada da arena em linhas, com um ponto para cada lugar. Passar o ponteiro na
 * legenda acende o ponto no mapa. Não é a planta real do Vegeton: a disposição sai com a montagem.
 */
@Component({
  selector: 'app-open-arena',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'block' },
  template: `
    <section id="arena" class="o3-section" aria-labelledby="arena-title">
      <div class="o3-wrap">
        <div class="head">
          <p class="o3-label">04 — Arena</p>
          <div>
            <h2 id="arena-title" class="o3-title title">{{ venue }}, Goiânia.</h2>
            <p class="o3-body lead">Quatro quadras de jogo, uma de aquecimento e tudo o que acontece em volta delas. Os mesmos lugares por onde a bola passou lá em cima.</p>
          </div>
        </div>

        <div class="layout">
          <svg class="map" viewBox="0 0 900 500" role="img" aria-label="Planta ilustrativa da arena, com as quadras e os pontos de apoio">
            <rect class="edge" x="14" y="60" width="872" height="420" />
            @for (court of courts; track $index; let index = $index) {
              <g [attr.transform]="'translate(' + court.x + ' ' + court.y + ')'">
                <rect class="court" [class.is-warmup]="court.warmup" width="240" height="120" [attr.transform]="index === 0 ? '' : 'scale(0.62)'" />
                <path class="net" [attr.d]="index === 0 ? 'M120 -10V130' : 'M74.4 -6V80'" />
              </g>
            }
            <path class="dim" d="M190 330H430M190 324v12M430 324v12" />
            <text class="tick" x="310" y="350" text-anchor="middle">16 m</text>
            <path class="dim" d="M168 190V310M162 190h12M162 310h12" />
            <text class="tick" x="150" y="254" text-anchor="end">8 m</text>
            <text class="tick" x="14" y="44">Planta ilustrativa · sem escala</text>

            @for (point of points; track point.id; let index = $index) {
              <g class="pin" [class.is-hot]="hot() === point.id" [attr.transform]="'translate(' + point.x + ' ' + point.y + ')'">
                <circle class="halo" r="16" />
                <circle class="core" r="5" />
                <text x="12" y="-10">{{ index + 1 < 10 ? '0' + (index + 1) : index + 1 }}</text>
              </g>
            }
          </svg>

          <ol class="legend" (mouseleave)="hot.set(null)">
            @for (point of points; track point.id; let index = $index) {
              <li tabindex="0" [class.is-hot]="hot() === point.id" (mouseenter)="hot.set(point.id)" (focus)="hot.set(point.id)" (blur)="hot.set(null)">
                <span class="o3-label">{{ index + 1 < 10 ? '0' + (index + 1) : index + 1 }}</span>
                <span>
                  <strong class="o3-mono">{{ point.label }}</strong>
                  <span class="o3-mono detail">{{ point.detail }}</span>
                </span>
              </li>
            }
          </ol>
        </div>
      </div>
    </section>
  `,
  styles: `
    .head {
      display: grid;
      gap: 1.5rem;
    }

    .title {
      max-width: 50rem;
      font-size: clamp(2.3rem, 5.2vw, 5rem);
    }

    .lead {
      max-width: 36rem;
      margin-top: 1.8rem;
    }

    .layout {
      display: grid;
      gap: 2.5rem;
      margin-top: clamp(3rem, 7vw, 6rem);
    }

    .map {
      width: 100%;
      overflow: visible;
    }

    .edge,
    .court,
    .net,
    .dim {
      fill: none;
      stroke: var(--o3-ink);
      stroke-width: 1;
      vector-effect: non-scaling-stroke;
    }

    .edge {
      opacity: 0.35;
      stroke-dasharray: 2 6;
    }

    .court.is-warmup {
      stroke-dasharray: 5 4;
    }

    .net {
      stroke-width: 2;
    }

    .dim {
      opacity: 0.5;
    }

    .tick,
    .pin text {
      font-family: var(--o3-mono);
      font-size: 11px;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      fill: var(--o3-mute);
    }

    .pin .core {
      fill: var(--o3-ink);
      transition: fill 200ms;
    }

    .pin .halo {
      fill: var(--o3-sun);
      opacity: 0;
      transform: scale(0.4);
      transition: opacity 250ms, transform 400ms var(--o3-ease);
    }

    .pin.is-hot .core {
      fill: var(--o3-sun);
    }

    .pin.is-hot .halo {
      opacity: 0.25;
      transform: none;
    }

    .pin.is-hot text {
      fill: var(--o3-ink);
      font-weight: 700;
    }

    .legend {
      border-top: 1px solid var(--o3-ink);
    }

    .legend li {
      display: grid;
      grid-template-columns: 2.2rem 1fr;
      gap: 0.8rem;
      align-items: baseline;
      padding: 0.85rem 0.4rem 0.85rem 0;
      border-bottom: 1px solid var(--o3-line);
      cursor: default;
      transition: padding 300ms var(--o3-ease), background-color 200ms;
    }

    .legend li.is-hot {
      padding-left: 0.6rem;
      background: var(--o3-paper);
    }

    .legend strong {
      display: block;
      font-weight: 700;
    }

    .detail {
      color: var(--o3-mute);
    }

    @media (min-width: 900px) {
      .head {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }

      .layout {
        grid-template-columns: 1.7fr 1fr;
        gap: 4rem;
        align-items: start;
      }
    }
  `,
})
export class OpenArena {
  protected readonly venue = EVENT_VENUE;
  protected readonly points = POINTS;
  protected readonly courts = COURTS;
  protected readonly hot = signal<string | null>(null);
}
