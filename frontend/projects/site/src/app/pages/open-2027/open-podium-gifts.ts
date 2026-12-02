import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { PODIUM_BONUSES, PODIUM_GIFTS, PODIUM_PLACES, instagramUrl, podiumGiftsFor } from './open-data';

/**
 * Brindes do pódio: um degrau por colocação e, em cima de cada um, o que leva quem termina ali
 * (o prêmio em dinheiro do Open e os vales dos parceiros). No desktop os degraus formam o pódio
 * (2º, 1º, 3º); no celular vêm na ordem de chegada. Uma linha nova em PODIUM_GIFTS vira mais um
 * vale empilhado no degrau dela. O que vale para o pódio inteiro de uma categoria (PODIUM_BONUSES)
 * vira uma faixa abaixo dos degraus.
 */
@Component({
  selector: 'app-open-podium-gifts',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="overflow-hidden border-t border-line-strong" aria-labelledby="open-gifts-title">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Brindes do pódio</p>
        <h2 id="open-gifts-title" class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          Subiu no pódio, <span class="text-brand">levou mais.</span>
        </h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
          Além das medalhas, quem termina entre os três primeiros desce do pódio com prêmio em dinheiro no Open e um presente dos parceiros do torneio.
        </p>

        <ol class="mt-14 grid gap-12 lg:grid-cols-3 lg:items-end lg:gap-5">
          @for (step of steps; track step.place; let index = $index) {
            <li class="step flex flex-col gap-4 lg:flex-col-reverse lg:gap-5" [class]="'is-' + step.place">
              <div class="plinth flex items-end justify-between gap-4 border-b border-line-strong pb-3 lg:border-b-0 lg:pb-0">
                <span class="numeral op-display" aria-hidden="true">{{ step.place }}</span>
                <span class="op-mono pb-1 text-fg lg:pb-0">{{ step.label }}</span>
              </div>

              <ul class="flex flex-col gap-3">
                @for (gift of step.gifts; track gift.value + gift.text) {
                  <li nxReveal [nxRevealDelay]="index * 120">
                    <article class="ticket relative overflow-hidden rounded-3">
                      <div class="p-6">
                        <p class="op-mono flex items-center justify-between gap-3">
                          <span>{{ gift.partner ? 'Vale' : 'Prêmio' }}</span>
                          <span class="text-right">{{ gift.partner?.name ?? gift.scope }}</span>
                        </p>
                        <p class="value op-display mt-8 whitespace-nowrap text-[clamp(4.6rem,20vw,7rem)] lg:text-[clamp(4rem,7.4vw,7.5rem)]">{{ gift.value }}</p>
                        <p class="op-display mt-1 text-3xl sm:text-4xl">{{ gift.caption }}</p>
                      </div>
                      <div class="stub relative p-6 pt-5">
                        <p class="text-base leading-relaxed">{{ gift.text }}</p>
                        @if (gift.partner?.instagram; as handle) {
                          <a [href]="instagram(handle)" target="_blank" rel="noopener noreferrer" class="op-mono mt-3 inline-block underline underline-offset-4" data-cursor>&#64;{{ handle }}</a>
                        }
                      </div>
                    </article>
                  </li>
                }
              </ul>
            </li>
          }
        </ol>

        @if (bonuses.length) {
          <ul class="mt-12 flex flex-col gap-3 lg:mt-5">
            @for (bonus of bonuses; track bonus.headline) {
              <li nxReveal class="bonus flex flex-col gap-4 rounded-3 border border-line-strong bg-surface-1 p-6 sm:p-8 lg:flex-row lg:items-center lg:gap-10">
                <p class="op-mono shrink-0 text-sand">{{ bonus.scope }} · do 1º ao 3º lugar</p>
                <p class="op-display text-[clamp(2.6rem,9vw,4.5rem)] text-fg">{{ bonus.headline }}</p>
                <p class="max-w-md text-pretty text-base leading-relaxed text-text-mute lg:ml-auto">{{ bonus.text }}</p>
              </li>
            }
          </ul>
        }
      </div>
    </section>
  `,
  styles: `
    /* Cada degrau tem a cor do seu vale: laranja para o campeão, areia para o vice, escuro para o terceiro. */
    .is-1 {
      --ticket-bg: var(--color-brand);
      --ticket-fg: var(--color-on-brand);
      --ticket-value: var(--color-on-brand);
      --plinth-height: 16rem;
    }

    .is-2 {
      --ticket-bg: var(--color-sand);
      --ticket-fg: var(--color-on-brand);
      --ticket-value: var(--color-on-brand);
      --plinth-height: 12.5rem;
    }

    .is-3 {
      --ticket-bg: var(--color-surface-2);
      --ticket-fg: var(--color-fg);
      --ticket-value: var(--color-sand);
      --plinth-height: 9.5rem;
    }

    .ticket {
      background: var(--ticket-bg);
      color: var(--ticket-fg);
      transition: transform 500ms cubic-bezier(0.34, 1.56, 0.64, 1), box-shadow 500ms;
    }

    .value {
      color: var(--ticket-value);
    }

    /* O canhoto: linha picotada e um furo de cada lado, na cor do fundo da página. */
    .stub {
      border-top: 2px dashed color-mix(in srgb, var(--ticket-fg) 35%, transparent);
    }

    .stub::before,
    .stub::after {
      content: '';
      position: absolute;
      top: -13px;
      width: 24px;
      height: 24px;
      border-radius: 50%;
      background: var(--color-bg);
    }

    .stub::before {
      left: -12px;
    }

    .stub::after {
      right: -12px;
    }

    /* O vale do campeão brilha: uma faixa de luz atravessa de tempos em tempos. */
    .is-1 .ticket::after {
      content: '';
      position: absolute;
      inset: 0;
      background: linear-gradient(105deg, transparent 40%, rgb(255 255 255 / 0.45) 50%, transparent 60%);
      transform: translateX(-100%);
      animation: sheen 4.5s ease-in-out infinite;
      pointer-events: none;
    }

    @keyframes sheen {
      0%,
      55% {
        transform: translateX(-100%);
      }
      100% {
        transform: translateX(100%);
      }
    }

    .numeral {
      font-size: 4.5rem;
      color: var(--color-sand);
    }

    .is-1 .numeral {
      color: var(--color-brand);
    }

    .is-3 .numeral {
      color: var(--color-text-mute);
    }

    @media (min-width: 1024px) {
      .is-1 {
        order: 2;
      }

      .is-2 {
        order: 1;
      }

      .is-3 {
        order: 3;
      }

      /* O degrau: bloco com a altura da colocação e o numeral vazado dentro. */
      .plinth {
        height: var(--plinth-height);
        align-items: flex-end;
        overflow: hidden;
        border: 1px solid var(--color-line-strong);
        border-bottom: 0;
        border-radius: var(--radius-3) var(--radius-3) 0 0;
        background: linear-gradient(to bottom, var(--color-surface-1), transparent);
        padding: 1.25rem 1.5rem;
      }

      .numeral {
        align-self: flex-start;
        font-size: clamp(5rem, 9vw, 8.5rem);
      }
    }

    @media (hover: hover) {
      .ticket:hover {
        transform: translateY(-6px) rotate(-1.5deg);
        box-shadow: 0 30px 60px rgb(0 0 0 / 0.5);
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .is-1 .ticket::after {
        animation: none;
      }
    }
  `,
})
export class OpenPodiumGifts {
  protected readonly steps = PODIUM_PLACES.map((step) => ({ ...step, gifts: podiumGiftsFor(step.place, PODIUM_GIFTS) }));
  protected readonly bonuses = PODIUM_BONUSES;
  protected readonly instagram = instagramUrl;
}
