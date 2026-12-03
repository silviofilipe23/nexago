import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { DomSanitizer, type SafeResourceUrl } from '@angular/platform-browser';
import { isYoutubeVideoId, youtubeEmbedUrl, youtubeWatchUrl } from '../youtube-link';

/**
 * Player da live do torneio (YouTube embutido), compartilhado pelo portal do atleta e pela página
 * pública `/t/:id` do organizador. O endereço do iframe é montado AQUI a partir do id validado —
 * nunca a partir de uma URL vinda do banco — então o `bypassSecurityTrustResourceUrl` só confia
 * em `youtube-nocookie.com/embed/<11 caracteres>`.
 *
 * O link "Abrir no YouTube" fica sempre visível: o player embutido falha quando o canal desliga a
 * incorporação ou marca o vídeo como "conteúdo para crianças", e o iframe não avisa a página.
 */
@Component({
  selector: 'nx-live-stream-player',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (embedUrl(); as src) {
      <section class="live" [attr.aria-label]="'Transmissão ao vivo: ' + title()">
        <div class="head">
          <span class="badge"><span class="dot" aria-hidden="true"></span>AO VIVO</span>
          @if (caption()) {
            <span class="caption">{{ caption() }}</span>
          }
        </div>
        <div class="frame">
          <iframe
            [src]="src"
            [title]="'Transmissão ao vivo: ' + title()"
            allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
            referrerpolicy="strict-origin-when-cross-origin"
            allowfullscreen
          ></iframe>
        </div>
        <a class="open" [href]="watchUrl()" target="_blank" rel="noopener">Abrir no YouTube</a>
      </section>
    }
  `,
  styles: `
    :host { display: block; }
    .live { display: grid; gap: 8px; }
    .head { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
    .badge {
      display: inline-flex; align-items: center; gap: 6px;
      padding: 3px 8px; border-radius: 999px;
      background: #e53935; color: #fff;
      font-size: 11px; font-weight: 800; letter-spacing: 0.06em;
    }
    .dot { width: 6px; height: 6px; border-radius: 50%; background: #fff; animation: pulse 1.4s ease-in-out infinite; }
    .caption { font-size: 13px; opacity: 0.8; }
    .frame {
      position: relative; width: 100%; aspect-ratio: 16 / 9;
      border-radius: 12px; overflow: hidden; background: #000;
    }
    iframe { position: absolute; inset: 0; width: 100%; height: 100%; border: 0; }
    .open { justify-self: start; font-size: 13px; font-weight: 600; color: inherit; text-decoration: underline; }
    @keyframes pulse { 50% { opacity: 0.35; } }
    @media (prefers-reduced-motion: reduce) { .dot { animation: none; } }
  `,
})
export class LiveStreamPlayerComponent {
  private readonly sanitizer = inject(DomSanitizer);

  readonly videoId = input.required<string>();
  /** Nome do torneio, para o título acessível do iframe. */
  readonly title = input<string>('');
  /** Linha ao lado do selo, ex.: "Quadra 1". */
  readonly caption = input<string>('');
  readonly autoplay = input<boolean>(false);

  protected readonly embedUrl = computed<SafeResourceUrl | null>(() => {
    const id = this.videoId();
    if (!isYoutubeVideoId(id)) return null;
    // Autoplay só funciona mudo nos navegadores; quem dá play com o dedo ouve o som.
    const url = youtubeEmbedUrl(id, { autoplay: this.autoplay(), mute: this.autoplay() });
    return this.sanitizer.bypassSecurityTrustResourceUrl(url);
  });

  protected readonly watchUrl = computed(() => youtubeWatchUrl(this.videoId()));
}
