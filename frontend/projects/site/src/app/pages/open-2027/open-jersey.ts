import { ChangeDetectionStrategy, Component, computed, signal } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { JERSEY_NAME_MAX, jerseyName, jerseyNumber } from './open-data';

const DEFAULT_NAME = 'SEU NOME';
const DEFAULT_NUMBER = '10';
const MAX_TURN_DEG = 16;

/** Contorno da regata a partir da gola: a frente tem a gola mais cavada que as costas. */
const BODY_REST = 'l44 16c-6 44 6 84 44 112v292c0 11-9 20-20 20H60c-11 0-20-9-20-20V148c38-28 50-68 44-112z';
const COLLAR_BACK = 'M128 20c18 26 42 38 72 38s54-12 72-38';
const COLLAR_FRONT = 'M128 20c12 46 38 66 72 66s60-20 72-66';

interface JerseySide {
  readonly id: 'front' | 'back';
  readonly label: string;
  readonly collar: string;
  readonly body: string;
}

const SIDES: readonly JerseySide[] = [
  { id: 'front', label: 'Frente', collar: COLLAR_FRONT, body: COLLAR_FRONT + BODY_REST },
  { id: 'back', label: 'Costas', collar: COLLAR_BACK, body: COLLAR_BACK + BODY_REST },
];

/**
 * O uniforme com nome e número, para o atleta se ver nele: frente e costas da regata, com o que
 * ele digita (o número na frente; nome e número nas costas). A arte é ilustrativa (o desenho final do uniforme ainda não saiu) e a página diz isso.
 */
@Component({
  selector: 'app-open-jersey',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="overflow-hidden border-t border-line-strong">
      <div class="mx-auto grid max-w-[92rem] gap-12 px-5 py-20 sm:px-8 sm:py-28 lg:grid-cols-2 lg:items-center">
        <div nxReveal>
          <p class="op-mono text-sand">Uniforme oficial</p>
          <h2 class="op-display mt-5 text-[clamp(3.4rem,9.5vw,9rem)] text-fg">Seu nome <span class="text-brand">nas costas.</span></h2>
          <p class="mt-6 max-w-xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
            Toda dupla joga com o uniforme do torneio, com nome e número de cada atleta. No masculino, regata e shorts. No
            feminino, cada atleta monta o seu: top, regata ou manga longa, com shorts ou legging.
          </p>

          <div class="mt-9 grid max-w-md grid-cols-[1fr_6.5rem] gap-3">
            <label class="block">
              <span class="op-mono text-text-mute">Seu nome</span>
              <input
                class="field mt-2"
                type="text"
                autocomplete="off"
                autocapitalize="characters"
                placeholder="Como você quer nas costas"
                [attr.maxlength]="nameMax"
                [value]="name()"
                (input)="onName($event)"
                data-cursor
              />
            </label>
            <label class="block">
              <span class="op-mono text-text-mute">Número</span>
              <input class="field mt-2 text-center" type="text" inputmode="numeric" autocomplete="off" placeholder="10" maxlength="2" [value]="number()" (input)="onNumber($event)" data-cursor />
            </label>
          </div>
          <p class="op-mono mt-4 text-text-dim">Arte ilustrativa. O desenho oficial sai em breve.</p>
        </div>

        <!-- Frente e costas lado a lado: o que o atleta digita aparece nas duas (o número na frente,
             nome e número nas costas). As duas viram juntas com o mouse. -->
        <div class="jersey-stage relative mx-auto grid w-full max-w-2xl grid-cols-2 gap-4 sm:gap-8" (pointermove)="turn($event)" (pointerleave)="turnY.set(0)">
          <div class="glow absolute inset-[8%] rounded-full" aria-hidden="true"></div>
          @for (side of sides; track side.id) {
            <figure class="relative">
              <svg class="jersey w-full" viewBox="0 0 400 480" role="img" [attr.aria-label]="side.id === 'front' ? 'Frente da regata com o número ' + shownNumber() : 'Costas da regata com ' + shownName() + ' e o número ' + shownNumber()" [style.transform]="'rotateY(' + turnY() + 'deg)'">
                <defs>
                  <linearGradient [attr.id]="'op-jersey-body-' + side.id" x1="0" y1="0" x2="1" y2="1">
                    <stop offset="0" stop-color="#1b1b1f" />
                    <stop offset="1" stop-color="#0b0b0c" />
                  </linearGradient>
                </defs>
                <path [attr.d]="side.body" [attr.fill]="'url(#op-jersey-body-' + side.id + ')'" stroke="var(--color-brand)" stroke-width="5" stroke-linejoin="round" />
                <path [attr.d]="side.collar" fill="none" stroke="var(--color-sand)" stroke-width="5" stroke-linecap="round" />
                <path d="M40 392h320" stroke="var(--color-brand)" stroke-width="14" opacity="0.9" />
                <path d="M40 412h320" stroke="var(--color-sand)" stroke-width="3" opacity="0.7" />
                @if (side.id === 'front') {
                  <text x="200" y="270" text-anchor="middle" class="jersey-number is-front">{{ shownNumber() }}</text>
                } @else {
                  <text x="200" y="150" text-anchor="middle" class="jersey-name" [attr.textLength]="nameLength()" lengthAdjust="spacingAndGlyphs">{{ shownName() }}</text>
                  <text x="200" y="350" text-anchor="middle" class="jersey-number">{{ shownNumber() }}</text>
                }
                <text x="200" y="448" text-anchor="middle" class="jersey-tag">nexaGO Open 2027</text>
              </svg>
              <figcaption class="op-mono mt-4 text-center text-text-mute">{{ side.label }}</figcaption>
            </figure>
          }
        </div>
      </div>
    </section>
  `,
  styles: `
    .field {
      display: block;
      width: 100%;
      border: 1px solid var(--color-line-strong);
      border-radius: var(--radius-1);
      background: var(--color-surface-1);
      padding: 0.85rem 1rem;
      color: var(--color-fg);
      font-family: var(--font-athletic);
      font-size: 1.15rem;
      font-weight: 800;
      text-transform: uppercase;
      transition: border-color 200ms, box-shadow 200ms;
    }

    .field::placeholder {
      color: var(--color-text-dim);
      font-family: var(--font-sans);
      font-size: 0.9rem;
      font-weight: 400;
      text-transform: none;
    }

    .field:focus {
      outline: none;
      border-color: var(--color-brand);
      box-shadow: 0 0 0 3px var(--color-brand-tint);
    }

    .jersey-stage {
      perspective: 1000px;
    }

    .jersey {
      transition: transform 500ms cubic-bezier(0.22, 1, 0.36, 1);
      filter: drop-shadow(0 40px 50px rgba(0, 0, 0, 0.6));
    }

    .glow {
      background: radial-gradient(circle, rgba(255, 106, 26, 0.35), transparent 65%);
      filter: blur(30px);
    }

    .jersey-name {
      fill: var(--color-sand);
      font-family: var(--font-athletic);
      font-size: 40px;
      font-weight: 900;
      font-stretch: 75%;
      letter-spacing: 0.04em;
    }

    .jersey-number {
      fill: var(--color-fg);
      font-family: var(--font-athletic);
      font-size: 210px;
      font-weight: 900;
      font-stretch: 62%;
    }

    /* Na frente o número é menor, no peito. */
    .jersey-number.is-front {
      font-size: 120px;
    }

    .jersey-tag {
      fill: var(--color-text-mute);
      font-family: var(--font-mono);
      font-size: 11px;
      letter-spacing: 0.24em;
      text-transform: uppercase;
    }
  `,
})
export class OpenJersey {
  protected readonly sides = SIDES;
  protected readonly nameMax = JERSEY_NAME_MAX;
  protected readonly name = signal('');
  protected readonly number = signal('');
  protected readonly turnY = signal(0);

  protected readonly shownName = computed(() => this.name().trim() || DEFAULT_NAME);
  protected readonly shownNumber = computed(() => this.number() || DEFAULT_NUMBER);
  /** Nome comprido aperta para caber entre as cavas; nome curto fica no tamanho natural. */
  protected readonly nameLength = computed(() => (this.shownName().length > 8 ? 230 : null));

  protected onName(event: Event): void {
    const input = event.target as HTMLInputElement;
    const clean = jerseyName(input.value);
    input.value = clean;
    this.name.set(clean);
  }

  protected onNumber(event: Event): void {
    const input = event.target as HTMLInputElement;
    const clean = jerseyNumber(input.value);
    input.value = clean;
    this.number.set(clean);
  }

  protected turn(event: PointerEvent): void {
    if (event.pointerType !== 'mouse') return;
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
    this.turnY.set(((event.clientX - box.left) / box.width - 0.5) * MAX_TURN_DEG * 2);
  }
}
