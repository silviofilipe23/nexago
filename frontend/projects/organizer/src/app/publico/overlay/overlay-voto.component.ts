import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { shareQrSvgDataUrl } from '../../painel/data/share-qr';
import type { OverlayVotoView } from './overlay-voto';

/** Chamada da votação do destaque (V1 aberta, V2 reta final), no canto superior direito — o
 *  mesmo canto da doação, por isso o ciclo da página nunca põe as duas juntas.
 *
 *  Só visual + QR: quando entra é decisão do overlay-page. Guarda a última chamada exibida
 *  para a saída animada não piscar vazia. */
@Component({
  selector: 'og-overlay-voto',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (visible() && shown(); as v) {
      <aside
        class="card"
        [class.card--final]="v.mode === 'final_stretch'"
        [class.card--out]="leaving()"
        role="complementary"
        aria-label="Chamada da votação"
      >
        <div class="row">
          <span class="kicker">{{ v.categoryName }}</span>
          <span class="sp"></span>
          @if (v.mode === 'final_stretch') {
            <span class="tag tag--hid">Reta final</span>
          } @else {
            <span class="tag tag--open">Aberta</span>
          }
        </div>
        <strong class="titulo">Vote no melhor jogador da competição</strong>
        @if (v.prizeText) {
          <div class="row"><span class="tag tag--prize">Vale {{ v.prizeText }}</span></div>
        }
        <div class="row qr-row">
          <div class="qr-wrap">
            @if (qrSrc(); as src) {
              <img class="qr" [src]="src" alt="QR code da votação" width="132" height="132" />
            } @else {
              <div class="qr qr--empty" role="img" aria-label="QR code da votação"></div>
            }
          </div>
          <div class="cta">
            <span class="cta-t">Aponte a câmera</span>
            <span class="cta-l">{{ host() }}</span>
          </div>
        </div>
        @if (v.mode === 'final_stretch') {
          <div class="row lock">
            <span class="lock-ico" aria-hidden="true">
              <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <rect x="5" y="11" width="14" height="9" rx="2"></rect>
                <path d="M8 11V8a4 4 0 0 1 8 0v3"></path>
              </svg>
            </span>
            <div class="cta">
              <span class="cta-t">Placar escondido</span>
              <span class="cta-l">O resultado sai na premiação. Vote até o fim da final.</span>
            </div>
          </div>
        } @else {
          @for (l of v.leaders; track $index) {
            <div class="lead">
              <span class="lead-n">{{ l.name }}</span>
              <span class="lead-trk"><i [style.width.%]="l.pct"></i></span>
              <span class="lead-p">{{ l.pct }}%</span>
            </div>
          }
        }
      </aside>
    }
  `,
  styles: `
    :host {
      position: fixed;
      top: 32px;
      right: 32px;
      z-index: 20;
      display: block;
      pointer-events: none;
      font-family: var(--nx-font-ui, 'Inter', system-ui, sans-serif);
      color: #f4f4f5;
    }
    .card {
      display: flex;
      flex-direction: column;
      gap: 14px;
      width: 460px;
      box-sizing: border-box;
      padding: 20px 22px;
      border-radius: 18px;
      border: 1px solid rgba(255, 106, 26, 0.45);
      background: #141416;
      box-shadow: 0 18px 48px rgba(0, 0, 0, 0.45);
      animation: voto-in 0.7s cubic-bezier(0.22, 1, 0.36, 1) both;
    }
    .card--final {
      border-color: rgba(255, 181, 71, 0.6);
    }
    .card--out {
      animation: voto-out 0.5s cubic-bezier(0.4, 0, 1, 1) both;
    }
    @keyframes voto-in {
      from {
        opacity: 0;
        transform: translateX(60px) scale(0.96);
      }
      to {
        opacity: 1;
        transform: none;
      }
    }
    @keyframes voto-out {
      to {
        opacity: 0;
        transform: translateX(80px) scale(0.98);
      }
    }
    .row {
      display: flex;
      align-items: center;
      gap: 10px;
      min-width: 0;
    }
    .sp {
      flex: 1;
    }
    .kicker {
      color: var(--nx-orange-500, #ff6a1a);
      font-family: var(--nx-font-mono, 'JetBrains Mono', ui-monospace, monospace);
      font-size: 13px;
      font-weight: 700;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .titulo {
      font-family: var(--nx-font-display, 'Sora', system-ui, sans-serif);
      font-size: 28px;
      font-weight: 800;
      line-height: 1.15;
      letter-spacing: -0.01em;
    }
    .tag {
      flex: none;
      padding: 5px 12px;
      border-radius: 999px;
      font-size: 13px;
      font-weight: 700;
      white-space: nowrap;
    }
    .tag--open {
      background: rgba(34, 197, 94, 0.16);
      color: #4ade80;
    }
    .tag--hid {
      background: rgba(255, 181, 71, 0.16);
      color: #ffb547;
    }
    .tag--prize {
      background: rgba(255, 106, 26, 0.16);
      color: #ff8a4a;
    }
    .qr-row {
      gap: 16px;
    }
    .qr-wrap {
      flex: none;
      width: 132px;
      height: 132px;
      border-radius: 12px;
      background: #fff;
    }
    .qr {
      display: block;
      width: 100%;
      height: 100%;
      border-radius: 12px;
      object-fit: contain;
    }
    .qr--empty {
      background: repeating-conic-gradient(#eee 0% 25%, #fff 0% 50%) 0 0 / 12px 12px;
    }
    .cta {
      display: grid;
      gap: 4px;
      min-width: 0;
    }
    .cta-t {
      font-size: 18px;
      font-weight: 700;
    }
    .cta-l {
      color: rgba(244, 244, 245, 0.62);
      font-size: 14px;
      line-height: 1.35;
    }
    .lock-ico {
      flex: none;
      display: grid;
      place-items: center;
      width: 40px;
      height: 40px;
      border-radius: 10px;
      background: rgba(255, 181, 71, 0.16);
      color: #ffb547;
    }
    .lead {
      display: flex;
      align-items: center;
      gap: 12px;
      font-size: 15px;
    }
    .lead-n {
      flex: none;
      width: 150px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .lead-trk {
      flex: 1;
      height: 8px;
      border-radius: 999px;
      background: rgba(244, 244, 245, 0.12);
      overflow: hidden;
    }
    .lead-trk i {
      display: block;
      height: 100%;
      background: var(--nx-orange-500, #ff6a1a);
    }
    .lead-p {
      flex: none;
      width: 44px;
      text-align: right;
      font-weight: 700;
      font-variant-numeric: tabular-nums;
    }
    @media (prefers-reduced-motion: reduce) {
      .card,
      .card--out {
        animation: none;
      }
    }
  `,
})
export class OverlayVotoComponent {
  /** Chamada calculada pela página (`overlayVotoView`); `off` não desenha nada. */
  readonly view = input<OverlayVotoView | null>(null);
  /** Controlado pelo ciclo do overlay-page. */
  readonly show = input(false);
  /** Cedendo o canto para a doação que entra: sai na hora, sem a animação de saída por cima dela. */
  readonly instantOut = input(false);

  /** Última chamada com conteúdo: a saída anima com ela mesmo que a votação tenha fechado. */
  protected readonly shown = signal<OverlayVotoView | null>(null);
  protected readonly visible = signal(false);
  protected readonly leaving = signal(false);
  protected readonly qrSrc = signal<string | null>(null);
  protected readonly host = computed(() => (this.shown()?.link ?? '').replace(/^https?:\/\//, '').split('/')[0] ?? '');
  private readonly link = computed(() => this.shown()?.link ?? '');

  constructor() {
    effect(() => {
      const v = this.view();
      const on = this.show() && v != null && v.mode !== 'off';
      if (on) this.shown.set(v);
    });

    effect((onCleanup) => {
      const link = this.link();
      let cancelled = false;
      onCleanup(() => {
        cancelled = true;
      });
      if (!link) {
        this.qrSrc.set(null);
        return;
      }
      void shareQrSvgDataUrl(link).then((src) => {
        if (!cancelled) this.qrSrc.set(src);
      });
    });

    effect((onCleanup) => {
      const v = this.view();
      if (this.show() && v != null && v.mode !== 'off') {
        this.leaving.set(false);
        this.visible.set(true);
        return;
      }
      if (!this.visible()) return;
      if (this.instantOut()) {
        this.visible.set(false);
        this.leaving.set(false);
        return;
      }
      this.leaving.set(true);
      const t = setTimeout(() => {
        this.visible.set(false);
        this.leaving.set(false);
      }, 500);
      onCleanup(() => clearTimeout(t));
    });
  }
}
