import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { shareQrPngDataUrl, shareQrSvgDataUrl } from '../data/share-qr';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';

/** Tempo que o "Copiado" fica no botão. */
const COPIED_FEEDBACK_MS = 2000;

/**
 * QR e link de divulgação do sorteio (A1). O link abre o app em `/torneios/{id}/brindes`;
 * o QR reaproveita o gerador do link de inscrição (`share-qr.ts`). Sem cartaz A4 nesta entrega.
 */
@Component({
  selector: 'og-brindes-share-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgIconComponent],
  template: `
    <og-card kicker="Divulgação na arena" title="QR e link do sorteio">
      <div class="sc">
        <div class="sc-qr">
          @if (qr(); as src) {
            <img [src]="src" alt="QR code do sorteio de brindes" width="132" height="132" />
          }
        </div>
        <div class="sc-body">
          <p>
            Mostre no telão ou imprima. Abre o sorteio no app; quem não tem conta cria e entra nos
            brindes abertos a todos.
          </p>
          <code class="sc-url">{{ url() }}</code>
          <div class="sc-actions">
            <button type="button" class="og-mini-btn" (click)="copy()">
              <og-icon name="copy" [size]="14" />{{ copied() ? 'Copiado' : 'Copiar link' }}
            </button>
            <button type="button" class="og-mini-btn" [disabled]="!qr()" (click)="downloadQr()">
              <og-icon name="download" [size]="14" />Baixar QR
            </button>
          </div>
          @if (copyFailed()) {
            <p class="sc-error">Não deu para copiar. Selecione o link acima e copie à mão.</p>
          }
        </div>
      </div>
    </og-card>
  `,
  styles: `
    .sc {
      display: flex;
      gap: 18px;
      align-items: flex-start;
      flex-wrap: wrap;
    }
    .sc-qr {
      width: 132px;
      height: 132px;
      flex: none;
      border-radius: 12px;
      background: #fff;
      overflow: hidden;
    }
    .sc-qr img {
      display: block;
      width: 100%;
      height: 100%;
    }
    .sc-body {
      flex: 1;
      min-width: 200px;
      display: flex;
      flex-direction: column;
      gap: 10px;
    }
    .sc-body p {
      margin: 0;
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .sc-url {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text);
      word-break: break-all;
    }
    .sc-actions {
      display: flex;
      gap: 8px;
      flex-wrap: wrap;
    }
    .sc-body .sc-error {
      color: var(--nx-live);
    }
  `,
})
export class BrindesShareCardComponent {
  readonly url = input.required<string>();
  readonly fileName = input('qr-sorteio-de-brindes');

  protected readonly qr = signal<string | null>(null);
  protected readonly copied = signal(false);
  protected readonly copyFailed = signal(false);
  private readonly currentUrl = computed(() => this.url());

  constructor() {
    effect(() => {
      const url = this.currentUrl();
      void shareQrSvgDataUrl(url).then((src) => {
        if (this.currentUrl() === url) this.qr.set(src);
      });
    });
  }

  protected async copy(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.url());
      this.copyFailed.set(false);
      this.copied.set(true);
      setTimeout(() => this.copied.set(false), COPIED_FEEDBACK_MS);
    } catch {
      this.copyFailed.set(true);
    }
  }

  protected async downloadQr(): Promise<void> {
    const png = await shareQrPngDataUrl(this.url());
    if (!png) return;
    const a = document.createElement('a');
    a.href = png;
    a.download = `${this.fileName()}.png`;
    a.click();
  }
}
