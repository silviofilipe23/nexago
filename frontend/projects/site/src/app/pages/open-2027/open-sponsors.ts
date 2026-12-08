import { ChangeDetectionStrategy, Component } from '@angular/core';
import { SPONSORS, SPONSOR_TIERS, sponsorSlots } from './open-data';

/**
 * PATROCINADORES: faixa discreta, com os logos em monocromático (o filtro tira a cor e o fundo
 * branco do arquivo some na página clara). Espaço sem marca aparece como reservado, com a cota e
 * a posição, sem nome ou logo de exemplo.
 */
@Component({
  selector: 'app-open-sponsors',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'block' },
  template: `
    <section id="patrocinadores" class="o3-section band" aria-labelledby="sponsors-title">
      <div class="o3-wrap">
        <div class="head">
          <p class="o3-label">06 — Patrocinadores</p>
          <h2 id="sponsors-title" class="o3-title title">Quem joga junto.</h2>
        </div>

        @for (tier of tiers; track tier.name) {
          <div class="tier">
            <p class="o3-label">{{ tier.label }}</p>
            <ul>
              @for (slot of tier.slots; track slot.position) {
                <li [class.is-empty]="!slot.sponsor">
                  @if (slot.sponsor; as sponsor) {
                    <img [src]="sponsor.logo" [alt]="sponsor.name" loading="lazy" />
                  } @else {
                    <span class="o3-label">Espaço reservado · {{ slot.position < 10 ? '0' + slot.position : slot.position }}</span>
                  }
                </li>
              }
            </ul>
          </div>
        }
      </div>
    </section>
  `,
  styles: `
    .band {
      padding-block: clamp(3.5rem, 7vw, 6rem);
    }

    .head {
      display: grid;
      gap: 1.2rem;
      margin-bottom: 2.5rem;
    }

    .title {
      font-size: clamp(1.8rem, 3vw, 2.8rem);
    }

    .tier {
      display: grid;
      gap: 1rem;
      align-items: center;
      padding: 1.4rem 0;
      border-top: 1px solid var(--o3-line);
    }

    ul {
      display: flex;
      flex-wrap: wrap;
      gap: 1rem 2.5rem;
      align-items: center;
    }

    li {
      display: grid;
      place-items: center;
      height: 4.2rem;
    }

    img {
      height: 4.2rem;
      width: auto;
      max-width: 9.5rem;
      object-fit: contain;
      filter: grayscale(1) contrast(1.15);
      mix-blend-mode: multiply;
      opacity: 0.82;
      transition: filter 300ms, opacity 300ms;
    }

    li:hover img {
      filter: none;
      opacity: 1;
    }

    .is-empty {
      padding: 0 1.2rem;
      border: 1px dashed var(--o3-line);
    }

    @media (min-width: 900px) {
      .head,
      .tier {
        grid-template-columns: 14rem 1fr;
        gap: 3rem;
      }
    }
  `,
})
export class OpenSponsors {
  protected readonly tiers = SPONSOR_TIERS.map((tier) => ({ ...tier, slots: sponsorSlots(tier, SPONSORS) }));
}
