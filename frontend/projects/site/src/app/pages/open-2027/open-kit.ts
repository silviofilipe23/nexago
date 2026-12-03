import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { COURT_PERKS, KIT_ITEMS, KIT_PICKUP } from './open-data';

/**
 * Kit do atleta: os itens numerados, a retirada e, logo abaixo, o que o atleta encontra na quadra
 * (COURT_PERKS). Cada item tem um desenho de traço, genérico de propósito (não há arte nem foto
 * deles); a exceção é o que traz foto (o tubo de açaí), que mostra a foto do produto. Os brindes
 * dos patrocinadores não citam marca.
 */
@Component({
  selector: 'app-open-kit',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="border-t border-line-strong" aria-labelledby="open-kit-title">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Kit do atleta</p>
        <h2 id="open-kit-title" class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          Você já chega <span class="text-brand">equipado.</span>
        </h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
          Todo atleta inscrito retira o seu kit antes do primeiro saque.
        </p>

        <!-- Seis cartões: 1 coluna no celular, 2 no meio e 3 no desktop. -->
        <ul class="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          @for (item of items; track item.icon; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 90" class="item flex flex-col rounded-3 border border-line-strong bg-surface-1 p-6">
              <p class="op-mono flex items-center justify-between text-text-mute">
                <span>Item</span>
                <span class="text-sand">{{ pad(index + 1) }} / {{ pad(items.length) }}</span>
              </p>

              @if (item.photo; as photo) {
                <img [src]="photo" alt="" loading="lazy" class="art photo my-4 h-36 w-auto self-start sm:my-6 sm:h-40" />
              } @else {
              <svg class="art my-8 h-28 w-28 text-sand sm:my-10 sm:h-32 sm:w-32" viewBox="0 0 64 64" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                @switch (item.icon) {
                  @case ('jersey') {
                    <path d="M22 6c2 5 5 7 10 7s8-2 10-7l8 3c-1 8 1 14 6 18v27a4 4 0 0 1-4 4H12a4 4 0 0 1-4-4V27c5-4 7-10 6-18z" />
                    <path d="M8 46h48" class="hot" />
                    <path d="M27 24h10M32 30v10" />
                  }
                  @case ('wristband') {
                    <path d="M6 24h52a4 4 0 0 1 4 4v8a4 4 0 0 1-4 4H6a4 4 0 0 1-4-4v-8a4 4 0 0 1 4-4z" />
                    <path d="M40 24v16M48 24v16" class="hot" />
                    <path d="M10 32h3M18 32h3M26 32h3" />
                  }
                  @case ('towel') {
                    <path d="M14 8h30a6 6 0 0 1 6 6v36a6 6 0 0 1-6 6H14z" />
                    <path d="M14 8a6 6 0 0 0-6 6v36a6 6 0 0 0 6 6" />
                    <path d="M14 18h36M14 46h36" class="hot" />
                    <path d="M24 56v3M32 56v3M40 56v3" />
                  }
                  @case ('gel') {
                    <path d="M24 6h16l-2 8H26z" />
                    <path d="M26 14h12c6 8 8 18 8 30a10 10 0 0 1-10 10h-8a10 10 0 0 1-10-10c0-12 2-22 8-30z" />
                    <path d="M34 24l-7 11h9l-6 11" class="hot" />
                  }
                  @case ('gift') {
                    <path d="M8 22h48v10H8zM12 32h40v22a4 4 0 0 1-4 4H16a4 4 0 0 1-4-4z" />
                    <path d="M32 22v36" class="hot" />
                    <path d="M32 22c-4-10-16-12-16-5s10 5 16 5zm0 0c4-10 16-12 16-5s-10 5-16 5z" />
                  }
                }
              </svg>
              }

              <h3 class="op-display mt-auto text-[clamp(2.2rem,8vw,3rem)] text-fg sm:text-[clamp(2rem,4.4vw,3rem)] lg:text-[clamp(2rem,3.2vw,2.6rem)]">{{ item.name }}</h3>
              <p class="mt-3 text-base leading-relaxed text-text-mute">{{ item.text }}</p>
            </li>
          }
        </ul>

        <div class="mt-12 grid gap-4 border-t border-line-strong pt-6 lg:grid-cols-[11rem_1fr] lg:gap-8">
          <p class="op-mono text-fg">Retirada do kit</p>
          <dl class="grid gap-6 sm:grid-cols-2">
            @for (pickup of pickups; track pickup.day) {
              <div>
                <dt class="op-display text-[clamp(2.2rem,4.6vw,3.6rem)] text-sand">{{ pickup.day }}</dt>
                <dd class="mt-1 text-lg text-fg/80">{{ pickup.time }}</dd>
              </div>
            }
          </dl>
        </div>

        @if (perks.length) {
          <div class="mt-8 grid gap-4 border-t border-line-strong pt-6 lg:grid-cols-[11rem_1fr] lg:gap-8">
            <p class="op-mono text-fg">Na quadra</p>
            <dl class="grid gap-6 sm:grid-cols-2">
              @for (perk of perks; track perk.title) {
                <div>
                  <dt class="op-display text-[clamp(2.2rem,4.6vw,3.6rem)] text-sand">{{ perk.title }}</dt>
                  <dd class="mt-1 text-lg text-fg/80">{{ perk.text }}</dd>
                </div>
              }
            </dl>
          </div>
        }
      </div>
    </section>
  `,
  styles: `
    .item {
      transition: border-color 300ms, transform 500ms cubic-bezier(0.22, 1, 0.36, 1), opacity 550ms var(--ease-out);
    }

    .art {
      transition: transform 500ms cubic-bezier(0.34, 1.56, 0.64, 1);
    }

    /* A foto do produto entra inclinada, com a altura do desenho mais a margem dele. */
    .photo {
      margin-left: 1.25rem;
      rotate: 14deg;
    }

    /* O detalhe laranja de cada desenho: a faixa da regata, o fecho da pulseira, as listras da toalha, o raio, o laço. */
    .hot {
      stroke: var(--color-brand);
    }

    @media (hover: hover) {
      .item:hover {
        border-color: var(--color-brand);
        transform: translateY(-6px);
      }

      .item:hover .art {
        transform: scale(1.08) rotate(-4deg);
      }
    }
  `,
})
export class OpenKit {
  protected readonly items = KIT_ITEMS;
  protected readonly pickups = KIT_PICKUP;
  protected readonly perks = COURT_PERKS;

  protected pad(value: number): string {
    return String(value).padStart(2, '0');
  }
}
