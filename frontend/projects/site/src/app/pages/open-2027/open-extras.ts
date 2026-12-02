import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { EXTRAS, EXTRA_KIND_LABEL, instagramUrl } from './open-data';

const EQUALIZER_BARS = 36;

/** Barras do equalizador: atraso e duração espalhados por conta fixa, para nunca baterem juntas. */
const BARS = Array.from({ length: EQUALIZER_BARS }, (_, index) => ({
  delay: -((index * 37) % 100) * 12,
  duration: 700 + ((index * 53) % 7) * 110,
  hot: index % 6 === 2,
}));

/**
 * Sorteios, atrações e brindes fora da quadra. Cada item de EXTRAS vira um cartão, e o tipo dele
 * escolhe o desenho de fundo: raios de holofote girando para o sorteio, equalizador para a música,
 * um laço para brinde e os três lugares do pódio para o ranking. Com número ímpar de itens, o último ocupa a linha inteira.
 */
@Component({
  selector: 'app-open-extras',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="border-t border-line-strong" aria-labelledby="open-extras-title">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Sorteios e atrações</p>
        <h2 id="open-extras-title" class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          Tem festa <span class="text-brand">fora da quadra.</span>
        </h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
          Sorteio, música ao vivo e uniforme diferenciado para o top 3 do ranking já estão confirmados. O que mais entrar até o torneio aparece aqui.
        </p>

        <ul class="mt-12 grid gap-4 lg:grid-cols-2">
          @for (extra of extras; track extra.headline; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 120" class="lg:last:odd:col-span-2">
              <article class="card relative flex h-full min-h-[27rem] flex-col overflow-hidden rounded-3 border border-line-strong bg-surface-1 p-6 sm:min-h-[32rem] sm:p-8" [class]="'is-' + extra.kind">
                <div class="pointer-events-none absolute inset-0" aria-hidden="true">
                  @switch (extra.kind) {
                    @case ('draw') {
                      <div class="rays"></div>
                    }
                    @case ('show') {
                      <div class="equalizer">
                        @for (bar of bars; track $index) {
                          <i [class.is-hot]="bar.hot" [style.animation-delay.ms]="bar.delay" [style.animation-duration.ms]="bar.duration"></i>
                        }
                      </div>
                    }
                    @case ('gift') {
                      <svg class="bow" viewBox="0 0 64 64" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
                        <path d="M8 22h48v10H8zM12 32h40v22a4 4 0 0 1-4 4H16a4 4 0 0 1-4-4zM32 22v36" />
                        <path d="M32 22c-4-10-16-12-16-5s10 5 16 5zm0 0c4-10 16-12 16-5s-10 5-16 5z" />
                      </svg>
                    }
                    @case ('ranking') {
                      <div class="places op-display"><span>2</span><span>1</span><span>3</span></div>
                    }
                  }
                  <div class="fade absolute inset-0"></div>
                </div>

                <p class="op-mono relative flex items-center justify-between gap-3 text-text-mute">
                  <span class="kind flex items-center gap-2"><span class="dot"></span>{{ labels[extra.kind] }}</span>
                  <span>{{ pad(index + 1) }} / {{ pad(extras.length) }}</span>
                </p>

                <h3 class="headline op-display relative mt-auto pt-40 text-[clamp(5rem,23vw,9rem)] lg:text-[clamp(6rem,11vw,12rem)]">{{ extra.headline }}</h3>
                <p class="relative mt-4 max-w-md text-pretty text-lg leading-relaxed text-fg/85 sm:text-xl">{{ extra.text }}</p>

                @if (extra.partner?.instagram; as handle) {
                  <a
                    [href]="instagram(handle)"
                    target="_blank"
                    rel="noopener noreferrer"
                    class="handle op-mono relative mt-6 inline-flex items-center gap-2 self-start rounded-1 border border-line-strong px-3.5 py-3 text-fg"
                    [attr.aria-label]="'Instagram de ' + extra.partner?.name + ' (abre em outra aba)'"
                    data-cursor
                  >
                    &#64;{{ handle }}
                    <svg viewBox="0 0 24 24" class="size-3.5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7 17 17 7M8 7h9v9" /></svg>
                  </a>
                }
              </article>
            </li>
          }
        </ul>
      </div>
    </section>
  `,
  styles: `
    /* A cor de destaque do cartão sai do tipo: laranja no sorteio, areia na atração e no brinde. */
    .is-draw {
      --accent: var(--color-brand);
    }

    .is-show,
    .is-gift,
    .is-ranking {
      --accent: var(--color-sand);
    }

    .card {
      transition: border-color 300ms;
    }

    .headline,
    .kind {
      color: var(--accent);
    }

    .dot {
      width: 6px;
      height: 6px;
      border-radius: 50%;
      background: var(--accent);
      animation: blink 1.4s ease-in-out infinite;
    }

    .handle {
      transition: border-color 300ms, color 300ms;
    }

    /* Escurece a base do cartão para o texto ler por cima do desenho. */
    .fade {
      background: linear-gradient(to bottom, transparent 25%, var(--color-surface-1) 72%);
    }

    /* Sorteio: raios de holofote girando devagar atrás do prêmio. */
    .rays {
      position: absolute;
      left: 50%;
      top: 34%;
      width: 180%;
      aspect-ratio: 1;
      margin: -90% 0 0 -90%;
      background: repeating-conic-gradient(from 0deg, rgb(255 106 26 / 0.26) 0 7deg, transparent 7deg 18deg);
      mask-image: radial-gradient(circle, #000 6%, transparent 62%);
      animation: spin 46s linear infinite;
    }

    /* Atração: equalizador tocando no alto do cartão. */
    .equalizer {
      position: absolute;
      inset: 4.5rem 1.5rem auto;
      display: flex;
      height: 46%;
      align-items: flex-end;
      gap: clamp(3px, 0.6vw, 7px);
    }

    .equalizer i {
      flex: 1;
      height: 100%;
      border-radius: 2px 2px 0 0;
      background: var(--color-sand);
      opacity: 0.5;
      transform: scaleY(0.12);
      transform-origin: bottom;
      animation: beat 900ms ease-in-out infinite alternate;
    }

    .equalizer i.is-hot {
      background: var(--color-brand);
      opacity: 0.9;
    }

    .bow {
      position: absolute;
      right: -8%;
      top: -6%;
      width: 62%;
      color: var(--color-sand);
      opacity: 0.35;
    }

    /* Ranking: os três lugares em contorno, o primeiro mais alto e em laranja. */
    .places {
      position: absolute;
      inset: 2.5rem 1.5rem auto auto;
      display: flex;
      align-items: flex-end;
      gap: 0.06em;
      font-size: clamp(9rem, 26vw, 20rem);
      line-height: 0.8;
      color: transparent;
      -webkit-text-stroke: 1.5px color-mix(in srgb, var(--color-sand) 55%, transparent);
    }

    .places span:nth-child(2) {
      font-size: 1.3em;
      -webkit-text-stroke-color: var(--color-brand);
    }

    @keyframes spin {
      to {
        transform: rotate(360deg);
      }
    }

    @keyframes beat {
      to {
        transform: scaleY(1);
      }
    }

    @keyframes blink {
      50% {
        opacity: 0.25;
      }
    }

    @media (hover: hover) {
      .card:hover {
        border-color: var(--accent);
      }

      .handle:hover {
        border-color: var(--accent);
        color: var(--accent);
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .rays,
      .dot {
        animation: none;
      }

      /* Parado, o equalizador vira uma onda fixa em vez de uma linha rasa. */
      .equalizer i {
        animation: none;
        transform: scaleY(0.55);
      }

      .equalizer i:nth-child(3n) {
        transform: scaleY(0.9);
      }

      .equalizer i:nth-child(4n) {
        transform: scaleY(0.3);
      }
    }
  `,
})
export class OpenExtras {
  protected readonly extras = EXTRAS;
  protected readonly labels = EXTRA_KIND_LABEL;
  protected readonly bars = BARS;
  protected readonly instagram = instagramUrl;

  protected pad(value: number): string {
    return String(value).padStart(2, '0');
  }
}
