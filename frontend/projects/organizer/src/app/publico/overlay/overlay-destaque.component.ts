import { ChangeDetectionStrategy, Component, effect, input, signal } from '@angular/core';
import type { OverlayDestaqueView } from './overlay-voto';

/** Destaque eleito (V3): faixa no centro de baixo, só depois do anúncio. Quando e por quanto
 *  tempo é decisão do overlay-page; aqui só a faixa e a saída animada. */
@Component({
  selector: 'og-overlay-destaque',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (shown(); as v) {
      <aside class="card" [class.card--out]="leaving()" role="complementary" aria-label="Destaque eleito">
        <div class="star" aria-hidden="true">
          <svg width="52" height="52" viewBox="0 0 24 24" fill="currentColor">
            <path d="M12 3l2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8 6.6 19.7l1.1-6.1L3.2 9.4l6.1-.8z"></path>
          </svg>
        </div>
        <div class="copy">
          <span class="kicker">{{ v.awardLabel }}</span>
          @for (name of v.names; track $index) {
            <strong class="name" [class.name--stack]="v.sharedPrize">{{ name }}</strong>
          }
          <span class="sub">{{ v.teamLabel ? v.categoryName + ' · ' + v.teamLabel : v.categoryName }}</span>
          <div class="tags">
            @if (v.prizeText) {
              <span class="tag tag--prize">{{ v.prizeText }}</span>
            }
            @if (v.sharedPrize) {
              <span class="tag tag--done">Prêmio dividido</span>
            } @else if (v.pct != null) {
              <span class="tag tag--done">Eleito por votação · {{ v.pct }}% dos pontos</span>
            }
          </div>
        </div>
      </aside>
    }
  `,
  styles: `
    :host {
      position: fixed;
      left: 50%;
      bottom: 168px;
      z-index: 20;
      display: block;
      transform: translateX(-50%);
      pointer-events: none;
      font-family: var(--nx-font-ui, 'Inter', system-ui, sans-serif);
      color: #f4f4f5;
    }
    .card {
      display: flex;
      align-items: center;
      gap: 32px;
      width: 1160px;
      box-sizing: border-box;
      padding: 36px 44px;
      border-radius: 28px;
      border: 2px solid rgba(255, 201, 74, 0.7);
      background: #15120a;
      box-shadow: 0 24px 64px rgba(0, 0, 0, 0.5);
      animation: destaque-in 0.7s cubic-bezier(0.22, 1, 0.36, 1) both;
    }
    .card--out {
      animation: destaque-out 0.5s cubic-bezier(0.4, 0, 1, 1) both;
    }
    @keyframes destaque-in {
      from {
        opacity: 0;
        transform: translateY(40px) scale(0.97);
      }
      to {
        opacity: 1;
        transform: none;
      }
    }
    @keyframes destaque-out {
      to {
        opacity: 0;
        transform: translateY(40px);
      }
    }
    .star {
      flex: none;
      display: grid;
      place-items: center;
      width: 128px;
      height: 128px;
      border-radius: 24px;
      background: rgba(255, 201, 74, 0.14);
      color: #ffc94a;
    }
    .copy {
      display: flex;
      flex-direction: column;
      gap: 10px;
      min-width: 0;
    }
    .kicker {
      color: #ffc94a;
      font-family: var(--nx-font-mono, 'JetBrains Mono', ui-monospace, monospace);
      font-size: 18px;
      font-weight: 700;
      letter-spacing: 0.14em;
      text-transform: uppercase;
    }
    .name {
      font-family: var(--nx-font-display, 'Sora', system-ui, sans-serif);
      font-size: 68px;
      font-weight: 800;
      line-height: 1.05;
      letter-spacing: -0.02em;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .name--stack {
      font-size: 48px;
    }
    .sub {
      color: rgba(244, 244, 245, 0.8);
      font-size: 24px;
    }
    .tags {
      display: flex;
      flex-wrap: wrap;
      gap: 12px;
      margin-top: 4px;
    }
    .tag {
      padding: 8px 18px;
      border-radius: 999px;
      font-size: 20px;
      font-weight: 700;
      white-space: nowrap;
    }
    .tag--prize {
      background: rgba(255, 106, 26, 0.16);
      color: #ff8a4a;
    }
    .tag--done {
      background: rgba(255, 201, 74, 0.14);
      color: #ffc94a;
    }
    @media (prefers-reduced-motion: reduce) {
      .card,
      .card--out {
        animation: none;
      }
    }
  `,
})
export class OverlayDestaqueComponent {
  /** Faixa calculada pela página (`overlayDestaqueView`); `null` = fora do ar. */
  readonly view = input<OverlayDestaqueView | null>(null);

  /** Última faixa no ar: a saída anima com ela depois que a página já soltou o `view`. */
  protected readonly shown = signal<OverlayDestaqueView | null>(null);
  protected readonly leaving = signal(false);

  constructor() {
    effect((onCleanup) => {
      const v = this.view();
      if (v) {
        this.leaving.set(false);
        this.shown.set(v);
        return;
      }
      if (!this.shown()) return;
      this.leaving.set(true);
      const t = setTimeout(() => {
        this.shown.set(null);
        this.leaving.set(false);
      }, 500);
      onCleanup(() => clearTimeout(t));
    });
  }
}
