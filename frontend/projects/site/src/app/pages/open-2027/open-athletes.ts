import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { CATEGORIES, COURT_PERKS, KIT_ITEMS, KIT_PICKUP, MAIN_DRAW_TEAMS } from './open-data';

/**
 * ATLETAS: as quatro categorias em grade tipográfica (sem fotos) e o kit de cada atleta. A lista
 * de duplas ainda não existe: as inscrições não abriram, então a seção mostra as vagas.
 */
@Component({
  selector: 'app-open-athletes',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section id="atletas" class="o3-section" aria-labelledby="atletas-title">
      <div class="o3-wrap">
        <div class="head">
          <p class="o3-label">03 — Atletas</p>
          <h2 id="atletas-title" class="o3-title title">Quatro categorias. Escolha a sua areia.</h2>
        </div>

        <ul class="categories">
          @for (item of categories; track $index; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 60">
              <span class="o3-label">{{ item.open ? 'Open' : 'Iniciante' }} · 0{{ index + 1 }}</span>
              <h3 class="o3-title name">{{ item.name }} <span>{{ item.gender }}</span></h3>
              <dl>
                <div>
                  <dt class="o3-label">Nível</dt>
                  <dd class="o3-mono">{{ item.level }}</dd>
                </div>
                <div>
                  <dt class="o3-label">Vagas</dt>
                  <dd class="o3-mono">{{ teams }} duplas</dd>
                </div>
                <div>
                  <dt class="o3-label">Pódio</dt>
                  <dd class="o3-mono">{{ item.prize }}</dd>
                </div>
                <div>
                  <dt class="o3-label">Lotou?</dt>
                  <dd class="o3-mono">{{ item.note }}</dd>
                </div>
              </dl>
            </li>
          }
        </ul>

        <div class="kit">
          <div>
            <p class="o3-label">Kit do atleta</p>
            <h3 class="o3-title kit-title">O que vem com a sua inscrição.</h3>
          </div>
          <ol class="kit-list">
            @for (item of kit; track item.name; let index = $index) {
              <li nxReveal>
                <span class="o3-label">0{{ index + 1 }}</span>
                <span class="o3-title kit-name">{{ item.name }}</span>
                <span class="o3-body kit-text">{{ item.text }}</span>
              </li>
            }
          </ol>
        </div>

        <dl class="pickup">
          @for (slot of pickup; track slot.day) {
            <div>
              <dt class="o3-label">Retirada do kit · {{ slot.day }}</dt>
              <dd class="o3-mono">{{ slot.time }}</dd>
            </div>
          }
          @for (perk of perks; track perk.title) {
            <div>
              <dt class="o3-label">Na quadra · {{ perk.title }}</dt>
              <dd class="o3-mono">{{ perk.text }}</dd>
            </div>
          }
        </dl>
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

    .categories {
      display: grid;
      margin-top: clamp(3rem, 7vw, 6rem);
      border-top: 1px solid var(--o3-ink);
    }

    .categories li {
      padding: 2rem 0 2.2rem;
      border-bottom: 1px solid var(--o3-line);
    }

    .name {
      margin: 0.9rem 0 1.6rem;
      font-size: clamp(2.2rem, 4.4vw, 4rem);
    }

    .name span {
      color: var(--o3-mute);
    }

    dl {
      margin: 0;
    }

    .categories dl div {
      display: grid;
      grid-template-columns: 5.5rem 1fr;
      gap: 1rem;
      padding: 0.6rem 0;
      border-top: 1px solid var(--o3-line);
    }

    dd {
      margin: 0;
    }

    .kit {
      display: grid;
      gap: 2rem;
      margin-top: clamp(4rem, 9vw, 8rem);
    }

    .kit-title {
      margin-top: 1rem;
      font-size: clamp(1.8rem, 3vw, 2.8rem);
    }

    .kit-list {
      border-top: 1px solid var(--o3-ink);
    }

    .kit-list li {
      display: grid;
      grid-template-columns: 2.5rem 1fr;
      gap: 0.4rem 1rem;
      align-items: baseline;
      padding: 1.2rem 0;
      border-bottom: 1px solid var(--o3-line);
    }

    .kit-name {
      font-size: 1.45rem;
    }

    .kit-text {
      grid-column: 2;
    }

    .pickup {
      display: grid;
      gap: 1.5rem;
      margin-top: 2.5rem;
    }

    .pickup dd {
      margin-top: 0.3rem;
    }

    @media (min-width: 900px) {
      .head {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }

      .categories {
        grid-template-columns: 1fr 1fr;
      }

      .categories li:nth-child(odd) {
        padding-right: 3rem;
        border-right: 1px solid var(--o3-line);
      }

      .categories li:nth-child(even) {
        padding-left: 3rem;
      }

      .kit {
        grid-template-columns: 1fr 1.6fr;
        gap: 4rem;
      }

      .kit-list li {
        grid-template-columns: 2.5rem 14rem 1fr;
      }

      .kit-text {
        grid-column: auto;
      }

      .pickup {
        grid-template-columns: repeat(3, 1fr);
        margin-left: calc((100% - 4rem) / 2.6 + 4rem);
      }
    }
  `,
})
export class OpenAthletes {
  protected readonly categories = CATEGORIES;
  protected readonly teams = MAIN_DRAW_TEAMS;
  protected readonly kit = KIT_ITEMS;
  protected readonly pickup = KIT_PICKUP;
  protected readonly perks = COURT_PERKS;
}
