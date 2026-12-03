import { NgOptimizedImage } from '@angular/common';
import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { OPEN_CASH_PRIZES, type AttractionArt } from './open-data';
import { OpenSparks } from './open-sparks';
import { OpenTilt } from './open-tilt';

/** Arquivo que recorta os brilhos no contorno do anel (o mesmo da foto, na largura menor). */
const RING_MASK = 'url(img/home/anel-640.webp)';

/** Cintilações sobre as pedras: posição em % da foto, tamanho em % da largura e atraso. */
const RING_TWINKLES: readonly { readonly left: number; readonly top: number; readonly size: number; readonly delay: number }[] = [
  { left: 67, top: 8, size: 9, delay: 0 },
  { left: 19, top: 27, size: 7, delay: 900 },
  { left: 49, top: 21, size: 6, delay: 1700 },
  { left: 76, top: 29, size: 8, delay: 2500 },
  { left: 20, top: 54, size: 7, delay: 3300 },
  { left: 44, top: 75, size: 6, delay: 1300 },
];

const CONFETTI = Array.from({ length: 26 }, (_, index) => ({
  left: (index * 37) % 100,
  delay: (index * 173) % 2600,
  duration: 2200 + ((index * 311) % 1800),
  hot: index % 3 === 0,
}));

/** Gotas do espumante: saem do gargalo e caem em arco, cada uma para um lado e num tempo. */
const SPRAY = Array.from({ length: 18 }, (_, index) => ({
  dx: -90 + ((index * 53) % 180),
  rise: 70 + ((index * 37) % 90),
  delay: (index * 97) % 1300,
  size: 4 + (index % 3) * 2,
}));

const PUSHES: readonly { readonly title: string; readonly text: string }[] = [
  { title: 'Chaves publicadas', text: 'Sua chave saiu. Veja contra quem você estreia.' },
  { title: 'Chamada para a quadra', text: 'Seu jogo é o próximo na quadra central.' },
  { title: 'Vitória registrada', text: 'Você subiu no ranking nexaGO.' },
];

/** A arte de cada atração: o anel é foto; as demais são desenhadas em CSS, SVG e canvas. */
@Component({
  selector: 'app-open-attraction-art',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgOptimizedImage, OpenSparks, OpenTilt],
  host: { class: 'relative block size-full', 'aria-hidden': 'true' },
  template: `
    @switch (art()) {
      @case ('ring') {
        <!-- O palco fica parado e escuta o mouse (opTilt); quem inclina é a joia. A linha da grade tem
             a altura do palco, para a joia (80% dela) encolher junto quando o texto ocupa mais no celular. -->
        <div opTilt class="ring-stage grid size-full grid-rows-1 place-items-center">
          <div class="ring-glow absolute size-[70%] rounded-full"></div>
          <div class="op-tilt jewel">
            <img ngSrc="anel" ngSrcset="640w, 1280w" [loaderParams]="{ fallback: 1280 }" sizes="(min-width: 1024px) 480px, 70vw" width="1280" height="1170" alt="" class="size-full object-contain" />
            <span class="sheen sweep" [style.mask-image]="ringMask"></span>
            <span class="sheen spot" [style.mask-image]="ringMask"></span>
            @for (twinkle of ringTwinkles; track $index) {
              <span class="twinkle" [style.left.%]="twinkle.left" [style.top.%]="twinkle.top" [style.width.%]="twinkle.size" [style.animation-delay.ms]="twinkle.delay"></span>
            }
          </div>
          <p class="op-mono absolute bottom-[2%] text-sand">Campeão · 2027</p>
        </div>
      }
      @case ('sparks') {
        <div class="relative size-full overflow-hidden">
          <app-open-sparks mode="fountain" [active]="active()" />
          <p class="op-display absolute inset-x-0 bottom-[14%] text-center text-[clamp(5rem,16vw,13rem)] op-outline">Final</p>
        </div>
      }
      @case ('live') {
        <div class="relative size-full overflow-hidden rounded-2 border border-line-strong">
          <img ngSrc="match" ngSrcset="960w" [loaderParams]="{ fallback: 960 }" sizes="50vw" fill alt="" class="object-cover" />
          <div class="absolute inset-0 bg-black/30"></div>
          <p class="op-mono absolute left-4 top-4 flex items-center gap-2 rounded-1 bg-live px-2.5 py-1.5 text-fg">
            <span class="size-1.5 animate-pulse rounded-full bg-fg"></span>Ao vivo
          </p>
          <p class="op-mono absolute right-4 top-4 text-fg/80">Quadra central</p>
          <div class="absolute inset-x-4 bottom-4 flex items-stretch overflow-hidden rounded-1 bg-bg/90 backdrop-blur">
            <p class="op-mono flex flex-1 items-center justify-between gap-3 px-3 py-3 text-fg">Dupla A<span class="op-display text-3xl text-sand">20</span></p>
            <p class="op-mono grid place-items-center bg-brand px-3 text-on-brand">Set 3</p>
            <p class="op-mono flex flex-1 items-center justify-between gap-3 px-3 py-3 text-fg"><span class="op-display text-3xl text-sand">19</span>Dupla B</p>
          </div>
        </div>
      }
      @case ('prize') {
        <div class="flex size-full flex-col justify-center">
          <p class="op-mono text-sand">1º lugar</p>
          <p class="op-display text-[clamp(5rem,15vw,13rem)] text-brand">{{ prizes[1] }}</p>
          <div class="mt-4 flex gap-10 border-t border-line-strong pt-5">
            <div>
              <p class="op-mono text-text-mute">2º lugar</p>
              <p class="op-display mt-1 text-5xl text-fg sm:text-6xl">{{ prizes[2] }}</p>
            </div>
            <div>
              <p class="op-mono text-text-mute">3º lugar</p>
              <p class="op-display mt-1 text-5xl text-fg sm:text-6xl">{{ prizes[3] }}</p>
            </div>
          </div>
        </div>
      }
      @case ('podium') {
        <div class="relative flex size-full items-end justify-center gap-3 overflow-hidden" [class.is-active]="active()">
          @for (piece of confetti; track $index) {
            <span
              class="confetti"
              [class.bg-brand]="piece.hot"
              [class.bg-sand]="!piece.hot"
              [style.left.%]="piece.left"
              [style.animation-delay.ms]="piece.delay"
              [style.animation-duration.ms]="piece.duration"
            ></span>
          }
          <div class="step h-[42%] w-[26%] bg-surface-2"><span class="op-display text-6xl text-text-mute">2</span></div>
          <div class="step relative h-[58%] w-[26%] bg-sand [transition-delay:120ms]">
            <span class="op-display text-8xl text-on-brand">1</span>
            <!-- O espumante do pódio: a garrafa em cima do degrau do campeão e o jato. -->
            <div class="bottle absolute bottom-full left-1/2 w-[34%]">
              <svg viewBox="0 0 40 110" class="w-full text-sand" fill="currentColor">
                <path d="M16 0h8v8h-8zM15 10h10v20c0 8 9 12 9 24v50a6 6 0 0 1-6 6H12a6 6 0 0 1-6-6V54c0-12 9-16 9-24z" />
                <path d="M6 66h28v20H6z" fill="var(--color-brand)" />
              </svg>
              @for (drop of spray; track $index) {
                <span
                  class="drop"
                  [style.--dx]="drop.dx + 'px'"
                  [style.--rise]="drop.rise + 'px'"
                  [style.width.px]="drop.size"
                  [style.height.px]="drop.size"
                  [style.animation-delay.ms]="drop.delay"
                ></span>
              }
            </div>
          </div>
          <div class="step h-[30%] w-[26%] bg-surface-2 [transition-delay:240ms]"><span class="op-display text-6xl text-text-mute">3</span></div>
        </div>
      }
      @case ('app') {
        <!-- A caixa mede a altura da célula (container query): no celular baixo os avisos encolhem e,
             se ainda não couberem, ficam só os mais recentes, sem invadir o título. -->
        <div class="push-box size-full" [class.is-active]="active()">
          <div class="push-list flex size-full flex-col justify-center gap-3">
            @for (push of pushes; track push.title; let index = $index) {
              <div class="push rounded-3 border border-line-strong bg-surface-1 p-4" [style.transition-delay.ms]="index * 160">
                <p class="op-mono flex items-center gap-2 text-brand"><span class="size-1.5 rounded-full bg-brand"></span>nexaGO · agora</p>
                <p class="push-title mt-2 font-display text-lg font-700 text-fg">{{ push.title }}</p>
                <p class="push-text mt-0.5 text-sm text-text-mute">{{ push.text }}</p>
              </div>
            }
          </div>
        </div>
      }
    }
  `,
  styles: `
    /* Halo atrás do anel: o mesmo brilho laranja dos cartões de categorias, que segue o ponteiro. */
    .ring-glow {
      background: radial-gradient(circle at var(--glow-x, 50%) var(--glow-y, 50%), rgba(255, 106, 26, 0.34), transparent 62%);
      filter: blur(20px);
    }

    /* Não se chama ring: esse nome é utilitário do Tailwind e desenha um contorno de 1px. */
    .jewel {
      position: relative;
      /* A altura manda; o teto em vw segura a largura dentro do palco no celular. */
      height: min(80%, 520px, 72vw);
      aspect-ratio: 1280 / 1170;
      filter: drop-shadow(0 28px 40px rgba(0, 0, 0, 0.6));
    }

    /* Brilhos recortados no contorno do anel (a máscara é a própria foto). */
    .sheen {
      position: absolute;
      inset: 0;
      mask-position: center;
      mask-repeat: no-repeat;
      mask-size: contain;
      pointer-events: none;
    }

    /* Faixa de luz que atravessa o metal de tempos em tempos; funciona sem mouse. É quente (a cor
       do refletor do hero) porque luz branca não aparece sobre as pedras, que já são brancas. */
    .sweep {
      background: linear-gradient(115deg, transparent 45%, rgba(255, 176, 96, 0.6) 50%, transparent 55%) no-repeat;
      background-size: 300% 100%;
      background-position: 150% 0;
      animation: ring-sweep 5200ms cubic-bezier(0.65, 0, 0.35, 1) infinite;
    }

    /* Reflexo que segue o ponteiro, pelas variáveis que a opTilt escreve no palco. */
    .spot {
      background: radial-gradient(circle at var(--glow-x, 50%) var(--glow-y, 50%), rgba(255, 176, 96, 0.55), transparent 45%);
      opacity: 0;
      transition: opacity 400ms;
    }

    .twinkle {
      position: absolute;
      aspect-ratio: 1;
      background: #fff;
      clip-path: polygon(50% 0, 56% 44%, 100% 50%, 56% 56%, 50% 100%, 44% 56%, 0 50%, 44% 44%);
      opacity: 0;
      pointer-events: none;
      transform: translate(-50%, -50%) scale(0.2);
      animation: ring-twinkle 4200ms ease-in-out infinite;
    }

    @media (hover: hover) and (pointer: fine) {
      .ring-stage:hover .spot {
        opacity: 1;
      }
    }

    @keyframes ring-sweep {
      0%,
      35% {
        background-position: 150% 0;
      }
      75%,
      100% {
        background-position: -50% 0;
      }
    }

    @keyframes ring-twinkle {
      0%,
      70%,
      100% {
        opacity: 0;
        transform: translate(-50%, -50%) scale(0.2) rotate(0deg);
      }
      85% {
        opacity: 1;
        transform: translate(-50%, -50%) scale(1) rotate(45deg);
      }
    }

    .step {
      display: grid;
      place-items: center;
      transform: scaleY(0);
      transform-origin: bottom;
      transition: transform 900ms cubic-bezier(0.19, 1, 0.22, 1);
    }

    .is-active .step {
      transform: none;
    }

    .confetti {
      position: absolute;
      top: -6%;
      width: 8px;
      height: 14px;
      opacity: 0;
    }

    .is-active .confetti {
      animation: confetti-fall linear infinite;
    }

    @keyframes confetti-fall {
      0% {
        opacity: 1;
        transform: translateY(0) rotate(0deg);
      }
      100% {
        opacity: 1;
        transform: translateY(70vh) rotate(540deg);
      }
    }

    .bottle {
      transform: translateX(-50%);
    }

    .drop {
      position: absolute;
      left: 50%;
      top: 0;
      border-radius: 50%;
      background: var(--color-sand);
      opacity: 0;
    }

    .is-active .drop {
      animation: spray 1300ms cubic-bezier(0.2, 0.7, 0.4, 1) infinite;
    }

    @keyframes spray {
      0% {
        opacity: 1;
        transform: translate(-50%, 0) scale(0.6);
      }
      55% {
        opacity: 1;
        transform: translate(calc(-50% + var(--dx) * 0.7), calc(var(--rise) * -1)) scale(1);
      }
      100% {
        opacity: 0;
        transform: translate(calc(-50% + var(--dx)), calc(var(--rise) * -0.35)) scale(0.8);
      }
    }

    .push {
      opacity: 0;
      transform: translateY(26px) scale(0.96);
      transition: opacity 600ms, transform 700ms cubic-bezier(0.34, 1.56, 0.64, 1);
    }

    .is-active .push {
      opacity: 1;
      transform: none;
    }

    .push-box {
      container-type: size;
    }

    /* Três avisos cheios pedem uns 400px; abaixo disso encolhem. */
    @container (max-height: 400px) {
      .push-list {
        gap: 0.5rem;
      }

      .push {
        padding: 0.75rem 1rem;
      }

      .push-title {
        margin-top: 0.25rem;
        font-size: 1rem;
      }

      .push-text {
        font-size: 0.8125rem;
      }
    }

    /* Nem encolhidos cabem três: sai o mais antigo, e depois o do meio. */
    @container (max-height: 290px) {
      .push:first-child {
        display: none;
      }
    }

    @container (max-height: 190px) {
      .push:nth-child(2) {
        display: none;
      }
    }

    /* Celular muito baixo (ex.: 320x568): sem espaço nem para um, o texto da atração fica sozinho. */
    @container (max-height: 90px) {
      .push:last-child {
        display: none;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .step,
      .push {
        opacity: 1;
        transform: none;
      }

      /* O anel fica parado: sem faixa de luz, sem cintilação e sem inclinar nem refletir com o mouse. */
      .sweep,
      .twinkle {
        animation: none;
      }

      .jewel {
        transform: none;
      }

      .ring-stage:hover .spot {
        opacity: 0;
      }

      .ring-glow {
        --glow-x: 50%;
        --glow-y: 50%;
      }
    }
  `,
})
export class OpenAttractionArt {
  readonly art = input.required<AttractionArt>();
  /** O painel desta arte está em cena. */
  readonly active = input(false);

  protected readonly ringMask = RING_MASK;
  protected readonly ringTwinkles = RING_TWINKLES;
  protected readonly confetti = CONFETTI;
  protected readonly pushes = PUSHES;
  protected readonly prizes = OPEN_CASH_PRIZES;
  protected readonly spray = SPRAY;
}
