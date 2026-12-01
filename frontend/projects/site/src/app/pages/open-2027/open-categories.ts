import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RevealDirective } from '../../shared/reveal.directive';
import { CATEGORIES, FORMAT_STEPS } from './open-data';

const MAX_TILT_DEG = 7;

/**
 * As quatro categorias, em bloco claro (areia) para quebrar a noite da página. Os cartões
 * inclinam na direção do ponteiro; o formato do torneio vem embaixo, em quatro passos.
 */
@Component({
  selector: 'app-open-categories',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective],
  host: { class: 'block' },
  template: `
    <section class="bg-sand text-on-brand">
      <div class="mx-auto max-w-[92rem] px-5 py-20 sm:px-8 sm:py-28">
        <p class="op-mono">Categorias</p>
        <h2 class="op-display mt-5 text-[clamp(3.4rem,11vw,10rem)]">Escolha a sua <span class="text-brand-dark">areia.</span></h2>
        <p class="mt-6 max-w-2xl text-pretty text-lg leading-relaxed text-on-brand/75 sm:text-xl">
          Quatro categorias, com no máximo 16 duplas em cada. Cada atleta joga uma só, e o nível vale o que está no seu perfil
          de vôlei de praia no app.
        </p>

        <ul class="mt-12 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          @for (category of categories; track category.name + category.gender; let index = $index) {
            <li nxReveal [nxRevealDelay]="index * 90" class="tilt-wrap">
              <article class="tilt flex h-full flex-col rounded-3 bg-on-brand p-6 text-fg" (pointermove)="tilt($event)" (pointerleave)="reset($event)" data-cursor>
                <p class="op-mono flex items-center justify-between text-sand">
                  <span>{{ category.open ? 'Prêmio em dinheiro' : 'Porta de entrada' }}</span>
                  <span>16 duplas</span>
                </p>
                <h3 class="op-display mt-10 text-7xl">{{ category.name }}</h3>
                <p class="op-display text-5xl text-brand">{{ category.gender }}</p>
                <p class="mt-6 text-base text-fg/80">{{ category.level }}</p>
                <p class="mt-auto border-t border-line-strong pt-4 text-sm font-600 text-sand">{{ category.prize }}</p>
                <p class="mt-2 text-sm text-text-mute">{{ category.note }}</p>
              </article>
            </li>
          }
        </ul>

        <div class="mt-16 border-t border-on-brand/25 pt-8">
          <p class="op-mono">Como é o torneio</p>
          <ol class="mt-6 grid gap-x-6 gap-y-8 sm:grid-cols-2 lg:grid-cols-4">
            @for (step of steps; track step; let index = $index) {
              <li nxReveal [nxRevealDelay]="index * 110">
                <p class="op-display text-6xl text-brand-dark tabular-nums">0{{ index + 1 }}</p>
                <p class="op-display mt-2 text-4xl">{{ step }}</p>
              </li>
            }
          </ol>
          <p class="mt-8 max-w-2xl text-pretty text-base leading-relaxed text-on-brand/75 sm:text-lg">
            No grupo todo mundo joga contra todo mundo, em set único de 21 pontos: são pelo menos três jogos para cada dupla.
            Os dois melhores de cada grupo seguem para o mata-mata, em melhor de três sets.
          </p>
        </div>
      </div>
    </section>
  `,
  styles: `
    .tilt-wrap {
      perspective: 900px;
    }

    .tilt {
      transform: rotateX(var(--tilt-x, 0deg)) rotateY(var(--tilt-y, 0deg));
      transition: transform 500ms cubic-bezier(0.22, 1, 0.36, 1), box-shadow 500ms;
      background-image: radial-gradient(circle at var(--glow-x, 50%) var(--glow-y, 0%), rgba(255, 106, 26, 0.22), transparent 55%);
    }

    .tilt:hover {
      box-shadow: 0 30px 60px rgba(10, 10, 10, 0.35);
    }
  `,
})
export class OpenCategories {
  protected readonly categories = CATEGORIES;
  protected readonly steps = FORMAT_STEPS;

  protected tilt(event: PointerEvent): void {
    if (event.pointerType !== 'mouse') return;
    const card = event.currentTarget as HTMLElement;
    const box = card.getBoundingClientRect();
    const x = (event.clientX - box.left) / box.width;
    const y = (event.clientY - box.top) / box.height;
    card.style.setProperty('--tilt-x', `${(0.5 - y) * MAX_TILT_DEG * 2}deg`);
    card.style.setProperty('--tilt-y', `${(x - 0.5) * MAX_TILT_DEG * 2}deg`);
    card.style.setProperty('--glow-x', `${x * 100}%`);
    card.style.setProperty('--glow-y', `${y * 100}%`);
  }

  protected reset(event: PointerEvent): void {
    const card = event.currentTarget as HTMLElement;
    card.style.removeProperty('--tilt-x');
    card.style.removeProperty('--tilt-y');
  }
}
