import { ChangeDetectionStrategy, Component, computed, inject, input, output, signal } from '@angular/core';
import { DomSanitizer, type SafeResourceUrl } from '@angular/platform-browser';
import { TransmissaoDataService } from './transmissao-data.service';
import type { TxItem, TxItemKey } from './transmissao-itens';
import { transmissaoUrl } from './transmissao-selectors';
import { TransmissaoYoutubeComponent } from './transmissao-youtube.component';

/** Caixa do esquema: um gráfico no ar, na posição aproximada da tela de 1920×1080. */
export interface TxPreviewBox {
  key: TxItemKey;
  label: string;
  spot: string;
}

/** `vivo` = o overlay de verdade num quadro; `esquema` = caixas com o nome de cada gráfico. */
export type TxPreviaModo = 'vivo' | 'esquema';

/** A escolha da prévia é do operador, não do torneio: fica no navegador dele. */
export const TX_PREVIA_STORAGE_KEY = 'nx.tx.previa';

/** Quanto tempo o botão "Copiar" fica dizendo o que aconteceu. */
const COPIA_AVISO_MS = 2000;

function previaSalva(): TxPreviaModo {
  try {
    return localStorage.getItem(TX_PREVIA_STORAGE_KEY) === 'esquema' ? 'esquema' : 'vivo';
  } catch {
    return 'vivo'; // navegador sem armazenamento (modo privado restrito)
  }
}

/** Coluna "No ar" da tela Transmissão — o monitor do operador: a prévia do que o OBS recebe, o
 *  que está no ar (com o × pra tirar), as saídas (link do OBS e live no app) e os atalhos.
 *
 *  Só exibe e avisa: quem grava é a tela (`tirar`) e o card da live. */
@Component({
  selector: 'og-tx-monitor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [TransmissaoYoutubeComponent],
  template: `
    <section class="og-tx-panel og-tx-noar" aria-label="No ar">
      <div class="og-tx-panel-head">
        <h2>No ar</h2>
        <div class="og-tx-seg" role="radiogroup" aria-label="Tipo de prévia">
          <button type="button" role="radio" [class.active]="modo() === 'vivo'" [attr.aria-checked]="modo() === 'vivo'" (click)="setModo('vivo')">Prévia</button>
          <button type="button" role="radio" [class.active]="modo() === 'esquema'" [attr.aria-checked]="modo() === 'esquema'" (click)="setModo('esquema')">Esquema</button>
        </div>
      </div>
      <div class="og-tx-panel-body">
        @if (modo() === 'vivo') {
          <div class="og-tx-vivo">
            <!-- Sem clique nem foco: o teclado tem de continuar no painel, senão os atalhos param. -->
            <iframe class="og-tx-vivo-frame" [src]="previaSrc()" title="Prévia do overlay" tabindex="-1" loading="lazy"></iframe>
          </div>
          <p class="og-tx-nota">O overlay de verdade, sem som. Patrocínio e doação giram em ciclo próprio: no OBS podem estar em outro momento.</p>
        } @else {
          <div class="og-tx-preview" role="img" aria-label="Esquema do que está no ar">
            @for (b of boxes(); track b.key) {
              <div class="og-tx-pv" [class]="'og-tx-pv og-tx-pv-' + b.spot">{{ b.label }}</div>
            }
            <span class="og-tx-pv-mark" aria-hidden="true">N</span>
          </div>
        }

        @if (conflito(); as aviso) {
          <p class="og-tx-conflito" role="status">{{ aviso }}</p>
        }

        <div class="og-tx-grupo">No ar agora</div>
        <div class="og-tx-ativos">
          @for (item of ativos(); track item.key) {
            <span class="og-tx-ativo">
              {{ item.nome }}
              <button type="button" [attr.aria-label]="'Tirar ' + item.nome + ' do ar'" (click)="tirar.emit(item.key)">×</button>
            </span>
          } @empty {
            <span class="og-tx-vazio">Nada no ar.</span>
          }
        </div>

        <div class="og-tx-grupo">Saídas</div>
        <div class="og-tx-saida">
          <div class="og-tx-saida-topo">
            <span class="og-tx-saida-nome">Overlay no OBS</span>
            <button
              type="button"
              class="og-tx-help"
              aria-label="Como usar no OBS"
              [attr.aria-expanded]="helpOpen()"
              [attr.title]="helpText"
              (click)="helpOpen.set(!helpOpen())"
            >
              ?
            </button>
          </div>
          <div class="og-tx-obs">
            <code class="og-tx-url" [attr.title]="url()">{{ url() }}</code>
            <button type="button" class="og-mini-btn" (click)="copyUrl()">{{ copiaLabel() }}</button>
            <a class="og-mini-btn" [href]="url() + '?preview'" target="_blank" rel="noopener" title="Abre o overlay numa aba, com fundo de teste">Abrir</a>
          </div>
          @if (helpOpen()) {
            <p class="og-tx-help-pop" role="note">{{ helpText }}</p>
          }
        </div>

        <div class="og-tx-saida">
          <div class="og-tx-saida-topo">
            <span class="og-tx-saida-nome">Live no app</span>
            <span class="og-tx-estado" [class.on]="aoVivo()">{{ aoVivo() ? 'NO AR' : 'Fora do ar' }}</span>
            <button type="button" class="og-mini-btn og-tx-saida-acao" [attr.aria-expanded]="liveAberta()" aria-controls="og-tx-live" (click)="liveAberta.set(!liveAberta())">
              {{ liveAberta() ? 'Fechar' : aoVivo() ? 'Gerenciar' : 'Configurar' }}
            </button>
          </div>
          @if (!liveAberta()) {
            <p class="og-tx-nota">O vídeo do YouTube dentro do app e do portal do atleta, com aviso de "Começou a transmissão".</p>
          }
          <og-tx-youtube id="og-tx-live" [compact]="true" [hidden]="!liveAberta()" />
        </div>

        <ul class="og-tx-atalhos" aria-label="Atalhos">
          <li><kbd>1–9</kbd> <kbd>A–Z</kbd> Liga/desliga o gráfico da lista (letras a partir do 10º)</li>
          <li><kbd>↑ ↓</kbd> Navega entre gráficos</li>
          <li><kbd>Esc</kbd> Tira tudo do ar, menos o placar</li>
          @if (mesaDeLances()) {
            <li><kbd>QWERT</kbd> <kbd>ASDFG</kbd> <kbd>YUIOP</kbd> <kbd>HJKLÇ</kbd> Disparam o lance do atleta; <kbd>C V</kbd> <kbd>, .</kbd>, Cachorra; <kbd>Z X</kbd> <kbd>N M</kbd>, Rally e On Fire</li>
          }
        </ul>
      </div>
    </section>
  `,
  styleUrl: './transmissao-monitor.component.scss',
})
export class TransmissaoMonitorComponent {
  private readonly svc = inject(TransmissaoDataService);
  private readonly sanitizer = inject(DomSanitizer);

  readonly tournamentId = input.required<string>();
  readonly boxes = input.required<readonly TxPreviewBox[]>();
  readonly ativos = input.required<readonly TxItem[]>();
  /** Duas telas cheias no ar ao mesmo tempo (uma cobre a outra); `null` = tudo certo. */
  readonly conflito = input<string | null>(null);
  /** Mesa de Lances aberta: as fileiras de letras disparam lances, e a lista de atalhos diz isso. */
  readonly mesaDeLances = input(false);
  /** O × de "No ar agora" — a tela é quem grava. */
  readonly tirar = output<TxItemKey>();

  protected readonly helpText = 'No OBS: Fontes → Navegador, 1920×1080, cole o link. Ele acompanha a quadra escolhida aqui.';

  protected readonly modo = signal<TxPreviaModo>(previaSalva());
  private readonly copia = signal<'idle' | 'ok' | 'falhou'>('idle');
  /** Sem permissão de área de transferência o link segue na tela, selecionável com um clique. */
  protected readonly copiaLabel = computed(() => ({ idle: 'Copiar', ok: 'Copiado ✓', falhou: 'Selecione o link' })[this.copia()]);
  protected readonly helpOpen = signal(false);
  protected readonly liveAberta = signal(false);

  protected readonly url = computed(() => transmissaoUrl(location.origin, this.tournamentId()));
  protected readonly aoVivo = computed(() => this.svc.liveStream()?.status === 'live');

  /** O overlay real, com fundo de teste e sem o som dos lances (`?preview&mudo`).
   *
   *  `bypassSecurityTrustResourceUrl` de propósito: a URL é montada AQUI, com a origem da própria
   *  página e o id do torneio passado por `encodeURIComponent` — nada digitado por ninguém chega
   *  ao `src`, e o quadro é da mesma origem. */
  protected readonly previaSrc = computed<SafeResourceUrl>(() => this.sanitizer.bypassSecurityTrustResourceUrl(`${this.url()}?preview&mudo`));

  /** O Esc da tela fecha a ajuda antes de tirar tudo do ar. `true` = havia ajuda aberta. */
  fecharAjuda(): boolean {
    if (!this.helpOpen()) return false;
    this.helpOpen.set(false);
    return true;
  }

  protected setModo(modo: TxPreviaModo): void {
    this.modo.set(modo);
    try {
      localStorage.setItem(TX_PREVIA_STORAGE_KEY, modo);
    } catch {
      // Sem armazenamento a escolha vale só até recarregar — nada a avisar.
    }
  }

  private avisaCopia(estado: 'ok' | 'falhou'): void {
    this.copia.set(estado);
    setTimeout(() => this.copia.set('idle'), COPIA_AVISO_MS);
  }

  protected copyUrl(): void {
    navigator.clipboard.writeText(this.url()).then(
      () => this.avisaCopia('ok'),
      () => this.avisaCopia('falhou'),
    );
  }
}
