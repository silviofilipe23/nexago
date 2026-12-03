import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { SPONSORS, SPONSOR_TIERS, sponsorSlots } from './open-data';

/**
 * Patrocinadores, por cota. O espaço de uma marca de `SPONSORS` mostra o logo dela e, quando há,
 * a linha do que ela dá no torneio (`note`); os que sobram
 * aparecem como reservados (tracejado, com a cota e a posição), sem nome ou logo de exemplo.
 */
@Component({
  selector: 'app-open-sponsors',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="border-t border-line-strong" aria-labelledby="open-sponsors-title">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Patrocinadores</p>
        <h2 id="open-sponsors-title" class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          Quem joga <span class="text-brand">junto.</span>
        </h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
          As marcas que fazem o Open acontecer aparecem aqui. @if (announced) {Os outros espaços seguem abertos.} @else {Os patrocinadores ainda não foram anunciados.}
        </p>

        <div class="mt-12 flex flex-col gap-10">
          @for (tier of tiers; track tier.name) {
            <div class="grid gap-4 border-t border-line-strong pt-6 lg:grid-cols-[11rem_1fr] lg:gap-8">
              <p class="op-mono flex items-baseline justify-between gap-3 text-fg lg:flex-col lg:justify-start">
                <span>{{ tier.label }}</span>
                <span class="text-text-dim">{{ tier.slots.length }} {{ tier.slots.length === 1 ? 'espaço' : 'espaços' }}</span>
              </p>

              <ul class="grid gap-3 sm:gap-4" [class]="'is-' + tier.size">
                @for (slot of tier.slots; track slot.position; let index = $index) {
                  <li nxReveal [nxRevealDelay]="index * 80" class="slot" [class.is-empty]="!slot.sponsor">
                    @if (slot.sponsor; as sponsor) {
                      <img [src]="sponsor.logo" [alt]="sponsor.name" loading="lazy" class="max-h-[85%] max-w-[85%] object-contain" [class.has-note]="sponsor.note" />
                      @if (sponsor.note) {
                        <span class="op-mono text-pretty text-fg/80">{{ sponsor.note }}</span>
                      }
                    } @else {
                      <span class="op-mono text-text-mute">Espaço reservado</span>
                      <span class="op-mono text-text-dim">{{ tier.name }} · {{ pad(slot.position) }}</span>
                    }
                  </li>
                }
              </ul>
            </div>
          }
        </div>
      </div>
    </section>
  `,
  styles: `
    /* Colunas e altura por cota: a Master ocupa a linha inteira, as demais encolhem. */
    .is-hero {
      --slot-height: clamp(9rem, 22vw, 15rem);
    }

    .is-large {
      --slot-height: clamp(7rem, 15vw, 11rem);
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }

    .is-medium {
      --slot-height: clamp(6rem, 11vw, 8.5rem);
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }

    .is-small {
      --slot-height: clamp(5rem, 8vw, 6.5rem);
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }

    @media (min-width: 768px) {
      .is-medium,
      .is-small {
        grid-template-columns: repeat(4, minmax(0, 1fr));
      }
    }

    .slot {
      display: flex;
      min-height: var(--slot-height);
      flex-direction: column;
      align-items: center;
      justify-content: center;
      gap: 0.5rem;
      border-radius: var(--radius-3);
      background: var(--color-surface-1);
      padding: 1rem;
      text-align: center;
    }

    /* Com frase, o logo tem altura própria e a frase vem logo abaixo; o espaço cresce para caber os dois. */
    .slot img.has-note {
      height: clamp(4rem, 6vw, 5.5rem);
      max-height: none;
      width: auto;
    }

    /* Reservado: tracejado e hachurado, para ninguém confundir com uma marca. */
    .slot.is-empty {
      border: 1px dashed var(--color-line-strong);
      background: repeating-linear-gradient(135deg, transparent 0 14px, var(--color-line) 14px 15px);
    }
  `,
})
export class OpenSponsors {
  protected readonly announced = SPONSORS.length > 0;

  protected readonly tiers = SPONSOR_TIERS.map((tier) => ({
    name: tier.name,
    label: tier.label,
    size: tier.size,
    slots: sponsorSlots(tier, SPONSORS),
  }));

  protected pad(value: number): string {
    return String(value).padStart(2, '0');
  }
}
