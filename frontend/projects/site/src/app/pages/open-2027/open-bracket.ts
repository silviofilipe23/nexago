import { ChangeDetectionStrategy, Component, computed, signal } from '@angular/core';
import { BRACKET_HEIGHT, BRACKET_TEAMS, BRACKET_WIDTH, FINAL_X, ROUND_X, matchY, slotY, teamPath } from './open-bracket-paths';
import { CATEGORIES, DRAW_RULES, SCHEDULE } from './open-data';

const ROUND_LABELS: readonly string[] = ['1ª rodada', 'Quartas', 'Semifinal', 'Final da chave'];

interface Slot {
  readonly team: number;
  readonly label: string;
  readonly y: number;
  readonly path: string;
}

const SLOTS: readonly Slot[] = Array.from({ length: BRACKET_TEAMS }, (_, team) => ({
  team,
  label: `Dupla ${String(team + 1).padStart(2, '0')}`,
  y: slotY(team),
  path: teamPath(team),
}));

/**
 * CHAVES: a chave dos vencedores de uma categoria, em linhas finas. Passar o ponteiro (ou tocar)
 * numa vaga acende o caminho dela até a final. As vagas ainda não têm nome: as duplas entram
 * quando as inscrições fecharem. Embaixo, as regras de quem entra na chave (`DRAW_RULES`).
 */
@Component({
  selector: 'app-open-bracket',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'block' },
  template: `
    <section id="chaves" class="o3-section" aria-labelledby="chaves-title">
      <div class="o3-wrap">
        <div class="head">
          <p class="o3-label">02 — Chaves</p>
          <div>
            <h2 id="chaves-title" class="o3-title title">Dezesseis duplas. Duas chances. Uma final.</h2>
            <p class="o3-body lead">
              Dupla eliminatória: quem perde na chave dos vencedores cai para a repescagem, e só a segunda derrota tira a dupla do torneio. Escolha uma vaga e veja o caminho dela até a final das {{ finalTime }}.
            </p>
          </div>
        </div>

        <div class="tabs" role="tablist" aria-label="Categoria">
          @for (item of categories; track $index; let index = $index) {
            <button type="button" role="tab" class="tab o3-label" [attr.aria-selected]="category() === index" (click)="category.set(index)">{{ item.name }} {{ item.gender }}</button>
          }
        </div>

        <div class="scroll">
          <svg class="bracket" [attr.viewBox]="viewBox" role="img" [attr.aria-label]="'Chave dos vencedores, ' + current().name + ' ' + current().gender + ', 16 duplas'" (mouseleave)="hot.set(null)">
            @for (label of rounds; track label; let index = $index) {
              <text class="round" [attr.x]="roundX[index] - 76" y="16">{{ label }}</text>
            }
            @for (slot of slots; track slot.team) {
              <path class="line" [attr.d]="slot.path" />
            }
            @if (hotSlot(); as slot) {
              <path class="line is-hot" [attr.d]="slot.path" />
              <circle class="node" [attr.cx]="finalX" [attr.cy]="finalY" r="5" />
            }
            @for (slot of slots; track slot.team) {
              <g
                class="slot"
                tabindex="0"
                role="button"
                [class.is-hot]="hot() === slot.team"
                [attr.aria-label]="slot.label + ': mostrar o caminho até a final'"
                (mouseenter)="hot.set(slot.team)"
                (focus)="hot.set(slot.team)"
                (click)="hot.set(slot.team)"
              >
                <rect x="0" [attr.y]="slot.y - 17" width="150" height="34" />
                <text x="6" [attr.y]="slot.y + 4">{{ slot.label }}</text>
              </g>
            }
            <text class="round" [attr.x]="finalX + 14" [attr.y]="finalY - 8">Final</text>
            <text class="final" [attr.x]="finalX + 14" [attr.y]="finalY + 12">{{ finalTime }}</text>
          </svg>
        </div>
        <p class="o3-label note">{{ current().note }} As duplas entram na chave quando as inscrições fecharem.</p>

        <ul class="rules">
          @for (rule of rules; track rule.kind) {
            <li>
              <span class="o3-label">{{ rule.tag }}</span>
              <p class="o3-title figure">{{ rule.figure }} <small>{{ rule.title }}</small></p>
              <p class="o3-body">{{ rule.text }}</p>
            </li>
          }
        </ul>
      </div>
    </section>
  `,
  styles: `
    .head {
      display: grid;
      gap: 1.5rem;
    }

    .title {
      max-width: 54rem;
      font-size: clamp(2.3rem, 5.2vw, 5rem);
    }

    .lead {
      max-width: 38rem;
      margin-top: 1.8rem;
    }

    .tabs {
      display: flex;
      flex-wrap: wrap;
      gap: 0.5rem 1.8rem;
      margin-top: clamp(2.5rem, 6vw, 5rem);
      border-bottom: 1px solid var(--o3-line);
    }

    .tab {
      padding: 0.9rem 0;
      border-bottom: 2px solid transparent;
      margin-bottom: -1px;
      transition: color 200ms, border-color 200ms;
    }

    .tab:hover,
    .tab[aria-selected='true'] {
      color: var(--o3-ink);
    }

    .tab[aria-selected='true'] {
      border-color: var(--o3-sun);
    }

    .scroll {
      overflow-x: auto;
      margin-top: 2rem;
    }

    .bracket {
      display: block;
      width: 100%;
      min-width: 44rem;
      overflow: visible;
    }

    .line {
      fill: none;
      stroke: var(--o3-ink);
      stroke-width: 1;
      opacity: 0.32;
      vector-effect: non-scaling-stroke;
    }

    .line.is-hot {
      stroke: var(--o3-sun);
      stroke-width: 2.5;
      opacity: 1;
      stroke-dasharray: 2200;
      animation: draw 900ms var(--o3-ease) both;
    }

    @keyframes draw {
      from {
        stroke-dashoffset: 2200;
      }
      to {
        stroke-dashoffset: 0;
      }
    }

    .node {
      fill: var(--o3-sun);
    }

    .slot {
      cursor: pointer;
      outline: none;
    }

    .slot rect {
      fill: transparent;
    }

    .slot text,
    .round,
    .final {
      font-family: var(--o3-mono);
      font-size: 11px;
      letter-spacing: 0.18em;
      text-transform: uppercase;
      fill: var(--o3-mute);
    }

    .slot.is-hot text,
    .slot:focus-visible text,
    .final {
      fill: var(--o3-ink);
      font-weight: 700;
    }

    .slot:focus-visible rect {
      stroke: var(--o3-ink);
    }

    .note {
      margin-top: 1.5rem;
    }

    .rules {
      display: grid;
      margin-top: clamp(3.5rem, 8vw, 7rem);
      border-top: 1px solid var(--o3-ink);
    }

    .rules li {
      display: grid;
      align-content: start;
      gap: 1rem;
      padding: 1.8rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .figure {
      font-size: clamp(3rem, 5vw, 4.6rem);
    }

    .figure small {
      display: block;
      margin-top: 0.5rem;
      font-size: 1.05rem;
      letter-spacing: -0.01em;
    }

    @media (min-width: 900px) {
      .head {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }

      .rules {
        grid-template-columns: repeat(3, minmax(0, 1fr));
      }

      .rules li {
        padding-right: 2.5rem;
        border-bottom: 0;
      }

      .rules li + li {
        padding-left: 2.5rem;
        border-left: 1px solid var(--o3-line);
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .line.is-hot {
        animation: none;
      }
    }
  `,
})
export class OpenBracket {
  protected readonly categories = CATEGORIES;
  protected readonly rules = DRAW_RULES;
  protected readonly slots = SLOTS;
  protected readonly rounds = ROUND_LABELS;
  protected readonly roundX = ROUND_X;
  protected readonly finalX = FINAL_X;
  protected readonly finalY = matchY(ROUND_X.length - 1, 0);
  protected readonly viewBox = `0 0 ${BRACKET_WIDTH} ${BRACKET_HEIGHT}`;
  protected readonly finalTime = SCHEDULE.find((moment) => moment.final)?.time ?? '';

  protected readonly category = signal(CATEGORIES.length - 1);
  protected readonly hot = signal<number | null>(null);
  protected readonly current = computed(() => CATEGORIES[this.category()]);
  protected readonly hotSlot = computed(() => {
    const team = this.hot();
    return team === null ? null : SLOTS[team];
  });
}
