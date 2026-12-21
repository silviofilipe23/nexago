import { afterNextRender, ChangeDetectionStrategy, Component, computed, DestroyRef, effect, ElementRef, inject, Injector, input, signal, viewChild } from '@angular/core';
import { NgTemplateOutlet } from '@angular/common';
import { RouterLink } from '@angular/router';
import { DESTAQUE_VISIVEL_MS } from '../../publico/overlay/overlay-voto';
import { interviewOnAirAt, type BroadcastFinalMode, type KocRoundEndScreen } from '../data/broadcast-control';
import { resolveCourtNames } from '../data/matches-repository';
import { categoryFinalOf } from '../../publico/overlay/overlay-final';
import { TransmissaoDataService } from './transmissao-data.service';
import { TransmissaoEventosComponent } from './transmissao-eventos.component';
import { TransmissaoEntrevistaComponent } from './transmissao-entrevista.component';
import { TransmissaoBolaoComponent } from './transmissao-bolao.component';
import { TransmissaoGradeComponent } from './transmissao-grade.component';
import { TransmissaoChaveComponent } from './transmissao-chave.component';
import { TransmissaoGrupoComponent } from './transmissao-grupo.component';
import {
  txAtalhoOf,
  txChavePatch,
  txGroupsOf,
  txIndexOfAtalho,
  txItemsOf,
  txJuntaPatches,
  txTelasNoAr,
  txTrocaDeTelaPatch,
  type TxItem,
  type TxItemKey,
} from './transmissao-itens';
import { TransmissaoIntervaloComponent } from './transmissao-intervalo.component';
import { TransmissaoAtletaComponent } from './transmissao-atleta.component';
import { TransmissaoComentaristasComponent } from './transmissao-comentaristas.component';
import { TransmissaoLancesComponent } from './transmissao-lances.component';
import { TransmissaoTelasComponent } from './transmissao-telas.component';
import { TransmissaoMonitorComponent, type TxPreviewBox } from './transmissao-monitor.component';
import { TransmissaoMultiComponent } from './transmissao-multi.component';
import { TransmissaoPrejogoComponent } from './transmissao-prejogo.component';
import { TransmissaoRankingComponent } from './transmissao-ranking.component';
import { courtChipsOf } from './transmissao-selectors';
import { destaqueRowsOf, votingOnFor } from './transmissao-votacao';

/** "Como funciona no ar" da votação do destaque (canvas C1). */
const VOTACAO_REGRAS: readonly string[] = [
  'A chamada mostra a categoria da partida que está no ar. Trocou a partida, troca a categoria.',
  'Vale a mesma regra do app: parcial em %, escondida na reta final.',
  'O nome do destaque só vai ao ar depois de "Marcar como anunciado" na tela Destaque.',
  'Chamada da votação e Doação PIX usam o mesmo canto. O ciclo alterna as duas, nunca juntas.',
];

const ROUND_END_OPTIONS: readonly { value: KocRoundEndScreen; label: string }[] = [
  { value: 'rodizio', label: 'Rodízio' },
  { value: 'resultado', label: 'Resultado' },
  { value: 'classificadas', label: 'Classificadas' },
];

const FINAL_OPTIONS: readonly { value: BroadcastFinalMode; label: string }[] = [
  { value: 'auto', label: 'Auto' },
  { value: 'on', label: 'Ligado' },
  { value: 'off', label: 'Desligado' },
];

/** Onde cada gráfico aparece na tela de 1920×1080 — só o esquema da prévia. */
const PREVIEW_SPOT: Record<TxItemKey, { label: string; spot: string }> = {
  scoreboard: { label: 'Placar', spot: 'bl' },
  decisivo: { label: 'MOMENTO DECISIVO', spot: 'bc' },
  sponsors: { label: 'Oferecimento', spot: 'tr' },
  donation: { label: 'Doação PIX', spot: 'r' },
  votingCall: { label: 'Chamada da votação', spot: 'r' },
  votingWinner: { label: 'Destaque eleito', spot: 'bc' },
  champions: { label: 'Campeões', spot: 'tc' },
  interview: { label: 'Entrevista', spot: 'bc' },
  prejogo: { label: 'Pré-jogo', spot: 'c' },
  summary: { label: 'Resumo', spot: 'c' },
  ranking: { label: 'Ranking Top 10', spot: 'full' },
  grade: { label: 'Grade do dia', spot: 'full' },
  intervalo: { label: 'INTERVALO', spot: 'full' },
  telas: { label: 'INÍCIO / FIM', spot: 'full' },
  lances: { label: 'LANCES', spot: 'full' },
  atleta: { label: 'ATLETA', spot: 'full' },
  comentaristas: { label: 'COMENTARISTAS', spot: 'bl' },
  grupo: { label: 'TABELA DO GRUPO', spot: 'c' },
  chave: { label: 'CHAVES', spot: 'full' },
  eventos: { label: 'PRÓXIMOS EVENTOS', spot: 'full' },
  multi: { label: 'Multi-quadras', spot: 'full' },
  bolao: { label: 'BOLÃO AO VIVO', spot: 'bc' },
  kocBar: { label: 'Faixa da rodada', spot: 'strip' },
  kocPreRound: { label: 'Próximos em quadra', spot: 'c' },
  kocRoundEnd: { label: 'Fim de rodada', spot: 'c' },
};

/** O que é cada gráfico e onde aparece — a linha de baixo do título na coluna Configurações. */
const SOBRE: Record<TxItemKey, string> = {
  scoreboard: 'O placar da partida da quadra transmitida, no canto inferior esquerdo. Troque a quadra na barra de cima.',
  decisivo: 'Alerta que entra sozinho, no centro de baixo, quando a partida chega a set point, match point ou tie-break, e some quando passa.',
  multi: 'O placar de todas as quadras ao vivo, em tela cheia ou em faixa sobre o vídeo.',
  bolao: 'A divisão dos palpites da partida da quadra transmitida, no centro de baixo.',
  lances: 'Mesa de disparo: um toque põe a vinheta do lance e a tarja do atleta no ar.',
  atleta: 'Card de um atleta da partida: perfil, temporada e jogos no torneio.',
  comentaristas: 'Tarja de quem está no microfone: uma pessoa por vez ou a cabine inteira.',
  kocBar: 'Rei, desafiante, fila e cronômetro no rodapé da tela.',
  kocPreRound: 'Elenco da rodada antes do apito.',
  kocRoundEnd: 'Classificação da rodada e classificadas da fase.',
  prejogo: 'Apresentação da partida, com os dois lados frente a frente.',
  ranking: 'O Top 10 do ranking em tela cheia, animando do antes pro depois da etapa.',
  grade: 'A programação do dia: horários × quadras, com o jogo atual e o próximo de cada uma.',
  intervalo: 'Tela de intervalo, "já voltamos" ou pausa, com contagem opcional.',
  telas: 'A tela de abertura, com contagem até a transmissão começar, e a de encerramento.',
  grupo: 'A classificação de um grupo, ou de todos os grupos da categoria.',
  chave: 'A chave eliminatória da categoria.',
  eventos: 'Os próximos torneios, com data, local e vagas, em tela cheia ou em faixa.',
  interview: 'Tarja de entrevista com os dados do atleta, da dupla ou da equipe. A fila e o "Pôr no ar" ficam aqui embaixo.',
  champions: 'O pódio, quando a final termina.',
  summary: 'Estatísticas e fluxo do jogo. Ao fim da partida entra sozinho; ligado no meio do jogo vira "Resumo parcial".',
  sponsors: 'Card "Oferecimento" em ciclo no topo da tela. "Mostrar agora" põe na hora, sem esperar o ciclo.',
  donation: 'QR de doação no canto da tela, em ciclo. "Mostrar agora" põe na hora, sem esperar o ciclo.',
  votingCall:
    'QR code, prêmio e parcial da categoria do jogo no ar. Entra sozinha em ciclo: 20 s a cada 5 min. A parcial some sozinha quando os finalistas estão definidos. A chamada sai do ar quando a votação da categoria fecha.',
  votingWinner: 'Só entra depois que você marca o destaque como anunciado. Nunca antes.',
};

/** Janela do "Desfazer" depois de tirar tudo do ar — o Esc é uma tecla fácil de apertar sem querer. */
const DESFAZER_CORTE_MS = 15_000;

const RELOGIO = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit', second: '2-digit' });
const LISTA = new Intl.ListFormat('pt-BR', { type: 'conjunction' });

function typingTarget(t: EventTarget | null): boolean {
  if (!(t instanceof HTMLElement)) return false;
  return t.isContentEditable || ['INPUT', 'TEXTAREA', 'SELECT'].includes(t.tagName);
}

/** `eventos/:id/transmissao` — controla o que o overlay do OBS mostra (`/transmissao/:id`).
 *  Cada clique grava na hora em `tournaments/{id}/broadcast/control`; a tela escuta o mesmo doc,
 *  então dois operadores veem o mesmo estado e uma escrita recusada volta sozinha. */
@Component({
  selector: 'og-transmissao',
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [TransmissaoDataService],
  host: { '(document:keydown)': 'onKey($event)' },
  imports: [TransmissaoEntrevistaComponent, TransmissaoPrejogoComponent, TransmissaoRankingComponent, TransmissaoMultiComponent, TransmissaoBolaoComponent, TransmissaoGradeComponent, TransmissaoIntervaloComponent, TransmissaoTelasComponent, TransmissaoLancesComponent, TransmissaoAtletaComponent, TransmissaoComentaristasComponent, TransmissaoGrupoComponent, TransmissaoChaveComponent, TransmissaoEventosComponent, TransmissaoMonitorComponent, RouterLink, NgTemplateOutlet],
  template: `
    <div class="og-tx-page">
      <header class="og-tx-bar">
        <div class="og-tx-bar-title">
          <h1>Transmissão</h1>
          @if (svc.tournament(); as t) {
            <span class="og-tx-evento" [attr.title]="t.name">{{ t.name }}</span>
          }
        </div>
        <div class="og-tx-quadra">
          <span class="og-tx-eyebrow">Quadra no ar</span>
          <div class="og-tx-courts" role="radiogroup" aria-label="Quadra transmitida">
            @for (c of courtChips(); track c.id) {
              <button
                type="button"
                class="og-tx-court"
                role="radio"
                [class.active]="c.id === svc.control().courtId"
                [attr.aria-checked]="c.id === svc.control().courtId"
                [attr.title]="c.status"
                (click)="selectCourt(c.id)"
              >
                <span class="og-tx-court-name">{{ c.name }}</span>
                <span class="og-tx-court-status" [class.live]="c.live">{{ c.status }}</span>
              </button>
            } @empty {
              <span class="og-tx-dica">Este torneio ainda não tem quadras cadastradas.</span>
            }
          </div>
        </div>
        <time class="og-tx-clock" aria-label="Hora local">{{ relogio() }}</time>
        <button type="button" class="og-tx-panic" title="Tira tudo do ar, menos o placar" (click)="clearAll()">
          Tirar tudo do ar <kbd>Esc</kbd>
        </button>
      </header>

      @if (svc.saveError()) {
        <p class="og-tx-erro" role="alert">Não deu pra salvar a última mudança — confira a conexão e tente de novo.</p>
      }
      @if (podeDesfazer()) {
        <p class="og-tx-corte" role="status">
          <span>Tudo fora do ar, menos o placar.</span>
          <button type="button" class="og-mini-btn" (click)="desfazerCorte()">Desfazer</button>
        </p>
      }

      <div class="og-tx-grid">
        <section class="og-tx-panel og-tx-lista" aria-label="Gráficos">
          <div class="og-tx-panel-head">
            <h2>Gráficos</h2>
            <span class="og-tx-count" [class.on]="noAr() > 0">{{ noAr() }} NO AR</span>
          </div>
          <div class="og-tx-panel-body">
            @for (g of groups(); track g.label) {
              <div class="og-tx-grupo">{{ g.label }}</div>
              @for (item of g.itens; track item.key) {
                <div
                  class="og-tx-row"
                  [class.sel]="item.key === selectedKey()"
                  [class.on]="item.on && !item.auto"
                  [class.warn]="item.warn && item.locked"
                >
                  <span class="og-tx-dot" [class.on]="item.on && !item.auto" aria-hidden="true"></span>
                  <button type="button" class="og-tx-row-main" [attr.aria-current]="item.key === selectedKey()" (click)="select(item.key)">
                    <span class="og-tx-row-nome">
                      {{ item.nome }}
                      @if (atalho(item.key); as k) {
                        <kbd>{{ k }}</kbd>
                      }
                    </span>
                    <span class="og-tx-row-resumo" [class.warn]="item.warn">{{ item.resumo }}</span>
                  </button>
                  @if (item.agora) {
                    <button
                      type="button"
                      class="og-mini-btn og-tx-agora"
                      [disabled]="agoraDisabled(item)"
                      [attr.title]="agoraTitle(item.key)"
                      (click)="showNow(item.key)"
                    >
                      Agora
                    </button>
                  }
                  @if (item.disparo) {
                    <span class="og-tx-row-go" aria-hidden="true">›</span>
                  } @else {
                    <button
                      type="button"
                      class="og-toggle og-tx-sw"
                      role="switch"
                      [class.on]="item.on"
                      [attr.aria-checked]="item.on"
                      [attr.aria-label]="item.nome"
                      [disabled]="item.locked"
                      (click)="toggleItem(item.key)"
                    ></button>
                  }
                </div>
              }
            }
          </div>
        </section>

        <section class="og-tx-panel og-tx-cfg" aria-label="Configurações">
          <div class="og-tx-panel-head og-tx-cfg-head">
            <div class="og-tx-cfg-titulo">
              <div class="og-tx-cfg-linha">
                <span class="og-tx-eyebrow">{{ grupoSel() }}</span>
                @if (selected().tela) {
                  <span class="og-tx-tag" title="Toma a tela inteira: ao entrar, tira do ar a tela cheia que estiver lá">Tela cheia</span>
                }
                @if (selected().on && !selected().auto) {
                  <span class="og-tx-tag live">No ar</span>
                }
              </div>
              <h2>{{ selected().nome }}</h2>
              <p class="og-tx-sobre">{{ sobre() }}</p>
            </div>
            @if (!selected().disparo) {
              <button
                type="button"
                class="og-tx-take"
                role="switch"
                [class.on]="selected().on"
                [attr.aria-checked]="selected().on"
                [attr.aria-label]="selected().nome + ' no ar'"
                [disabled]="selected().locked"
                (click)="toggleItem(selected().key)"
              >
                {{ acao() }}
              </button>
            }
          </div>
          <div class="og-tx-panel-body og-tx-cfg-body">
            @if (selected().locked && selected().warn) {
              <p class="og-tx-aviso">Monte o card primeiro — o "Pôr no ar" só libera depois.</p>
            }
            <og-tx-entrevista [bare]="true" [hidden]="selectedKey() !== 'interview'" />
            <og-tx-prejogo [bare]="true" [hidden]="selectedKey() !== 'prejogo'" />
            <og-tx-ranking [bare]="true" [hidden]="selectedKey() !== 'ranking'" />
            <og-tx-multi [bare]="true" [hidden]="selectedKey() !== 'multi'" />
            <og-tx-bolao [bare]="true" [hidden]="selectedKey() !== 'bolao'" />
            <og-tx-grade [bare]="true" [hidden]="selectedKey() !== 'grade'" />
            <og-tx-intervalo [bare]="true" [hidden]="selectedKey() !== 'intervalo'" />
            <og-tx-telas [bare]="true" [hidden]="selectedKey() !== 'telas'" />
            <og-tx-lances [bare]="true" [hidden]="selectedKey() !== 'lances'" />
            <og-tx-atleta [bare]="true" [hidden]="selectedKey() !== 'atleta'" />
            <og-tx-comentaristas [bare]="true" [hidden]="selectedKey() !== 'comentaristas'" />
            <og-tx-grupo [bare]="true" [hidden]="selectedKey() !== 'grupo'" />
            <og-tx-chave [bare]="true" [hidden]="selectedKey() !== 'chave'" />
            <og-tx-eventos [bare]="true" [hidden]="selectedKey() !== 'eventos'" />

            @switch (selectedKey()) {
              @case ('champions') {
                <div class="og-tx-cfg-grid">
                  <div>
                    <div class="og-tx-label">Visual Grande final</div>
                    <div class="og-tx-chips">
                      @for (o of finalOptions; track o.value) {
                        <button type="button" class="og-chip" [class.active]="svc.control().finalMode === o.value" (click)="setFinalMode(o.value)">
                          {{ o.label }}
                        </button>
                      }
                    </div>
                  </div>
                  <div>
                    <div class="og-tx-label">Categoria do pódio</div>
                    <div class="og-tx-chips" role="radiogroup" aria-label="Categoria do pódio">
                      @for (o of podiumOptions(); track o.id) {
                        <button
                          type="button"
                          class="og-chip"
                          role="radio"
                          [class.active]="svc.control().championsCategoryId === o.id"
                          [attr.aria-checked]="svc.control().championsCategoryId === o.id"
                          (click)="setPodiumCategory(o.id)"
                        >
                          {{ o.label }}
                        </button>
                      }
                    </div>
                  </div>
                </div>
                <p class="og-tx-dica og-tx-podio">{{ podiumStatus() }}</p>
              }
              @case ('sponsors') {
                @if (semPatrocinador()) {
                  <p class="og-tx-aviso">
                    <span>Nenhum patrocinador cadastrado —</span>
                    <a [routerLink]="['/eventos', id()]">cadastrar na página do torneio</a>
                  </p>
                }
                <button
                  type="button"
                  class="og-mini-btn og-tx-agora-cfg"
                  [disabled]="!svc.control().graphics.sponsors || onAir() != null || semPatrocinador()"
                  [attr.title]="agoraTitle('sponsors')"
                  (click)="showNow('sponsors')"
                >
                  Mostrar agora
                </button>
              }
              @case ('votingCall') {
                <button
                  type="button"
                  class="og-mini-btn og-tx-agora-cfg"
                  [disabled]="!svc.control().graphics.votingCall || onAir() != null"
                  [attr.title]="agoraTitle('votingCall')"
                  (click)="showNow('votingCall')"
                >
                  Mostrar agora
                </button>
                <ng-container [ngTemplateOutlet]="votacaoRegras" />
              }
              @case ('votingWinner') {
                <div class="og-tx-destaques" role="list" aria-label="Destaque eleito por categoria">
                  @for (r of destaqueRows(); track r.categoryId) {
                    <div class="og-tx-destaque" role="listitem">
                      <div class="og-tx-destaque-info">
                        <span class="og-tx-destaque-nome">{{ r.name }}</span>
                        <span class="og-tx-dica">· {{ r.detail }}</span>
                      </div>
                      @if (r.canShow) {
                        <button
                          type="button"
                          class="og-mini-btn"
                          [disabled]="!svc.control().graphics.votingWinner || onAir() != null"
                          [attr.title]="agoraTitle('votingWinner')"
                          (click)="showDestaque(r.categoryId)"
                        >
                          Mostrar agora
                        </button>
                      } @else {
                        <span class="og-tx-tag">{{ r.reason }}</span>
                      }
                    </div>
                  }
                </div>
                <ng-container [ngTemplateOutlet]="votacaoRegras" />
              }
              @case ('donation') {
                <button
                  type="button"
                  class="og-mini-btn og-tx-agora-cfg"
                  [disabled]="!svc.control().graphics.donation || onAir() != null"
                  [attr.title]="agoraTitle('donation')"
                  (click)="showNow('donation')"
                >
                  Mostrar agora
                </button>
              }
            }

            @if (isKoc()) {
              <div class="og-tx-label">Tela do fim de rodada</div>
              <div class="og-tx-chips">
                @for (o of roundEndOptions; track o.value) {
                  <button type="button" class="og-chip" [class.active]="svc.control().kocRoundEndScreen === o.value" (click)="setRoundEndScreen(o.value)">
                    {{ o.label }}
                  </button>
                }
              </div>
            }
          </div>
        </section>

        <ng-template #votacaoRegras>
          <div class="og-tx-label">Como funciona no ar</div>
          <ul class="og-tx-regras">
            @for (regra of regrasVotacao; track $index) {
              <li>{{ regra }}</li>
            }
          </ul>
          <p class="og-tx-dica">Quem opera: gestão e o papel Mídia, como nos outros gráficos. Nada é controlado na tela do overlay.</p>
        </ng-template>

        <og-tx-monitor
          [tournamentId]="id()"
          [boxes]="previewBoxes()"
          [ativos]="ativos()"
          [conflito]="conflito()"
          [mesaDeLances]="selectedKey() === 'lances'"
          (tirar)="toggleItem($event)"
        />
      </div>
    </div>
  `,
  styleUrl: './transmissao.component.scss',
})
export class TransmissaoComponent {
  protected readonly svc = inject(TransmissaoDataService);

  /** Preenchido pelo router (`withComponentInputBinding`) a partir de `eventos/:id/transmissao`. */
  readonly id = input.required<string>();

  protected readonly roundEndOptions = ROUND_END_OPTIONS;
  protected readonly finalOptions = FINAL_OPTIONS;

  private readonly host: ElementRef<HTMLElement> = inject(ElementRef);
  private readonly injector = inject(Injector);
  private readonly monitor = viewChild(TransmissaoMonitorComponent);

  /** Relógio de 1 s: status das quadras, tarja no ar, hora da barra e a janela do "Desfazer". */
  private readonly now = signal(Date.now());
  protected readonly relogio = computed(() => RELOGIO.format(this.now()));
  /** `null` = o primeiro item da lista (Placar). */
  protected readonly selectedKey = computed<TxItemKey>(() => {
    const k = this.picked();
    return k && this.items().some((i) => i.key === k) ? k : (this.items()[0]?.key ?? 'scoreboard');
  });
  private readonly picked = signal<TxItemKey | null>(null);

  /** Jogo do auto-agendamento antigo só gravou `courtId` — o nome sai das quadras do torneio. */
  private readonly matches = computed(() => resolveCourtNames(this.svc.matches(), this.svc.tournament()?.courts ?? []));

  protected readonly courtChips = computed(() => courtChipsOf(this.svc.tournament()?.courts ?? [], this.matches(), this.now()));

  /** A tarja que está no ar agora (o relógio expira a de duração fixa). */
  protected readonly onAir = computed(() => {
    const i = this.svc.control().interview;
    return interviewOnAirAt(i, this.now()) ? i : null;
  });

  /** A mesa de Lances sabe quando a vinheta/tarja está passando (o doc só guarda o disparo). */
  private readonly lancesCard = viewChild(TransmissaoLancesComponent);
  private readonly lanceNoAr = computed(() => this.lancesCard()?.noAr() ?? null);

  /** Faixa do "Destaque eleito" passando: carimbo do comando há menos de `DESTAQUE_VISIVEL_MS`. */
  private readonly destaqueNoAr = computed(() => {
    const c = this.svc.control();
    const cmd = c.commands.votingWinnerNow;
    return c.graphics.votingWinner && cmd != null && cmd.at > 0 && this.now() - cmd.at < DESTAQUE_VISIVEL_MS;
  });

  protected readonly groups = computed(() =>
    txGroupsOf({
      control: this.svc.control(),
      tournament: this.svc.tournament(),
      matches: this.svc.matches(),
      queue: this.svc.queue(),
      interview: this.onAir(),
      votingOn: votingOnFor(this.svc.votingConfig()),
      votingWinnerOnAir: this.destaqueNoAr(),
    }).map((g) => ({ ...g, itens: g.itens.map((i) => (i.key === 'lances' ? { ...i, on: this.lanceNoAr() !== null } : i)) })),
  );
  private readonly items = computed(() => txItemsOf(this.groups()));
  protected readonly selected = computed<TxItem>(() => this.items().find((i) => i.key === this.selectedKey()) ?? this.items()[0]);
  /** Lances é disparo, mas enquanto passa dá pra tirar do ar — por isso entra aqui. */
  protected readonly ativos = computed(() => this.items().filter((i) => i.on && !i.auto && (!i.disparo || i.key === 'lances')));
  protected readonly noAr = computed(() => this.ativos().length);
  protected readonly isKoc = computed(() => this.selectedKey().startsWith('koc'));

  /** Grupo do item selecionado ("Apresentação") — a linha de cima do título. */
  protected readonly grupoSel = computed(() => this.groups().find((g) => g.itens.some((i) => i.key === this.selectedKey()))?.label ?? '');
  protected readonly sobre = computed(() => SOBRE[this.selectedKey()]);
  /** O que o botão do cabeçalho FAZ. O automático (Momento decisivo) entra e sai sozinho: a chave
   *  só autoriza, então não é "pôr no ar". */
  protected readonly acao = computed(() => {
    const s = this.selected();
    if (s.auto) return s.on ? 'Desligar' : 'Ligar';
    return s.on ? 'Tirar do ar' : 'Pôr no ar';
  });

  /** Duas telas cheias no ar se cobrem. Daqui não acontece (ligar uma tira a outra), mas o doc
   *  pode chegar assim: outro operador, ou uma transmissão que já estava no ar. */
  protected readonly conflito = computed(() => {
    const telas = txTelasNoAr(this.items());
    if (telas.length < 2) return null;
    return `${LISTA.format(telas.map((t) => t.nome))} estão no ar ao mesmo tempo: uma cobre a outra. Tire a que sobra.`;
  });

  /** Chaves que o último "Tirar tudo do ar" desligou e até quando dá pra desfazer. */
  private readonly corte = signal<{ keys: readonly TxItemKey[]; ate: number } | null>(null);
  protected readonly podeDesfazer = computed(() => {
    const corte = this.corte();
    return corte != null && this.now() < corte.ate;
  });

  /** Esquema da prévia: uma caixa por gráfico no ar, na posição aproximada da tela. */
  protected readonly previewBoxes = computed<TxPreviewBox[]>(() =>
    this.ativos().map((i) => {
      const lance = i.key === 'lances' ? this.lanceNoAr() : null;
      if (lance) {
        // Primeiro o efeito em tela cheia, depois a tarja com o nome do atleta.
        return lance.fase === 'vinheta'
          ? { key: i.key, label: lance.rotulo, spot: 'full' }
          : { key: i.key, label: `${lance.rotulo} · ${lance.quem}`, spot: 'lxl' };
      }
      const p = PREVIEW_SPOT[i.key];
      const strip =
        (i.key === 'multi' && this.svc.control().multi.mode === 'strip') || (i.key === 'eventos' && this.svc.control().eventos.mode === 'strip');
      return { key: i.key, label: p.label, spot: strip ? 'strip' : p.spot };
    }),
  );

  /** "Automático" (null) e cada categoria do torneio, na ordem cadastrada. */
  protected readonly podiumOptions = computed<{ id: string | null; label: string }[]>(() => [
    { id: null, label: 'Automático' },
    ...(this.svc.tournament()?.categories ?? []).map((c) => ({ id: c.id, label: c.name })),
  ]);

  /** O que a escolha põe no ar — escolher uma categoria cuja final não acabou não mostra nada, e
   *  o operador precisa saber disso antes de procurar defeito no OBS. */
  protected readonly podiumStatus = computed(() => {
    const id = this.svc.control().championsCategoryId;
    if (!id) return 'Segue a final que termina na quadra transmitida.';
    const nome = this.svc.tournament()?.categories.find((c) => c.id === id)?.name ?? 'esta categoria';
    return categoryFinalOf(this.svc.matches(), id)
      ? `Pódio de ${nome} no ar (com a chave Campeões ligada), em qualquer quadra.`
      : `A final de ${nome} ainda não terminou — o pódio entra quando ela acabar.`;
  });

  /** "Destaque eleito" por categoria: o botão só existe depois do anúncio, com vencedor. */
  protected readonly destaqueRows = computed(() =>
    destaqueRowsOf(this.svc.tournament()?.categories ?? [], this.svc.votingConfig(), this.svc.votingStandings()),
  );
  protected readonly regrasVotacao = VOTACAO_REGRAS;

  /** O card "Oferecimento" só tem o que mostrar com patrocinador cadastrado no torneio — sem
   *  isso o "Mostrar agora" gravava o comando e o ar não mudava, sem explicar por quê. */
  protected readonly semPatrocinador = computed(() => (this.svc.tournament()?.sponsors ?? []).length === 0);

  constructor() {
    effect(() => this.svc.tournamentId.set(this.id()));
    const timer = setInterval(() => this.now.set(Date.now()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(timer));
  }

  /** Atalho mostrado na linha: 1–9 e, passando do 9º item, A, B, C… */
  protected atalho(key: TxItemKey): string | null {
    const i = this.items().findIndex((x) => x.key === key);
    return i < 0 ? null : txAtalhoOf(i);
  }

  protected agoraDisabled(item: TxItem): boolean {
    return !item.on || this.onAir() != null || (item.key === 'sponsors' && this.semPatrocinador());
  }

  protected agoraTitle(id: TxItemKey): string | null {
    if (this.onAir()) return 'A tarja está no ar — tire a tarja pra mostrar';
    if (id === 'sponsors' && this.semPatrocinador()) return 'Cadastre patrocinadores na página do torneio';
    return null;
  }

  protected select(key: TxItemKey): void {
    this.picked.set(key);
  }

  protected selectCourt(courtId: string): void {
    void this.svc.save({ courtId });
  }

  /** Liga/desliga a linha. Travada (sem card / sem tarja) só desliga o que já está no ar. Ligar
   *  uma tela cheia tira a outra do ar na MESMA escrita — o ar troca de tela, não empilha. */
  protected toggleItem(key: TxItemKey): void {
    const item = this.items().find((i) => i.key === key);
    if (!item) return;
    if (key === 'interview') {
      // A tarja só sobe pelo card de Entrevista (precisa de entrevistado): aqui só se tira.
      if (this.onAir()) void this.svc.saveAir(null, null);
      return;
    }
    if (key === 'lances') {
      // Disparo: o switch não liga; o "×" de "No ar agora" recolhe o que está passando.
      this.lancesCard()?.tirarDoAr();
      return;
    }
    // Atleta e Comentaristas são disparo: o botão do card é quem grava.
    if (item.disparo || (item.locked && !item.on)) return;
    const c = this.svc.control();
    const ligando = !item.on;
    const troca = ligando ? txTrocaDeTelaPatch(c, this.items(), key) : {};
    // Mexeu no ar depois do corte: o "Desfazer" religaria por cima do que acabou de ser montado.
    this.corte.set(null);
    void this.svc.save(txJuntaPatches([troca, txChavePatch(c, key, ligando)]));
  }

  /** Esc: tira tudo do ar, menos o placar — numa escrita só (a tarja tem a sua). O Momento
   *  decisivo é do placar e fica. Guarda o que estava ligado pro "Desfazer". */
  protected clearAll(): void {
    const c = this.svc.control();
    const cortaveis = this.items().filter((i) => i.key !== 'scoreboard' && i.key !== 'decisivo');
    const ligados = cortaveis.filter((i) => i.on && !i.disparo && i.key !== 'interview').map((i) => i.key);
    void this.svc.save(txJuntaPatches(cortaveis.map((i) => txChavePatch(c, i.key, false))));
    if (this.onAir()) void this.svc.saveAir(null, null);
    this.lancesCard()?.tirarDoAr();
    // A tarja e os lances são momentâneos: não voltam no "Desfazer". Um segundo corte sem nada
    // no ar (Esc batido duas vezes) não apaga o desfazer do primeiro.
    if (ligados.length > 0) this.corte.set({ keys: ligados, ate: Date.now() + DESFAZER_CORTE_MS });
  }

  /** Religa o que o último "Tirar tudo do ar" desligou, sobre o estado de AGORA: modo, categoria
   *  e card podem ter mudado no meio. O que ficou sem card não volta; e, se alguém já pôs outra
   *  tela cheia no ar (o card de um gráfico, outro operador), as telas cheias do corte também não
   *  voltam, senão uma cobriria a outra. */
  protected desfazerCorte(): void {
    const corte = this.corte();
    if (!corte) return;
    const c = this.svc.control();
    const items = this.items();
    const telaNoAr = txTelasNoAr(items).length > 0;
    const keys = corte.keys.filter((key) => {
      const item = items.find((i) => i.key === key);
      return item != null && !item.locked && !(item.tela === true && telaNoAr);
    });
    this.corte.set(null);
    if (keys.length > 0) void this.svc.save(txJuntaPatches(keys.map((key) => txChavePatch(c, key, true))));
  }

  protected onKey(e: KeyboardEvent): void {
    if (e.ctrlKey || e.metaKey || e.altKey || e.shiftKey || e.defaultPrevented || typingTarget(e.target)) return;
    const items = this.items();
    if (e.key === 'Escape') {
      // Tecla segurada repete o evento: um corte só por aperto.
      if (!e.repeat && !this.monitor()?.fecharAjuda()) this.clearAll();
    } else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const i = items.findIndex((x) => x.key === this.selectedKey());
      const next = items[Math.min(items.length - 1, Math.max(0, i + (e.key === 'ArrowDown' ? 1 : -1)))];
      if (next) this.selectByKeyboard(next.key);
    } else if (this.selectedKey() === 'lances' && this.lancesCard()?.tecla(e.key)) {
      // Com a mesa de Lances aberta, as fileiras de letras disparam os lances.
    } else if (txIndexOfAtalho(e.key) != null) {
      const item = items[txIndexOfAtalho(e.key)!];
      if (!item || item.locked) return;
      if (item.disparo) this.select(item.key);
      else this.toggleItem(item.key);
    } else {
      return;
    }
    e.preventDefault();
  }

  /** ↑ ↓: a linha escolhida pode estar fora da parte visível da lista — rola até ela. Só no
   *  teclado: no clique a linha já está na tela, e rolar no carregamento moveria a página. */
  private selectByKeyboard(key: TxItemKey): void {
    this.select(key);
    afterNextRender(() => this.host.nativeElement.querySelector('.og-tx-row.sel')?.scrollIntoView({ block: 'nearest' }), { injector: this.injector });
  }

  protected showNow(id: TxItemKey): void {
    const at = Date.now();
    if (id === 'votingCall') {
      void this.svc.save({ commands: { votingCallNowAt: at } });
      return;
    }
    void this.svc.save({ commands: id === 'donation' ? { donationNowAt: at } : { sponsorsNowAt: at } });
  }

  /** V3 de uma categoria. Trava aqui também: antes do anúncio o nome nunca vai pro controle. */
  protected showDestaque(categoryId: string): void {
    if (!this.destaqueRows().some((r) => r.categoryId === categoryId && r.canShow)) return;
    void this.svc.save({ commands: { votingWinnerNow: { categoryId, at: Date.now() } } });
  }

  protected setRoundEndScreen(kocRoundEndScreen: KocRoundEndScreen): void {
    void this.svc.save({ kocRoundEndScreen });
  }

  protected setFinalMode(finalMode: BroadcastFinalMode): void {
    void this.svc.save({ finalMode });
  }

  protected setPodiumCategory(championsCategoryId: string | null): void {
    void this.svc.save({ championsCategoryId });
  }

}
