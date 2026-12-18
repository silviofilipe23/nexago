import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { SidebarRailService } from './sidebar-rail.service';

/**
 * Etiqueta com o nome do item no menu recolhido. Mora no shell, e não dentro da sidebar,
 * porque a rolagem da sidebar cortaria o que saísse dela. Decorativa: o rótulo de verdade
 * segue no item (escondido só da vista), por isso `aria-hidden`.
 */
@Component({
  selector: 'nx-rail-tip',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (rail.tip(); as tip) {
      <div class="nx-rail-tip" aria-hidden="true" [style.top.px]="tip.top" [style.left.px]="tip.left">{{ tip.text }}</div>
    }
  `,
  styles: `
    :host {
      display: contents;
    }
    /* Posicionada em coordenadas da janela (top/left inline), centrada na altura do item. */
    .nx-rail-tip {
      position: fixed;
      z-index: 70;
      transform: translateY(-50%);
      max-width: 260px;
      padding: 6px 10px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line-strong);
      background: var(--nx-surface-2);
      box-shadow: 0 10px 28px rgba(0, 0, 0, 0.45);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
      pointer-events: none;
    }
    @media (prefers-reduced-motion: no-preference) {
      .nx-rail-tip {
        animation: nx-rail-tip-in var(--nx-d-fast) var(--nx-ease-out);
      }
    }
    @keyframes nx-rail-tip-in {
      from {
        opacity: 0;
      }
      to {
        opacity: 1;
      }
    }
  `,
})
export class RailTipComponent {
  protected readonly rail = inject(SidebarRailService);
}
