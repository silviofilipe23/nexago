import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { DRAW_RULES, MAIN_DRAW_TEAMS } from './open-data';

/**
 * Quem entra na chave principal: 16 duplas por categoria e, no Open, o qualify que vale 4 vagas
 * quando as inscrições passam disso. Três cartões (DRAW_RULES); o do qualify leva o destaque laranja.
 */
@Component({
  selector: 'app-open-draw',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="border-t border-line-strong" aria-labelledby="open-draw-title">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono text-sand">Chave principal</p>
        <h2 id="open-draw-title" class="op-display mt-5 text-[clamp(3.4rem,10vw,9.5rem)] text-fg">
          Só {{ teams }} duplas <span class="text-brand">por chave.</span>
        </h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-text-mute sm:text-xl">
          O evento principal tem no máximo {{ teams }} duplas em cada categoria. No Open, se as inscrições passarem disso, o
          qualify entra automaticamente.
        </p>

        <ul class="mt-12 grid gap-4 lg:grid-cols-3">
          @for (rule of rules; track rule.kind; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 110" class="rule flex flex-col rounded-3 border border-line-strong bg-surface-1 p-6 sm:p-8" [class.is-hot]="rule.kind === 'qualify'">
              <p class="op-mono text-sand">{{ rule.tag }}</p>
              <p class="op-display mt-8 text-[clamp(5rem,9vw,8.5rem)] tabular-nums" [class.text-brand]="rule.kind === 'qualify'" [class.text-fg]="rule.kind !== 'qualify'">
                {{ rule.figure }}
              </p>
              <h3 class="op-display mt-2 text-[clamp(2rem,3.2vw,2.8rem)] text-sand">{{ rule.title }}</h3>
              <p class="mt-4 text-pretty text-base leading-relaxed text-text-mute sm:text-lg">{{ rule.text }}</p>
            </li>
          }
        </ul>
      </div>
    </section>
  `,
  styles: `
    .rule {
      transition: border-color 300ms, opacity 550ms var(--ease-out), transform 500ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .rule.is-hot {
      border-color: var(--color-brand);
    }
  `,
})
export class OpenDraw {
  protected readonly rules = DRAW_RULES;
  protected readonly teams = MAIN_DRAW_TEAMS;
}
