import { ChangeDetectionStrategy, Component, ViewEncapsulation, inject } from '@angular/core';
import { SidebarRailService } from './sidebar-rail.service';

/**
 * Item de menu no trilho (menu recolhido): ao passar o mouse ou focar pelo teclado, o ícone dá
 * um leve salto e o fundo acende devagar. Só vale com o menu recolhido — aberto, o item tem
 * rótulo e não precisa chamar atenção.
 *
 * Vai como atributo no próprio item (`<a class="nav-item" nxRailItem …>`): o conteúdo é projetado
 * como está, e o ícone tem de ser o primeiro filho do item, como já é nos três painéis.
 *
 * `ViewEncapsulation.None` de propósito: o estilo é da lib e precisa alcançar o ícone de cada
 * portal (`ct-icon`, `og-icon`, `ar-icon`). Tudo fica preso à classe `nx-rail-item`, que só
 * existe com o menu recolhido.
 */
@Component({
  selector: '[nxRailItem]',
  changeDetection: ChangeDetectionStrategy.OnPush,
  encapsulation: ViewEncapsulation.None,
  template: '<ng-content />',
  host: { '[class.nx-rail-item]': 'rail.active()' },
  styles: `
    /* Quem pediu menos movimento no sistema fica com o hover de sempre, sem salto nem fade. */
    @media (prefers-reduced-motion: no-preference) {
      .nx-rail-item {
        transition:
          background-color var(--nx-d-fast) var(--nx-ease-out),
          color var(--nx-d-fast) var(--nx-ease-out);
      }

      .nx-rail-item > :first-child {
        transition: transform var(--nx-d-base) cubic-bezier(0.34, 1.56, 0.64, 1);
      }

      .nx-rail-item:hover > :first-child,
      .nx-rail-item:focus-visible > :first-child {
        transform: translateY(-1px) scale(1.14);
      }

      /* O clique afunda o ícone, e a volta usa a mesma mola. */
      .nx-rail-item:active > :first-child {
        transform: scale(0.92);
        transition-duration: var(--nx-d-fast);
      }
    }
  `,
})
export class RailItemComponent {
  protected readonly rail = inject(SidebarRailService);
}
