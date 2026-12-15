import { ChangeDetectionStrategy, Component, computed, inject, input, linkedSignal, signal } from '@angular/core';
import { parseYoutubeLiveLink, youtubeWatchUrl } from '@nexago/live-stream';
import { TransmissaoDataService } from './transmissao-data.service';

/** Valor do seletor de quadra que significa "o torneio inteiro" (`courtId: null`). */
const ALL_COURTS = '';

/**
 * Faixa "Live no app" da tela Transmissão: o link da live do YouTube que o app e o portal do
 * atleta embutem. "Pôr no ar" grava `broadcast/stream`; a CF espelha no torneio e manda o push
 * "Começou a transmissão" (uma vez por dia — voltar ao ar depois de encerrar não avisa de novo).
 *
 * A quadra começa na que o overlay acompanha: é a quadra da câmera. "Torneio inteiro" mostra o
 * vídeo em qualquer partida no app; com quadra, só nas partidas dela.
 */
@Component({
  selector: 'og-tx-youtube',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="og-yt" [class.compact]="compact()" [attr.aria-labelledby]="compact() ? null : 'og-yt-title'" [attr.aria-label]="compact() ? 'Live no app' : null">
      @if (!compact()) {
      <div class="og-yt-text">
        <div class="og-yt-title" id="og-yt-title">
          Live no app
          @if (isLive()) {
            <span class="og-yt-state on">NO AR</span>
          } @else {
            <span class="og-yt-state">Fora do ar</span>
          }
        </div>
        <div class="og-yt-desc">
          Cole o link da live do YouTube: o vídeo aparece no app e no portal do atleta, e quem acompanha o torneio
          recebe "Começou a transmissão".
        </div>
      </div>
      }

      <div class="og-yt-form">
        <label class="og-yt-sr" for="og-yt-link">Link da live do YouTube</label>
        <input
          id="og-yt-link"
          class="og-input-el og-yt-link"
          inputmode="url"
          autocomplete="off"
          placeholder="youtube.com/live/…"
          [value]="link()"
          [attr.aria-invalid]="error() ? true : null"
          [attr.aria-describedby]="error() ? 'og-yt-erro' : 'og-yt-dica'"
          (input)="onLink($any($event.target).value)"
          (keydown.enter)="isLive() ? update() : goLive()"
        />
        <label class="og-yt-sr" for="og-yt-court">Quadra transmitida</label>
        <!-- [selected] por opção, não [value] no select: as opções do @for chegam depois do bind. -->
        <select id="og-yt-court" class="og-input-el og-yt-court" (change)="court.set($any($event.target).value)">
          <option [value]="allCourts" [selected]="court() === allCourts">Torneio inteiro</option>
          @for (c of courts(); track c.id) {
            <option [value]="c.id" [selected]="court() === c.id">{{ c.name }}</option>
          }
        </select>
        @if (isLive()) {
          <button type="button" class="og-mini-btn" [disabled]="saving() || !dirty()" (click)="update()">Atualizar</button>
          <button type="button" class="og-mini-btn og-yt-end" [disabled]="saving()" (click)="end()">Encerrar</button>
        } @else {
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="saving()" (click)="goLive()">Pôr no ar</button>
        }
      </div>

      @if (error(); as msg) {
        <p class="og-yt-erro" id="og-yt-erro" role="alert">{{ msg }}</p>
      } @else {
        <p class="og-yt-dica" id="og-yt-dica">
          @if (isLive()) {
            {{ liveSummary() }} ·
            <a [href]="watchUrl()" target="_blank" rel="noopener">Abrir no YouTube</a>
          } @else {
            Use o link da transmissão (Compartilhar → Copiar link), não o do canal.
          }
        </p>
      }
    </section>
  `,
  styles: `
    :host { display: block; }
    .og-yt {
      display: grid; gap: 10px; padding: 14px 16px; margin: 0 0 16px;
      border: 1px solid var(--nx-line); border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
    }
    /* Dentro do painel "No ar": a linha de cima já diz o título e o estado. */
    .og-yt.compact { padding: 0; margin: 0; border: 0; background: none; }
    .og-yt.compact .og-yt-court { flex: 1 1 140px; }
    .og-yt-title { display: flex; align-items: center; gap: 8px; font-weight: 700; font-size: 15px; color: var(--nx-text); }
    .og-yt-state {
      font-size: 11px; font-weight: 800; letter-spacing: 0.05em; padding: 2px 8px; border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2); color: var(--nx-text-dim);
    }
    .og-yt-state.on { background: var(--nx-live); color: #fff; }
    .og-yt-desc { font-size: 13px; color: var(--nx-text-dim); margin-top: 2px; }
    .og-yt-form { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
    .og-yt-link { flex: 1 1 280px; min-width: 0; }
    .og-yt-court { flex: 0 1 180px; }
    .og-yt-end { color: var(--nx-live); }
    .og-yt-erro { margin: 0; font-size: 13px; color: var(--nx-live); }
    .og-yt-dica { margin: 0; font-size: 13px; color: var(--nx-text-dim); }
    .og-yt-dica a { color: inherit; }
    .og-yt-sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
  `,
})
export class TransmissaoYoutubeComponent {
  /** Sem título, descrição nem moldura — quem embute (o painel "No ar") já mostra o estado. */
  readonly compact = input(false);
  protected readonly svc = inject(TransmissaoDataService);
  protected readonly allCourts = ALL_COURTS;

  protected readonly isLive = computed(() => this.svc.liveStream()?.status === 'live');

  private readonly savedVideoId = computed(() => this.svc.liveStream()?.videoId ?? '');
  /** Quadra salva na live; sem live salva, a quadra que o overlay acompanha. Primitivo de
   *  propósito: o `control` muda a cada gráfico ligado, e o seletor não pode voltar sozinho. */
  private readonly savedCourt = computed(() => {
    const stream = this.svc.liveStream();
    return (stream ? stream.courtId : this.svc.control().courtId) ?? ALL_COURTS;
  });

  protected readonly link = linkedSignal(() => {
    const id = this.savedVideoId();
    return id ? `https://youtu.be/${id}` : '';
  });
  protected readonly court = linkedSignal(() => this.savedCourt());
  protected readonly saving = signal(false);
  /** Erro só depois de tentar: avisar "link inválido" enquanto a pessoa cola seria ruído. */
  private readonly tried = signal(false);
  private readonly writeFailed = signal(false);

  protected readonly courts = computed(() =>
    [...(this.svc.tournament()?.courts ?? [])].sort((a, b) => a.order - b.order),
  );
  private readonly parsed = computed(() => parseYoutubeLiveLink(this.link()));

  protected readonly error = computed(() => {
    if (this.writeFailed()) return 'Não deu pra salvar a live — confira a conexão e tente de novo.';
    const parsed = this.parsed();
    return this.tried() && !parsed.ok ? parsed.error : null;
  });

  protected readonly dirty = computed(() => {
    const parsed = this.parsed();
    const stream = this.svc.liveStream();
    if (!parsed.ok || !stream) return false;
    return parsed.videoId !== stream.videoId || this.courtId() !== stream.courtId;
  });

  protected readonly liveSummary = computed(() => {
    const stream = this.svc.liveStream();
    if (!stream) return '';
    const where = stream.courtId
      ? (this.courts().find((c) => c.id === stream.courtId)?.name ?? 'Quadra')
      : 'Torneio inteiro';
    if (stream.startedAtMs == null) return `No ar · ${where}`;
    const time = new Date(stream.startedAtMs).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
    return `No ar desde ${time} · ${where}`;
  });

  protected readonly watchUrl = computed(() => youtubeWatchUrl(this.savedVideoId()));

  private courtId(): string | null {
    return this.court() || null;
  }

  protected onLink(value: string): void {
    this.link.set(value);
    this.writeFailed.set(false);
  }

  protected goLive(): Promise<void> {
    return this.write('live');
  }

  protected update(): Promise<void> {
    if (!this.dirty()) return Promise.resolve();
    return this.write('live');
  }

  protected async end(): Promise<void> {
    const stream = this.svc.liveStream();
    if (!stream) return;
    this.saving.set(true);
    const ok = await this.svc.saveLiveStream({ videoId: stream.videoId, status: 'ended', courtId: stream.courtId });
    this.saving.set(false);
    this.writeFailed.set(!ok);
  }

  private async write(status: 'live'): Promise<void> {
    this.tried.set(true);
    const parsed = this.parsed();
    if (!parsed.ok) return;
    this.saving.set(true);
    const ok = await this.svc.saveLiveStream({ videoId: parsed.videoId, status, courtId: this.courtId() });
    this.saving.set(false);
    this.writeFailed.set(!ok);
  }
}
