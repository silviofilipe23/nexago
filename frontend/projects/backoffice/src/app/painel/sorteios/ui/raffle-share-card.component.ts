import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, input, signal } from '@angular/core';
import { IconComponent } from '../../ui/icon.component';
import { publicLink } from '../data/raffle';

const COPIED_MS = 2000;

/**
 * Link público do sorteio, com copiar e QR (mesmo `qrcode` do perfil do embaixador: SVG na tela,
 * PNG grande para baixar e virar cartaz).
 */
@Component({
  selector: 'bo-raffle-share-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [IconComponent],
  template: `
    <div class="url" title="Link público">{{ link() }}</div>
    <div class="actions">
      <button type="button" class="bo-mini-btn" (click)="copy()">
        <bo-icon [name]="copied() ? 'check' : 'copy'" [size]="13" />
        {{ copied() ? 'Copiado' : 'Copiar link' }}
      </button>
      <button type="button" class="bo-mini-btn" [attr.aria-expanded]="qrOpen()" (click)="toggleQr()">QR code</button>
      <a class="bo-mini-btn" [href]="link()" target="_blank" rel="noopener">
        Abrir <bo-icon name="chevron-right" [size]="12" />
      </a>
    </div>
    @if (qrOpen()) {
      @if (qr(); as image) {
        <div class="qr">
          <img [src]="image.svg" width="168" height="168" alt="QR code do link do sorteio" />
          <a class="bo-mini-btn" [href]="image.png" [attr.download]="'sorteio-' + raffleId() + '.png'">
            <bo-icon name="download" [size]="13" /> Baixar PNG
          </a>
        </div>
      } @else if (qrFailed()) {
        <p class="hint">Não foi possível gerar o QR code.</p>
      } @else {
        <p class="hint">Gerando QR code…</p>
      }
    }
    <p class="hint">{{ note() }}</p>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 10px; }
    .url { padding: 10px 12px; border-radius: var(--nx-r-2); background: var(--nx-surface-1); border: 1px solid var(--nx-line); font-family: var(--nx-font-mono); font-size: 12px; color: var(--nx-orange-400); word-break: break-all; }
    .actions { display: flex; flex-wrap: wrap; gap: 8px; }
    .actions a { text-decoration: none; }
    .qr { display: flex; flex-direction: column; align-items: flex-start; gap: 8px; }
    .qr img { border-radius: var(--nx-r-2); background: #fff; }
    .qr a { text-decoration: none; }
    .hint { margin: 0; font-size: 11.5px; line-height: 1.5; color: var(--nx-text-dim); }
  `,
})
export class RaffleShareCardComponent {
  readonly raffleId = input.required<string>();
  readonly published = input(false);

  protected readonly link = computed(() => publicLink(this.raffleId()));
  protected readonly note = computed(() =>
    this.published()
      ? 'Abre sem login. Os requisitos travam no primeiro participante.'
      : 'O link só abre para os atletas depois de publicar.',
  );
  protected readonly copied = signal(false);
  protected readonly qrOpen = signal(false);
  private readonly qrImage = signal<{ link: string; svg: string; png: string } | null>(null);
  protected readonly qr = computed(() => (this.qrImage()?.link === this.link() ? this.qrImage() : null));
  protected readonly qrFailed = signal(false);
  private copiedTimer: ReturnType<typeof setTimeout> | null = null;

  constructor() {
    inject(DestroyRef).onDestroy(() => {
      if (this.copiedTimer !== null) clearTimeout(this.copiedTimer);
    });
  }

  protected async copy(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.link());
      this.copied.set(true);
      if (this.copiedTimer !== null) clearTimeout(this.copiedTimer);
      this.copiedTimer = setTimeout(() => this.copied.set(false), COPIED_MS);
    } catch {
      this.copied.set(false);
    }
  }

  protected async toggleQr(): Promise<void> {
    this.qrOpen.update((v) => !v);
    if (!this.qrOpen() || this.qr()) return;
    this.qrFailed.set(false);
    const link = this.link();
    try {
      const QRCode = (await import('qrcode')).default;
      const colors = { dark: '#000000', light: '#ffffff' };
      const [svg, png] = await Promise.all([
        QRCode.toString(link, { type: 'svg', margin: 4, color: colors }),
        QRCode.toDataURL(link, { width: 1024, margin: 4, color: colors }),
      ]);
      this.qrImage.set({ link, svg: `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`, png });
    } catch {
      this.qrFailed.set(true);
    }
  }
}
