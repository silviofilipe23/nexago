import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterNextRender, computed, effect, inject, input, signal, untracked } from '@angular/core';
import { isKingOfCourtMatchType, kocColumnLabel, normalizeMatchType } from '../../painel/data/koc';
import { resolveCourtNames, type TournamentMatch } from '../../painel/data/matches-repository';
import { effectiveOverallQualifiers, effectiveQualifiersPerGroup } from '../../painel/data/tournaments-repository';
import { finalKindOf } from '../../painel/telao/telao-final-mode';
import { KOC_CLASSIFICADAS_MS, KOC_RESULTADO_MS } from './overlay-court';
import { OverlayLiveGateway } from './overlay-live.gateway';
import { OverlayKocBarComponent } from './overlay-koc-bar.component';
import { categoryFinalOf, finalResultOf } from './overlay-final';
import { OverlayFinalComponent, type FinalCampeoes } from './overlay-final.component';
import { kocPreRoundOf } from './overlay-koc-preround';
import { OverlayKocPreRoundComponent } from './overlay-koc-preround.component';
import { kocQualifiedBoardOf } from './overlay-koc-qualified';
import { OverlayKocQualifiedComponent } from './overlay-koc-qualified.component';
import { kocStandingsBoardOf } from './overlay-koc-standings';
import { OverlayKocStandingsComponent } from './overlay-koc-standings.component';
import { OverlayScoreboardComponent } from './overlay-scoreboard.component';
import { OverlayPrejogoComponent } from './overlay-prejogo.component';
import { OverlayBolaoComponent } from './overlay-bolao.component';
import { bolaoViewOf } from './overlay-bolao';
import { OverlayDecisivoComponent } from './overlay-decisivo.component';
import { DECISIVO_INICIAL, decisivoNext, decisivoSituacaoOf, decisivoViewOf, type DecisivoState } from './overlay-decisivo';
import { OverlayEventosComponent } from './overlay-eventos.component';
import { OverlayChaveComponent } from './overlay-chave.component';
import { categoriesWithChave, chaveViewOf } from './overlay-chave';
import { OverlayGrupoComponent } from './overlay-grupo.component';
import { categoriesWithGroups, gruposViewOf } from './overlay-grupo';
import { OverlayIntervaloComponent } from './overlay-intervalo.component';
import { OverlayTelasComponent } from './overlay-telas.component';
import { OverlayLancesComponent } from './overlay-lances.component';
import { OverlayAtletaComponent } from './overlay-atleta.component';
import { OverlayCabineComponent } from './overlay-cabine.component';
import { lanceDuplaOf } from './overlay-lances';
import { intervaloViewOf } from './overlay-intervalo';
import { OverlayGradeComponent } from './overlay-grade.component';
import { gradeViewOf } from './overlay-grade';
import { OverlayMultiComponent } from './overlay-multi.component';
import { multiCardsOf } from './overlay-multi';
import { OverlayRankingComponent } from './overlay-ranking.component';
import { OverlayResumoComponent } from './overlay-resumo.component';
import { RESUMO_AUTO_DELAY_MS, RESUMO_AUTO_MAX_MS, resumoOf, type ResumoView } from './overlay-resumo';
import { OverlayMedicoComponent } from './overlay-medico.component';
import { medicoOf, type OverlayMedicoView } from './overlay-medico';
import { OverlayTecnicoComponent } from './overlay-tecnico.component';
import { tecnicoAutoKeyOf, tecnicoAutoNext, tecnicoAutoViewOf, tecnicoDocNoPlacar, tecnicoManualOf, type OverlayTecnicoView, type TecnicoAutoState } from './overlay-tecnico';
import { DEFAULT_BROADCAST_CONTROL, finalPrefOf, type BroadcastControl } from '../../painel/data/broadcast-control';
import {
  interviewVisibleAt,
  nextCommandStep,
  nextInterviewAir,
  overlayFinalModeOf,
  overlayLayersOf,
  panelRoundEndScreen,
  votingLayersOf,
  type CommandMemory,
  type InterviewAir,
} from './overlay-broadcast';
import { environment } from '../../../environments/environment';
import { OverlayVotoComponent } from './overlay-voto.component';
import { OverlayDestaqueComponent } from './overlay-destaque.component';
import { DESTAQUE_VISIVEL_MS, DOACAO_SAIDA_MS, VOTO_CYCLE, overlayDestaqueView, overlayVotoView, voteCornerShow } from './overlay-voto';
import { OverlayInterviewComponent } from './overlay-interview.component';
import { kocRoundTitleOf } from './overlay-koc-bar';
import { overlayViewOf } from './overlay-selectors';
import { OverlayDoacaoComponent } from './overlay-doacao.component';
import { OverlayPatroComponent } from './overlay-patro.component';
import {
  patroCycleShowNow,
  patroCycleStart,
  patroCycleStop,
  patroCycleTick,
  type PatroCycleState,
} from './overlay-patro-cycle';
import {
  doacaoCycleShowNow,
  doacaoCycleStart,
  doacaoCycleStop,
  doacaoCycleTick,
  type DoacaoCycleState,
} from './overlay-doacao-cycle';
import {
  DEFAULT_OVERLAY_DOACAO,
  DEFAULT_OVERLAY_PATRO,
  type OverlayDoacaoConfig,
  type OverlayPatroConfig,
  type OverlayPatroItem,
} from './overlay-nx';

type TelaKoc = 'resultado' | 'classificadas';

const TELAS_KOC: readonly string[] = ['resultado', 'classificadas'];

/** Visualização fixada em `?tela=`. Valor desconhecido volta ao rodízio, em vez de deixar a tela
 *  vazia — ninguém vai depurar query param no meio de uma transmissão. */
function telaFixadaEm(raw: string | null): TelaKoc | null {
  const v = (raw ?? '').trim().toLowerCase();
  return TELAS_KOC.includes(v) ? (v as TelaKoc) : null;
}

/** Rota PÚBLICA `/overlay/:matchId` — o Browser Source do OBS, que não tem sessão.
 *
 *  Lê só coleções com `read: if true` (matches, teams, public_profiles, tournaments), as
 *  mesmas da página de acompanhamento `/t/:tournamentId`. Nenhuma regra nova de Firestore. */
@Component({
  selector: 'og-overlay-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OverlayScoreboardComponent,
    OverlayKocBarComponent,
    OverlayKocStandingsComponent,
    OverlayKocQualifiedComponent,
    OverlayKocPreRoundComponent,
    OverlayFinalComponent,
    OverlayDoacaoComponent,
    OverlayPatroComponent,
    OverlayInterviewComponent,
    OverlayTecnicoComponent,
    OverlayMedicoComponent,
    OverlayResumoComponent,
    OverlayPrejogoComponent,
    OverlayRankingComponent,
    OverlayMultiComponent,
    OverlayGradeComponent,
    OverlayIntervaloComponent,
    OverlayTelasComponent,
    OverlayLancesComponent,
    OverlayAtletaComponent,
    OverlayCabineComponent,
    OverlayGrupoComponent,
    OverlayChaveComponent,
    OverlayEventosComponent,
    OverlayDecisivoComponent,
    OverlayBolaoComponent,
    OverlayVotoComponent,
    OverlayDestaqueComponent,
  ],
  providers: [OverlayLiveGateway],
  host: {
    '[class.preview]': 'previewChrome()',
  },
  template: `
    @if (campeoes(); as c) {
      <!-- Fora do .fit: o componente já tem canvas próprio 1920×1080. -->
      <og-overlay-final
        [resultado]="c"
        [torneio]="gateway.tournament()?.name ?? ''"
        [categoria]="podioCategoryName()"
        [quadra]="podioCourtName()"
      />
    }
    <div class="stage">
      <div class="fit">
        @if (duelView(); as duel) {
          <og-overlay-scoreboard
            [view]="duel"
            [teams]="gateway.teams()"
            [categoryName]="categoryName()"
            [courtName]="courtName()"
            [isFinal]="duelFinalMode()"
            [tecnicoSide]="tecnico()?.side ?? null"
            [encolhido]="medico() != null"
            [class.fora]="resumo() != null || tecnico() != null || prejogo() != null || multiNoAr() || gradeNoAr() || intervaloNoAr() || telasNoAr() || lancesNoAr() || cabineNoAr() || grupoNoAr() || chaveNoAr() || eventosNoAr() || decisivoView() != null || bolaoView() != null"
          />
        }
        @if (telaDoResultado(); as board) {
          <og-overlay-koc-standings
            [board]="board"
            [teams]="gateway.teams()"
            [categoryName]="categoryName()"
            [courtName]="courtName()"
            [phaseName]="phaseName()"
            [roundLabel]="roundLabel()"
          />
        }
        @if (telaDasClassificadas(); as board) {
          <og-overlay-koc-qualified
            [board]="board"
            [teams]="gateway.teams()"
            [tournamentName]="gateway.tournament()?.name ?? null"
            [phaseName]="phaseName()"
            [categoryName]="categoryName()"
          />
        }
        <!-- Sempre montado: o @if interno + animate.leave precisa do host vivo pra sair com o slide. -->
        <og-overlay-koc-preround
          [preRound]="preRound()"
          [teams]="gateway.teams()"
          [categoryName]="categoryName()"
          [courtName]="courtName()"
          [roundTitle]="preRoundTitle()"
        />
        @if (kocView(); as koc) {
          <og-overlay-koc-bar
            [view]="koc"
            [teams]="gateway.teams()"
            [categoryName]="categoryName()"
            [categoryGender]="categoryGender()"
            [courtName]="courtName()"
            [position]="kocPosition()"
            [isFinal]="kocBarFinal()"
          />
        }

        <!-- Sempre montada: o animate.leave do card precisa do host vivo. -->
        <og-overlay-tecnico [view]="tecnico()" [teams]="gateway.teams()" [sponsors]="patroItens()" />

        <og-overlay-prejogo [card]="prejogo()" [sponsors]="patroItens()" />
        <og-overlay-bolao [view]="bolaoView()" [teams]="gateway.teams()" />
        <og-overlay-decisivo [view]="decisivoView()" [teams]="gateway.teams()" />
        <og-overlay-eventos [card]="eventosCard()" [mode]="eventosMode()" />
        <og-overlay-chave
          [view]="chaveView()"
          [categoryName]="chaveCategoryName()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [teams]="gateway.teams()"
        />
        <og-overlay-grupo
          [grupo]="grupoView()"
          [todos]="grupoTodos()"
          [mode]="grupoMode()"
          [destaque]="grupoSelecionado()"
          [categoryName]="grupoCategoryName()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [teams]="gateway.teams()"
        />
        <!-- Sempre montado: a cortina de saída precisa do host vivo. -->
        <og-overlay-intervalo
          [config]="intervaloCfg()"
          [view]="intervaloView()"
          [teams]="gateway.teams()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [sponsors]="patroItens()"
        />
        <og-overlay-telas
          [config]="telasCfg()"
          [primeiro]="telasPrimeiro()"
          [proximo]="telasProximo()"
          [teams]="gateway.teams()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [startAt]="gateway.tournament()?.startAt ?? null"
          [sponsors]="patroItens()"
        />
        <og-overlay-lances
          [config]="lancesCfg()"
          [duplas]="lancesDuplas()"
          [court]="courtName()"
          [category]="categoryName()"
          [mudo]="mudo() != null"
          (noAr)="lancesNoAr.set($event)"
        />
        <og-overlay-atleta [config]="atletaCfg()" />
        <og-overlay-cabine
          [config]="cabineCfg()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [court]="courtName()"
          (noAr)="cabineNoAr.set($event)"
        />
        <og-overlay-grade
          [view]="gradeView()"
          [categories]="gateway.tournament()?.categories ?? []"
          [categoryId]="gradeCategory()"
          [teams]="gateway.teams()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [sponsors]="patroItens()"
        />
        <og-overlay-multi
          [cards]="multiCards()"
          [mode]="multiMode()"
          [focusCourtId]="multiFocus()"
          [teams]="gateway.teams()"
          [eventName]="gateway.tournament()?.name ?? ''"
          [sponsors]="patroItens()"
        />
        <og-overlay-ranking [card]="ranking()" [mode]="rankingMode()" [sponsors]="patroItens()" />
        <og-overlay-resumo [view]="resumo()" [teams]="gateway.teams()" [sponsors]="patroItens()" />
        <og-overlay-medico [view]="medico()" [teams]="gateway.teams()" />

        <og-overlay-doacao [config]="doacaoConfig" [show]="cardsNoAr() && doacaoShow()" />
        <og-overlay-patro [itens]="patroItens()" [show]="cardsNoAr() && patroShow()" [visivelSeg]="patroConfig.card.visivelSeg" />
        <og-overlay-voto [view]="votoView()" [show]="votoNoAr()" [instantOut]="doacaoShow()" />
        <og-overlay-destaque [view]="destaqueNoAr()" />
        <!-- Sempre montada: o animate.leave da tarja precisa do host vivo. -->
        <og-overlay-interview [data]="interviewNoAr()" [eventName]="gateway.tournament()?.name ?? ''" [sponsors]="patroItens()" />
      </div>
    </div>
  `,
  styles: `
    :host {
      display: block;
      position: fixed;
      inset: 0;
      width: 100%;
      height: 100%;
      background: transparent;
      overflow: hidden;
    }
    /* Resumo ou tempo técnico no ar: o placar (e a marca) saem com fade e 30 px pra baixo. */
    og-overlay-scoreboard {
      transition:
        opacity 0.6s ease,
        transform 0.6s cubic-bezier(0.22, 1, 0.36, 1);
    }
    og-overlay-scoreboard.fora {
      opacity: 0;
      transform: translateY(30px);
    }
    :host.preview {
      background:
        radial-gradient(1200px 700px at 20% 80%, rgba(255, 106, 26, 0.12), transparent 60%),
        radial-gradient(900px 600px at 80% 20%, rgba(80, 90, 140, 0.28), transparent 55%),
        #1a1b22;
    }

    .stage {
      position: absolute;
      inset: 0;
      overflow: hidden;
      background: transparent;
    }
    .fit {
      position: absolute;
      left: 50%;
      top: 50%;
      width: 1920px;
      height: 1080px;
      transform-origin: 0 0;
      overflow: hidden;
      background: transparent;
    }
  `,
})
export class OverlayPageComponent {
  /** Params da rota chegam por `withComponentInputBinding` — `input()`, nunca `signal()`. */
  readonly matchId = input('');
  /** Modo quadra: `/overlay/:tournamentId/quadra/:courtId`. */
  readonly tournamentId = input('');
  readonly courtId = input('');
  /** `?tela=resultado|classificadas` — fixa a visualização e desliga o rodízio. */
  readonly tela = input<string | null>(null);
  readonly pos = input<string | null>(null);
  /** `?clean` — força fundo transparente (OBS). Sem isto e sem `?preview`, também transparente. */
  readonly clean = input<string | null>(null);
  /** `?preview` — fundo de teste pra depurar no browser (ignorado se `?clean` estiver na URL). */
  readonly preview = input<string | null>(null);
  /** `?mudo` — sem o som dos lances. É como a tela Transmissão do painel embute a prévia: quem
   *  toca o som é a fonte do OBS, não a aba do operador. */
  readonly mudo = input<string | null>(null);
  /** Rota `/transmissao/:tournamentId` (`data: { transmissao: true }`): segue a quadra
   *  escolhida no painel em vez de uma quadra fixa na URL. */
  readonly transmissao = input(false);

  protected readonly gateway = inject(OverlayLiveGateway);
  private readonly host = inject(ElementRef<HTMLElement>);

  /** Fundo de preview só com `?preview` e sem `?clean` — o default fica transparente pro OBS. */
  protected readonly previewChrome = computed(
    () => this.preview() != null && this.clean() == null,
  );

  private readonly telaKoc = signal<TelaKoc>('resultado');
  private readonly telaFixa = computed(() => telaFixadaEm(this.tela()));

  /** Controle do painel; antes do 1º snapshot, o default (= comportamento de antes). */
  private readonly controle = computed<BroadcastControl>(() => this.gateway.control() ?? DEFAULT_BROADCAST_CONTROL);
  /** String, não o controle inteiro: o rodízio só reavalia quando a ESCOLHA muda, não a cada
   *  chave do painel. */
  private readonly escolhaDoPainel = computed(() => this.controle().kocRoundEndScreen);
  private readonly telaDoPainel = computed<TelaKoc | null>(() => panelRoundEndScreen(this.escolhaDoPainel()));
  /** Painel > `?tela=` > rodízio. Nada se escolhe NA tela do ar — ela só exibe. */
  private readonly telaEfetiva = computed<TelaKoc>(
    () => this.telaDoPainel() ?? this.telaFixa() ?? this.telaKoc(),
  );

  /** Torneio do controle: o da rota (quadra/transmissão) ou o da partida (modo partida). */
  private readonly torneioDoControle = computed(
    () => (this.tournamentId() || this.gateway.match()?.tournamentId || '').trim(),
  );
  /** Quadra efetiva. String: o effect que assina a quadra só re-roda quando ela MUDA. */
  private readonly quadraEfetiva = computed(
    () => this.courtId() || (this.transmissao() ? (this.controle().courtId ?? '') : ''),
  );

  private readonly doacaoNoPainel = computed(() => this.controle().graphics.donation);
  private readonly patroNoPainel = computed(() => this.controle().graphics.sponsors);

  /** Tarja recebida; a duração conta do recebimento (ver `nextInterviewAir`). */
  private readonly interviewAir = signal<InterviewAir | null>(null);
  /** Carimbos do último snapshot; `null` = linha de base ainda não registrada. */
  private commandMemory: CommandMemory | null = null;
  protected readonly interviewOnAir = computed(() => {
    const air = this.interviewAir();
    if (!air) return false;
    // Só tarja temporizada lê o relógio — "até tirar" não recalcula a cada segundo.
    return air.data.durationSec == null || interviewVisibleAt(air, this.tick());
  });
  protected readonly interviewNoAr = computed(() =>
    this.interviewOnAir() ? (this.interviewAir()?.data ?? null) : null,
  );

  /** Doação e patrocínio só entram com o controle já resolvido e sem tarja — a tarja toma a
   *  tela, inclusive para um "Mostrar agora". */
  protected readonly cardsNoAr = computed(
    () => this.gateway.controlReady() && !this.interviewOnAir() && this.resumo() == null && this.tecnico() == null && this.prejogo() == null && this.ranking() == null && !this.multiNoAr() && !this.gradeNoAr() && !this.intervaloNoAr() && !this.telasNoAr() && !this.lancesNoAr() && !this.cabineNoAr() && !this.grupoNoAr() && !this.chaveNoAr() && !this.eventosNoAr() && this.decisivoView() == null && this.bolaoView() == null,
  );

  /** O que vai ao ar: regra automática de cada tela E chave do painel; tarja toma a tela.
   *  Antes do controle responder, nada controlável entra (ver `controlReady`). */
  private readonly layers = computed(() => {
    if (!this.gateway.controlReady()) {
      return { duel: false, kocBar: false, kocPreRound: false, roundEnd: false, champions: false, interview: false };
    }
    return overlayLayersOf(
      this.controle(),
      {
        duel: this.duelViewAuto() != null,
        kocBar: this.kocViewAuto() != null,
        kocPreRound: this.preRoundAuto() != null,
        roundEnd: this.standings() != null,
        champions: this.campeoesAuto() != null,
      },
      this.interviewOnAir(),
    );
  });

  /** Muda só quando a partida (ou o fato de estar encerrada) muda. */
  private readonly chaveDoRodizio = computed(() => {
    const m = this.gateway.match();
    return m && isKingOfCourtMatchType(m.matchType) && m.status === 'completed' ? m.id : '';
  });

  /** Relógio de 1 s, lido SÓ pela rodada KOTC — ver `view`. */
  private readonly tick = signal(Date.now());

  /** Jogo agendado pelo auto-agendamento antigo só gravou `courtId`; o nome da quadra sai das
   *  quadras do torneio. */
  private readonly match = computed(() => {
    const m = this.gateway.match();
    if (!m) return null;
    return resolveCourtNames([m], this.gateway.tournament()?.courts ?? [])[0] ?? m;
  });

  /** Final (duelo ou KOTC) já encerrada nesta tela — o placar some; o que fica é o pódio. */
  private readonly finalEncerrada = computed(() => {
    const m = this.match();
    if (!m || m.status !== 'completed') return false;
    if (normalizeMatchType(m.matchType) === 'koc final') return true;
    return finalKindOf(m.matchType) === 'final';
  });

  /** O estreitamento fica no TS; cada formato tem seu componente, não um ramo do outro. */
  private readonly duelViewAuto = computed(() => {
    const v = this.view();
    return v?.kind === 'duel' && !this.finalEncerrada() ? v : null;
  });
  private readonly kocViewAuto = computed(() => {
    const v = this.view();
    // A rodada encerrada dá lugar à classificação — as duas na tela seriam duas verdades
    // disputando o mesmo espaço. Final encerrada também: só o pódio.
    return v?.kind === 'koc' && !this.standings() && !this.finalEncerrada() ? v : null;
  });
  protected readonly duelView = computed(() => (this.layers().duel ? this.duelViewAuto() : null));
  protected readonly kocView = computed(() => (this.layers().kocBar ? this.kocViewAuto() : null));

  /** Elenco da rodada que ainda não começou — antes do apito não há rei nem desafiante, e sem
   *  isto a tela ficava vazia. */
  private readonly preRoundAuto = computed(() => {
    if (this.finalEncerrada()) return null;
    const m = this.match();
    return m ? kocPreRoundOf(m) : null;
  });
  protected readonly preRound = computed(() => (this.layers().kocPreRound ? this.preRoundAuto() : null));

  protected readonly preRoundTitle = computed(() => {
    const m = this.match();
    if (!m) return '';
    return kocRoundTitleOf(
      m.matchType,
      m.koc?.roundLabel ?? 0,
      m.matchNumber,
      this.gateway.totalRounds(),
      {
        poolId: m.koc?.poolId,
        batteryLabel: m.koc?.batteryLabel,
        bracketsInPhase: m.koc?.bracketsInPhase,
      },
    );
  });

  /** Categoria do pódio escolhida no painel; '' = automático. String: o effect que assina as
   *  partidas do torneio só re-roda quando a ESCOLHA muda. */
  private readonly categoriaDoPodio = computed(() => this.controle().championsCategoryId ?? '');

  /** Final decidida da categoria escolhida, em qualquer quadra, com o nome da quadra resolvido. */
  private readonly finalEscolhida = computed(() => {
    const cat = this.categoriaDoPodio();
    if (!cat) return null;
    const m = categoryFinalOf(this.gateway.tournamentMatches(), cat);
    return m ? (resolveCourtNames([m], this.gateway.tournament()?.courts ?? [])[0] ?? m) : null;
  });

  /** Partida de onde sai o pódio: a final da categoria escolhida ou, no automático, a da tela. */
  private readonly partidaDoPodio = computed(() => (this.categoriaDoPodio() ? this.finalEscolhida() : this.match()));

  private campeoesDe(m: TournamentMatch | null): FinalCampeoes | null {
    const r = m ? finalResultOf(m) : null;
    if (!r) return null;
    const face = (teamId: string) => {
      const t = this.gateway.teams().get(teamId);
      return {
        players: (t?.players ?? ['', '']) as [string, string],
        fotos: (t?.photos ?? [null, null]) as [string | null, string | null],
      };
    };
    const campeao = face(r.campeaoTeamId);
    const vice = face(r.viceTeamId);
    return {
      campeao: campeao.players,
      vice: vice.players,
      fotos: campeao.fotos,
      placar: r.placar,
    };
  }

  /** Campeões da partida da TELA — a final KOTC também é uma rodada encerrada, e a classificação
   *  dela não pode disputar o espaço com o pódio. */
  private readonly campeoesDaQuadra = computed(() => this.campeoesDe(this.match()));

  /** Campeões que vão ao ar: os da categoria escolhida no painel ou, no automático, os da tela. */
  private readonly campeoesAuto = computed<FinalCampeoes | null>(() =>
    this.categoriaDoPodio() ? this.campeoesDe(this.finalEscolhida()) : this.campeoesDaQuadra(),
  );

  protected readonly podioCategoryName = computed(() => {
    const m = this.partidaDoPodio();
    return this.gateway.tournament()?.categories.find((c) => c.id === m?.categoryId)?.name ?? null;
  });
  protected readonly podioCourtName = computed(() => this.partidaDoPodio()?.court ?? null);
  protected readonly campeoes = computed(() =>
    this.layers().champions && this.resumo() == null ? this.campeoesAuto() : null,
  );

  /** Classificação da rodada KOTC encerrada. */
  protected readonly standings = computed(() => {
    const m = this.match();
    if (!m || !isKingOfCourtMatchType(m.matchType) || m.status !== 'completed') return null;
    if (this.campeoesDaQuadra()) return null;
    return kocStandingsBoardOf(m, this.gateway.categoryMatches());
  });

  /** Quadro das classificadas da fase — só existe junto com a classificação da rodada. */
  private readonly qualified = computed(() => {
    const m = this.match();
    if (!m || !this.standings()) return null;
    return kocQualifiedBoardOf(m, this.gateway.categoryMatches());
  });

  protected readonly telaDoResultado = computed(() =>
    this.layers().roundEnd && this.telaEfetiva() === 'resultado' ? this.standings() : null,
  );
  protected readonly telaDasClassificadas = computed(() =>
    this.layers().roundEnd && this.telaEfetiva() === 'classificadas' ? this.qualified() : null,
  );

  /** Config fixa da doação (chave PIX nexaGO, tempos padrão). Nada se ajusta NA tela do ar: o que
   *  liga, desliga e mostra agora vem do painel (`broadcast/control`). */
  protected readonly doacaoConfig: OverlayDoacaoConfig = DEFAULT_OVERLAY_DOACAO;
  private readonly doacaoCycle = signal<DoacaoCycleState>(doacaoCycleStop());
  protected readonly doacaoShow = computed(() => this.doacaoCycle().show);
  private doacaoTimer: ReturnType<typeof setTimeout> | null = null;

  private doacaoInput() {
    const cfg = this.doacaoConfig;
    return {
      // `untracked`: este método roda dentro de effects; ler o controle rastreado faria cada
      // clique no painel reiniciar o ciclo. A chave tem effect próprio (construtor).
      enabled: cfg.enabled && untracked(() => this.doacaoNoPainel()),
      hasPix: cfg.pixKey.trim().length > 0,
      atrasoSeg: cfg.atrasoSeg,
      visivelSeg: cfg.visivelSeg,
      intervaloSeg: cfg.intervaloSeg,
    };
  }

  private clearDoacaoTimer(): void {
    if (this.doacaoTimer != null) {
      clearTimeout(this.doacaoTimer);
      this.doacaoTimer = null;
    }
  }

  /** Grava o estado e agenda a próxima transição do ciclo. */
  private runDoacao(state: DoacaoCycleState): void {
    this.clearDoacaoTimer();
    this.doacaoCycle.set(state);
    if (state.waitMs == null) return;
    this.doacaoTimer = setTimeout(() => {
      this.runDoacao(doacaoCycleTick(this.doacaoCycle(), this.doacaoInput()));
    }, state.waitMs);
  }

  protected mostrarDoacao(): void {
    this.runDoacao(doacaoCycleShowNow(this.doacaoInput()));
  }

  /** Tempos fixos do card de patrocinadores; ligar/desligar e "mostrar agora" vêm do painel. */
  protected readonly patroConfig: OverlayPatroConfig = DEFAULT_OVERLAY_PATRO;

  /** Os patrocinadores cadastrados no torneio. */
  protected readonly patroItens = computed<OverlayPatroItem[]>(() =>
    (this.gateway.tournament()?.sponsors ?? []).map((s) => ({ nome: s.name, logo: s.logoUrl })),
  );

  /** Momentos em que o card NÃO entra: pausa (relógio KOTC parado, tempo médico), telas de
   *  resultado/pódio no ar, e a doação no canto — um card de cada vez. */
  private readonly patroOcupado = computed(() => {
    const m = this.match();
    const pausado = m?.status === 'in_progress' && (m.koc?.clock?.pausedAtMs != null || m.medicalTimeout != null);
    const fimDeRodada = this.layers().roundEnd && this.standings() != null;
    return pausado || this.campeoes() != null || fimDeRodada || this.doacaoShow() || this.interviewOnAir() || this.tecnico() != null;
  });

  private readonly patroCycle = signal<PatroCycleState>(patroCycleStop());
  protected readonly patroShow = computed(() => this.patroCycle().show);
  private patroTimer: ReturnType<typeof setTimeout> | null = null;

  private patroInput() {
    const card = this.patroConfig.card;
    return {
      enabled: card.enabled && untracked(() => this.patroNoPainel()),
      count: this.patroItens().length,
      intervaloSeg: card.intervaloSeg,
      visivelSeg: card.visivelSeg,
      ocupado: this.patroOcupado(),
    };
  }

  private runPatro(state: PatroCycleState): void {
    if (this.patroTimer != null) clearTimeout(this.patroTimer);
    this.patroTimer = null;
    this.patroCycle.set(state);
    if (state.waitMs == null) return;
    this.patroTimer = setTimeout(() => {
      this.runPatro(patroCycleTick(this.patroCycle(), this.patroInput()));
    }, state.waitMs);
  }

  protected mostrarPatro(): void {
    this.runPatro(patroCycleShowNow(this.patroInput()));
  }

  // ── Votação do destaque (V1/V2 chamada, V3 destaque eleito) ─────────────────────────────
  // Só lê `tournamentVoting/{tid}` e `votingStandings/{cat}` (públicos). Sem doc = desligada.

  private readonly votoCategoryId = computed(() => this.gateway.match()?.categoryId ?? null);
  /** Assinatura do standings da partida no ar: só com a categoria ligada na config. String:
   *  o effect só re-assina quando a categoria (ou o torneio) MUDA. */
  private readonly votoStandingKey = computed(() => {
    const tid = this.torneioDoControle();
    const cat = this.votoCategoryId();
    const cfg = this.gateway.votingConfig();
    return tid && cat && cfg?.enabled && cfg.categories[cat]?.enabled ? `${tid}|${cat}` : '';
  });
  protected readonly votoView = computed(() =>
    overlayVotoView({
      config: this.gateway.votingConfig(),
      standings: this.gateway.votingStanding(),
      categoryId: this.votoCategoryId(),
      categoryName: this.categoryName() ?? '',
      tournamentId: this.torneioDoControle(),
      athleteBaseUrl: environment.athleteAppUrl,
    }),
  );
  private readonly votoTemConteudo = computed(() => this.votoView().mode !== 'off');
  private readonly votoNoPainel = computed(() => this.controle().graphics.votingCall);
  /** Mesmo ciclo da doação (atraso → no ar → intervalo), com os tempos da chamada. */
  private readonly votoCycle = signal<DoacaoCycleState>(doacaoCycleStop());
  private votoTimer: ReturnType<typeof setTimeout> | null = null;

  /** Categoria pedida no "Destaque eleito" enquanto a faixa tem direito ao ar (12 s). */
  private readonly destaquePedido = signal<string | null>(null);
  private destaqueTimer: ReturnType<typeof setTimeout> | null = null;
  private readonly destaqueKey = computed(() => {
    const tid = this.torneioDoControle();
    const cat = this.destaquePedido();
    return tid && cat ? `${tid}|${cat}` : '';
  });
  /** `null` fora de `announced` (ou sem vencedor): o comando é ignorado, nada vai ao ar. */
  private readonly destaqueView = computed(() => {
    const cat = this.destaquePedido();
    const s = this.gateway.winnerStanding();
    if (!cat || !s || (s.categoryId !== '' && s.categoryId !== cat)) return null;
    const name = this.gateway.tournament()?.categories.find((c) => c.id === cat)?.name ?? '';
    return overlayDestaqueView(s, name);
  });

  private readonly votingLayers = computed(() =>
    votingLayersOf(
      this.controle(),
      { call: this.votoCycle().show && this.votoTemConteudo(), winner: this.destaqueView() != null },
      this.interviewOnAir(),
    ),
  );
  /** Doação acabou de sair e ainda anima a saída (`DOACAO_SAIDA_MS`): a chamada espera. */
  private readonly doacaoSaindo = signal(false);
  private doacaoSaidaTimer: ReturnType<typeof setTimeout> | null = null;
  private doacaoEstavaNoAr = false;
  /** A chamada divide o canto com a doação e cede: as duas nunca no ar juntas — nem na troca
   *  (entra a doação: a chamada sai na hora; sai a doação: a chamada espera a animação). */
  protected readonly votoNoAr = computed(
    () => this.cardsNoAr() && voteCornerShow(this.votingLayers().call, this.doacaoShow() || this.doacaoSaindo()),
  );
  protected readonly destaqueNoAr = computed(() => (this.cardsNoAr() && this.votingLayers().winner ? this.destaqueView() : null));

  private votoInput() {
    return {
      // `untracked`: roda dentro de effects; a chave e o conteúdo têm effect próprio.
      enabled: untracked(() => this.votoNoPainel()),
      hasPix: untracked(() => this.votoTemConteudo()),
      ...VOTO_CYCLE,
    };
  }

  private runVoto(state: DoacaoCycleState): void {
    if (this.votoTimer != null) clearTimeout(this.votoTimer);
    this.votoTimer = null;
    this.votoCycle.set(state);
    if (state.waitMs == null) return;
    this.votoTimer = setTimeout(() => this.runVoto(doacaoCycleTick(this.votoCycle(), this.votoInput())), state.waitMs);
  }

  protected mostrarVoto(): void {
    this.runVoto(doacaoCycleShowNow(this.votoInput()));
  }

  protected mostrarDestaque(categoryId: string): void {
    if (this.destaqueTimer != null) clearTimeout(this.destaqueTimer);
    this.destaquePedido.set(categoryId);
    this.destaqueTimer = setTimeout(() => {
      this.destaqueTimer = null;
      this.destaquePedido.set(null);
    }, DESTAQUE_VISIVEL_MS);
  }

  protected readonly phaseName = computed(() => {
    const m = this.match();
    return m ? kocColumnLabel(m.matchType) : null;
  });

  protected readonly roundLabel = computed(() => this.match()?.koc?.roundLabel ?? 0);

  protected readonly categoryName = computed(() => {
    const m = this.match();
    const tournament = this.gateway.tournament();
    return tournament?.categories.find((c) => c.id === m?.categoryId)?.name ?? null;
  });

  protected readonly categoryGender = computed(() => {
    const m = this.match();
    const tournament = this.gateway.tournament();
    return tournament?.categories.find((c) => c.id === m?.categoryId)?.gender ?? null;
  });

  protected readonly courtName = computed(() => this.match()?.court ?? null);

  /** A faixa do KOTC ocupa a largura toda: só aceita subir ou descer. */
  protected readonly kocPosition = computed<'top' | 'bottom'>(() =>
    this.pos() === 'top' ? 'top' : 'bottom',
  );

  /** Grande final do painel (`null` = seguir o matchType). */
  private readonly finalPref = computed(() => finalPrefOf(this.controle().finalMode));

  private readonly matchIsKocFinal = computed(
    () => normalizeMatchType(this.match()?.matchType ?? '') === 'koc final',
  );

  /** Barra em visual Grande final — partida final e/ou preferência compartilhada. */
  protected readonly kocBarFinal = computed(() =>
    overlayFinalModeOf(this.matchIsKocFinal(), this.finalPref()),
  );

  /** Mesmo modo no placar de duelo (selo + borda de luz). */
  protected readonly duelFinalMode = computed(() => {
    const m = this.match();
    const isFinal = m ? finalKindOf(m.matchType) === 'final' : false;
    return overlayFinalModeOf(isFinal, this.finalPref());
  });

  /** Automático do 21º ponto que esta tela enxerga sozinha (opção do torneio) — ver
   *  `overlay-tecnico.ts`. O início é o relógio desta tela; o doc não guarda nada dele. */
  private readonly tecnicoAuto = signal<TecnicoAutoState | null>(null);
  private tecnicoBaselineDone = false;
  private readonly tecnicoAutoKey = computed(() =>
    tecnicoAutoKeyOf(this.match(), this.gateway.tournament()?.autoTechnicalTimeout === true),
  );

  /** Tempo técnico no ar: o gravado pela mesa tem prioridade sobre o que o overlay viu sozinho. */
  protected readonly tecnico = computed<OverlayTecnicoView | null>(() => {
    if (!this.layers().duel || this.resumo() != null) return null;
    const v = this.duelViewAuto();
    const nowMs = this.tick();
    return (
      tecnicoManualOf(this.match(), v, nowMs, this.categoryName()) ??
      tecnicoAutoViewOf(this.tecnicoAuto(), this.tecnicoAutoKey(), v, nowMs, this.categoryName())
    );
  });

  /** Pré-jogo no ar: o painel monta o card e liga a chave. A tarja de entrevista toma a tela. */
  protected readonly prejogo = computed(() => {
    const p = this.controle().prejogo;
    return this.gateway.controlReady() && p.on && !this.interviewOnAir() ? p.card : null;
  });

  protected readonly rankingMode = computed(() => this.controle().ranking.mode);

  /** Multi-quadras no ar: lê as partidas do torneio (públicas) e atualiza a cada ponto. A tarja de
   *  entrevista toma a tela. */
  protected readonly multiNoAr = computed(
    () => this.gateway.controlReady() && this.controle().multi.on && !this.interviewOnAir(),
  );
  /** Momento decisivo: o alerta entra sozinho no set point, match point e tie-break da partida da
   *  tela (liga/desliga no painel, `graphics.decisivo`) e cobre o placar enquanto dura. */
  private readonly decisivoState = signal<DecisivoState>(DECISIVO_INICIAL);
  protected readonly decisivoView = computed(() => {
    if (!this.layers().duel || !this.controle().graphics.decisivo) return null;
    const m = this.match();
    const v = this.view();
    if (!m || v?.kind !== 'duel') return null;
    return decisivoViewOf(this.decisivoState(), m, v, { court: this.courtName(), category: this.categoryName() });
  });

  /** Bolão ao vivo: divisão dos palpites da partida da tela (contados por polling no gateway). O
   *  Momento decisivo (mesmo lugar da tela) tem prioridade enquanto está no ar. */
  protected readonly bolaoNoAr = computed(() => this.gateway.controlReady() && this.controle().bolao.on && !this.interviewOnAir());
  /** Chave ESTÁVEL da assinatura: o snapshot da partida é objeto novo a cada ponto, e reassinar zeraria a contagem. */
  private readonly bolaoChave = computed(() => {
    const m = this.match();
    return this.bolaoNoAr() && m && m.teamAId !== '' && m.teamBId !== '' && m.tournamentId ? [m.tournamentId, m.id, m.teamAId, m.teamBId].join('|') : '';
  });
  protected readonly bolaoView = computed(() => {
    if (!this.bolaoNoAr() || this.decisivoView() != null) return null;
    const m = this.match();
    const v = this.view();
    const contagem = this.gateway.palpites();
    if (!m || v?.kind !== 'duel' || !contagem) return null;
    return bolaoViewOf(m, v, contagem, this.tick(), { court: this.courtName(), category: this.categoryName() });
  });

  /** Próximos eventos no ar: card montado pelo painel (as vagas exigem login pra contar). */
  protected readonly eventosNoAr = computed(
    () => this.gateway.controlReady() && this.controle().eventos.on && this.controle().eventos.card != null && !this.interviewOnAir(),
  );
  protected readonly eventosCard = computed(() => (this.eventosNoAr() ? this.controle().eventos.card : null));
  protected readonly eventosMode = computed(() => this.controle().eventos.mode);

  /** Chaves no ar: a chave eliminatória da categoria, desenhada das partidas públicas. */
  protected readonly chaveNoAr = computed(
    () => this.gateway.controlReady() && this.controle().chave.on && !this.interviewOnAir(),
  );
  private readonly chaveCategoriaId = computed(
    () => this.controle().chave.categoryId ?? categoriesWithChave(this.gateway.tournamentMatches())[0] ?? null,
  );
  protected readonly chaveCategoryName = computed(
    () => this.gateway.tournament()?.categories.find((c) => c.id === this.chaveCategoriaId())?.name ?? '',
  );
  protected readonly chaveView = computed(() =>
    this.chaveNoAr() ? chaveViewOf(this.gateway.tournamentMatches(), this.chaveCategoriaId()) : null,
  );

  /** Tabela do grupo no ar: classificação calculada das partidas públicas do torneio. */
  protected readonly grupoNoAr = computed(
    () => this.gateway.controlReady() && this.controle().grupo.on && !this.interviewOnAir(),
  );
  protected readonly grupoMode = computed(() => this.controle().grupo.mode);
  private readonly grupoCategoria = computed(() => {
    const t = this.gateway.tournament();
    const id = this.controle().grupo.categoryId ?? categoriesWithGroups(this.gateway.tournamentMatches())[0] ?? null;
    return { id, cat: t?.categories.find((c) => c.id === id) ?? null };
  });
  protected readonly grupoCategoryName = computed(() => this.grupoCategoria().cat?.name ?? '');
  /** Classificados por grupo: o valor com que a chave foi gerada, senão o da categoria, senão 2. */
  private readonly qualifiersPerGroup = computed(() => {
    const cat = this.grupoCategoria().cat;
    return cat ? effectiveQualifiersPerGroup(cat) : 2;
  });
  /** Modo "melhores campanhas": total da classificação geral que avança; 0 = por grupo. */
  private readonly overallQualifiers = computed(() => {
    const cat = this.grupoCategoria().cat;
    return cat ? effectiveOverallQualifiers(cat) : 0;
  });
  protected readonly grupoTodos = computed(() =>
    this.grupoNoAr()
      ? gruposViewOf(this.gateway.tournamentMatches(), this.grupoCategoria().id, this.qualifiersPerGroup(), this.overallQualifiers())
      : [],
  );
  /** Letra escolhida no painel; sem escolha (ou inexistente), o primeiro grupo. */
  protected readonly grupoSelecionado = computed(() => {
    const todos = this.grupoTodos();
    const want = this.controle().grupo.group;
    return todos.find((g) => g.key === want)?.key ?? todos[0]?.key ?? null;
  });
  protected readonly grupoView = computed(() => this.grupoTodos().find((g) => g.key === this.grupoSelecionado()) ?? null);

  /** Intervalo no ar: textos e contagem do painel; "A seguir" e resultados das partidas públicas. */
  protected readonly intervaloCfg = computed(() => {
    const i = this.controle().intervalo;
    return this.gateway.controlReady() && i.on && !this.interviewOnAir() ? i : null;
  });
  protected readonly intervaloNoAr = computed(() => this.intervaloCfg() != null);
  protected readonly intervaloView = computed(() => {
    if (!this.intervaloNoAr()) return null;
    const t = this.gateway.tournament();
    return intervaloViewOf(
      this.gateway.tournamentMatches(),
      t?.courts ?? [],
      (id) => t?.categories.find((c) => c.id === id)?.name ?? null,
      this.tick(),
    );
  });

  /** Início/Fim no ar: tela e contagem do painel; "Primeiro jogo" das partidas, próxima etapa do card de eventos. */
  protected readonly telasCfg = computed(() => {
    const t = this.controle().telas;
    return this.gateway.controlReady() && t.on && !this.interviewOnAir() ? t : null;
  });
  /** Lances: disparo do painel; nomes das duplas da partida ao vivo da quadra. */
  protected readonly lancesNoAr = signal(false);
  protected readonly cabineNoAr = signal(false);
  protected readonly cabineCfg = computed(() => (this.gateway.controlReady() ? this.controle().comentaristas : null));
  protected readonly atletaCfg = computed(() => (this.gateway.controlReady() ? this.controle().atleta : null));
  protected readonly lancesCfg = computed(() => (this.gateway.controlReady() ? this.controle().lances : null));
  protected readonly lancesDuplas = computed(() => {
    const m = this.match();
    const teams = this.gateway.teams();
    return [
      lanceDuplaOf(m ? teams.get(m.teamAId)?.players : null, 'Dupla A'),
      lanceDuplaOf(m ? teams.get(m.teamBId)?.players : null, 'Dupla B'),
    ] as const;
  });
  protected readonly telasNoAr = computed(() => this.telasCfg() != null);
  protected readonly telasPrimeiro = computed(() => {
    if (this.telasCfg()?.tela !== 'ini') return null;
    const t = this.gateway.tournament();
    return intervaloViewOf(this.gateway.tournamentMatches(), t?.courts ?? [], (id) => t?.categories.find((c) => c.id === id)?.name ?? null, this.tick()).next;
  });
  protected readonly telasProximo = computed(() => (this.telasCfg()?.tela === 'fim' ? (this.controle().eventos.card?.items[0] ?? null) : null));

  /** Grade do dia no ar: programação lida das partidas do torneio (públicas). */
  protected readonly gradeNoAr = computed(
    () => this.gateway.controlReady() && this.controle().grade.on && !this.interviewOnAir(),
  );
  protected readonly gradeCategory = computed(() => this.controle().grade.categoryId);
  protected readonly gradeView = computed(() =>
    this.gradeNoAr()
      ? gradeViewOf(this.gateway.tournamentMatches(), this.gateway.tournament()?.courts ?? [], this.tick())
      : null,
  );
  protected readonly multiMode = computed(() => this.controle().multi.mode);
  protected readonly multiFocus = computed(() => this.controle().multi.focusCourtId);
  protected readonly multiCards = computed(() => {
    if (!this.multiNoAr()) return [];
    const t = this.gateway.tournament();
    return multiCardsOf(
      this.gateway.tournamentMatches(),
      t?.courts ?? [],
      (id) => t?.categories.find((c) => c.id === id)?.name ?? null,
      this.tick(),
    );
  });

  /** Ranking Top 10 no ar: tela cheia opaca que cobre o resto. A tarja de entrevista toma a tela. */
  protected readonly ranking = computed(() => {
    const r = this.controle().ranking;
    return this.gateway.controlReady() && r.on && !this.interviewOnAir() ? r.card : null;
  });

  /** Resumo aberto sozinho no fim do jogo: id da partida (some quando o jogo muda, é desfeito ou
   *  passam `RESUMO_AUTO_MAX_MS`). O manual vem do painel (`summaryOn`). */
  private readonly resumoAuto = signal<string | null>(null);
  private resumoMemo: { id: string; completed: boolean } | null = null;
  private resumoTimers: ReturnType<typeof setTimeout>[] = [];

  private limparResumoTimers(): void {
    this.resumoTimers.forEach(clearTimeout);
    this.resumoTimers = [];
  }

  /** Só duelo tem Resumo; a partida precisa já ter pontos. */
  private readonly resumoEventsId = computed(() => {
    const v = this.view();
    const m = this.match();
    return v?.kind === 'duel' && m && m.status !== 'scheduled' ? m.id : '';
  });

  protected readonly resumo = computed<ResumoView | null>(() => {
    const m = this.match();
    const v = this.view();
    if (!m || v?.kind !== 'duel' || !this.gateway.controlReady() || this.interviewOnAir()) return null;
    if (!this.controle().summaryOn && this.resumoAuto() !== m.id) return null;
    return resumoOf(m, v, this.gateway.pointEvents(), {
      categoryName: this.categoryName(),
      courtName: this.courtName(),
    });
  });

  /** Atendimento médico no ar — sem patrocinadores, e o placar encolhe (o jogo está parado). */
  protected readonly medico = computed<OverlayMedicoView | null>(() =>
    this.layers().duel && this.resumo() == null ? medicoOf(this.match(), this.duelViewAuto(), this.tick()) : null,
  );

  private readonly view = computed(() => {
    const m = this.match();
    if (!m) return null;
    // Só a rodada KOTC tem relógio. Ler o tique num duelo faria a tela recalcular a cada
    // segundo sem nada mudar.
    const nowMs = isKingOfCourtMatchType(m.matchType) ? this.tick() : 0;
    return overlayViewOf(m, nowMs, this.gateway.totalRounds());
  });

  constructor() {
    const destroyRef = inject(DestroyRef);

    // Canvas lógico 1920×1080: no OBS a fonte já é Full HD (escala 1); no browser
    // encolhe pra caber na janela sem cortar o placar.
    afterNextRender(() => {
      const root = this.host.nativeElement;
      const fit = root.querySelector('.fit') as HTMLElement | null;
      if (!fit) return;
      const aplicar = () => {
        const s = Math.min(root.clientWidth / 1920, root.clientHeight / 1080);
        fit.style.transform = `scale(${s}) translate(-50%, -50%)`;
      };
      aplicar();
      const obs = new ResizeObserver(aplicar);
      obs.observe(root);
      destroyRef.onDestroy(() => obs.disconnect());
    });

    // Rodízio entre as duas telas do fim de rodada. A dependência é uma CHAVE ESTÁVEL (o id da
    // partida encerrada), não um computed que muda a cada snapshot — senão o timer reinicia pra
    // sempre e nenhuma tela chega a trocar.
    effect((onCleanup) => {
      const chave = this.chaveDoRodizio();
      // Seguindo a quadra, o ciclo roda UMA vez: depois das classificadas a quadra passa pra
      // próxima rodada ("Próximos em quadra" — ver `KOC_FIM_DE_RODADA_MS`), e voltar ao resultado
      // piscaria a tabela antes da troca. Na partida fixa da URL não há próxima, então reveza.
      const umaVez = this.quadraEfetiva() !== '';
      this.telaKoc.set('resultado');
      // Visualização fixada na URL ou escolhida na mão não reveza.
      if (!chave || this.telaFixa() || this.telaDoPainel()) return;
      let timer: ReturnType<typeof setTimeout>;
      const agenda = (tela: TelaKoc) => {
        if (umaVez && tela === 'classificadas') return;
        timer = setTimeout(
          () => {
            const proxima: TelaKoc = tela === 'resultado' ? 'classificadas' : 'resultado';
            this.telaKoc.set(proxima);
            agenda(proxima);
          },
          tela === 'resultado' ? KOC_RESULTADO_MS : KOC_CLASSIFICADAS_MS,
        );
      };
      agenda('resultado');
      onCleanup(() => clearTimeout(timer));
    });

    effect((onCleanup) => {
      const quadra = this.quadraEfetiva();
      const torneio = this.tournamentId();
      if (quadra && torneio) {
        onCleanup(this.gateway.startCourt(torneio, quadra));
        return;
      }
      if (this.transmissao() && torneio) {
        onCleanup(this.gateway.startTournament(torneio));
        return;
      }
      const id = this.matchId();
      if (!id) return;
      onCleanup(this.gateway.start(id));
    });

    effect((onCleanup) => {
      const torneio = this.torneioDoControle();
      if (!torneio) return;
      onCleanup(this.gateway.watchControl(torneio));
    });

    // Momento decisivo: a máquina avança a cada snapshot da partida e a cada segundo (o "Salvo" e o
    // aviso de tie-break expiram por tempo). Idempotente: sem mudança, mantém o mesmo estado.
    effect(() => {
      const m = this.match();
      const v = this.view();
      const now = this.tick();
      untracked(() => {
        const duel = v?.kind === 'duel' ? v : null;
        const prev = this.decisivoState();
        const next = decisivoNext(prev, {
          matchId: m?.id ?? '',
          sit: decisivoSituacaoOf(m, duel),
          sets: duel ? [duel.setsA, duel.setsB] : [0, 0],
          encerrada: m?.status === 'completed',
          nowMs: now,
        });
        if (next !== prev) this.decisivoState.set(next);
      });
    });

    // Bolão: conta os palpites da partida enquanto a tela estiver no ar (chave estável = ids).
    effect((onCleanup) => {
      const [torneio, partida, a, b] = this.bolaoChave().split('|');
      if (!torneio || !partida || !a || !b) return;
      onCleanup(this.gateway.watchPalpites(torneio, partida, a, b));
    });

    // Multi-quadras: assina as partidas do torneio só enquanto a tela está no ar e resolve os
    // elencos das partidas mostradas.
    effect((onCleanup) => {
      const torneio = this.torneioDoControle();
      if (!(this.multiNoAr() || this.gradeNoAr() || this.intervaloNoAr() || this.telasNoAr() || this.grupoNoAr() || this.chaveNoAr()) || !torneio) return;
      onCleanup(this.gateway.watchTournamentMatches(torneio));
    });
    effect(() => {
      const gradeIds = (this.gradeView()?.rows ?? []).flatMap((r) => r.cells.flat().flatMap((c) => [c.a.teamId, c.b.teamId]));
      const iv = this.intervaloView();
      const tp = this.telasPrimeiro();
      const intervaloIds = tp ? [tp.a.teamId, tp.b.teamId] : iv ? [iv.next, ...iv.following].flatMap((g) => (g ? [g.a.teamId, g.b.teamId] : [])).concat(iv.results.flatMap((r) => [r.winner.teamId, r.loser.teamId])) : [];
      const chaveIds = this.chaveView()?.nodes.flatMap((n) => [n.a.teamId, n.b.teamId]) ?? [];
      const grupoIds = this.grupoTodos().flatMap((g) => g.rows.map((r) => r.teamId));
      const ids = [...chaveIds, ...grupoIds, ...this.multiCards().flatMap((c) => [c.a.teamId, c.b.teamId]), ...gradeIds, ...intervaloIds].filter((id) => id !== '');
      if (ids.length > 0) untracked(() => this.gateway.ensureTeams(ids));
    });

    // Pódio de categoria escolhida: assina as partidas do torneio só enquanto houver escolha, e
    // resolve nome/foto de campeão e vice, que podem não estar em nenhuma partida da tela.
    effect((onCleanup) => {
      const cat = this.categoriaDoPodio();
      const torneio = this.torneioDoControle();
      if (!cat || !torneio) return;
      onCleanup(this.gateway.watchTournamentMatches(torneio));
    });
    effect(() => {
      const m = this.finalEscolhida();
      const r = m ? finalResultOf(m) : null;
      if (r) untracked(() => this.gateway.ensureTeams([r.campeaoTeamId, r.viceTeamId]));
    });

    // Comandos do painel: o 1º snapshot é a LINHA DE BASE (recarregar o OBS não repete um
    // "mostrar agora" antigo nem reabre tarja temporizada); daí pra frente, carimbo novo = ação.
    effect(() => {
      const c = this.gateway.control();
      if (!c) return;
      untracked(() => {
        const isBaseline = this.commandMemory === null;
        const step = nextCommandStep(this.commandMemory, c);
        this.commandMemory = step.memory;
        this.interviewAir.set(nextInterviewAir(this.interviewAir(), c.interview, isBaseline, Date.now()));
        if (step.donationNow) this.mostrarDoacao();
        if (step.sponsorsNow) this.mostrarPatro();
        if (step.votingCallNow) this.mostrarVoto();
        if (step.votingWinnerCategoryId) this.mostrarDestaque(step.votingWinnerCategoryId);
      });
    });

    // Votação: config do torneio; standings da categoria da partida no ar; e o da categoria do
    // "Destaque eleito" só enquanto ele está pedido.
    effect((onCleanup) => {
      const torneio = this.torneioDoControle();
      if (!torneio) return;
      onCleanup(this.gateway.watchVotingConfig(torneio));
    });
    effect((onCleanup) => {
      const [torneio, cat] = this.votoStandingKey().split('|');
      if (!torneio || !cat) return;
      onCleanup(this.gateway.watchVotingStanding(torneio, cat));
    });
    effect((onCleanup) => {
      const [torneio, cat] = this.destaqueKey().split('|');
      if (!torneio || !cat) return;
      onCleanup(this.gateway.watchWinnerStanding(torneio, cat));
    });
    // Chamada: chave desligada ou nada a chamar (sem votação aberta na categoria) para o ciclo;
    // ligada com conteúdo (re)começa do atraso, sem derrubar o que já roda.
    effect(() => {
      const ligada = this.votoNoPainel();
      const tem = this.votoTemConteudo();
      untracked(() => {
        if (!ligada || !tem) {
          if (this.votoCycle().phase !== 'off') this.runVoto(doacaoCycleStop());
          return;
        }
        if (this.votoCycle().phase === 'off') this.runVoto(doacaoCycleStart(this.votoInput()));
      });
    });

    // Saída da doação: segura a chamada pelo tempo da animação de saída.
    effect(() => {
      const noAr = this.doacaoShow();
      untracked(() => {
        if (this.doacaoSaidaTimer != null) clearTimeout(this.doacaoSaidaTimer);
        this.doacaoSaidaTimer = null;
        if (!noAr && this.doacaoEstavaNoAr) {
          this.doacaoSaindo.set(true);
          this.doacaoSaidaTimer = setTimeout(() => this.doacaoSaindo.set(false), DOACAO_SAIDA_MS);
        } else {
          this.doacaoSaindo.set(false);
        }
        this.doacaoEstavaNoAr = noAr;
      });
    });

    // Chaves de doação/patrocínio: desligar para o ciclo; religar recomeça do início.
    effect(() => {
      const ligada = this.doacaoNoPainel();
      untracked(() => this.runDoacao(ligada ? doacaoCycleStart(this.doacaoInput()) : doacaoCycleStop()));
    });
    effect(() => {
      const ligado = this.patroNoPainel();
      untracked(() => this.runPatro(ligado ? patroCycleStart(this.patroInput()) : patroCycleStop()));
    });

    // Os ciclos (doação 3 s → 20 s no ar → 90 s fora; patrocinadores a cada intervalo) começam
    // pelos effects das chaves acima; aqui só os timers morrem com a tela.
    destroyRef.onDestroy(() => {
      this.clearDoacaoTimer();
      if (this.patroTimer != null) clearTimeout(this.patroTimer);
      if (this.votoTimer != null) clearTimeout(this.votoTimer);
      if (this.doacaoSaidaTimer != null) clearTimeout(this.doacaoSaidaTimer);
      if (this.destaqueTimer != null) clearTimeout(this.destaqueTimer);
    });
    // A lista chega depois do overlay abrir (snapshot do torneio): quando passa a ter (ou deixa
    // de ter) patrocinador, o ciclo (re)começa — mas nunca derruba um card que está no ar.
    const temPatro = computed(() => this.patroItens().length > 0);
    effect(() => {
      temPatro();
      untracked(() => {
        if (this.patroCycle().phase === 'visible' && temPatro()) return;
        this.runPatro(patroCycleStart(this.patroInput()));
      });
    });

    // Log de pontos do Resumo: só enquanto há duelo com jogo começado.
    effect((onCleanup) => {
      const id = this.resumoEventsId();
      if (!id) return;
      onCleanup(this.gateway.watchPointEvents(id));
    });
    // Resumo automático: a TRANSIÇÃO ao vivo → encerrada (não o estado) abre, 4,5 s depois do
    // ponto final. Recarregar o OBS numa partida já encerrada não reabre o resumo.
    effect(() => {
      const m = this.match();
      untracked(() => {
        const completed = m?.status === 'completed';
        const prev = this.resumoMemo;
        this.resumoMemo = m ? { id: m.id, completed } : null;
        if (!m || prev?.id !== m.id || !completed) {
          this.limparResumoTimers();
          if (this.resumoAuto() != null && (!m || this.resumoAuto() !== m.id || !completed)) this.resumoAuto.set(null);
          return;
        }
        if (prev.completed || this.resumoAuto() === m.id || this.resumoTimers.length > 0) return;
        const id = m.id;
        this.resumoTimers.push(
          setTimeout(() => {
            this.resumoAuto.set(id);
            this.resumoTimers.push(setTimeout(() => this.resumoAuto.set(null), RESUMO_AUTO_MAX_MS));
          }, RESUMO_AUTO_DELAY_MS),
        );
      });
    });
    destroyRef.onDestroy(() => this.limparResumoTimers());

    // Automático do 21: só decide com partida E torneio na mão (a opção mora no torneio); essa
    // 1ª leitura completa é a linha de base.
    effect(() => {
      const key = this.tecnicoAutoKey();
      const m = this.match();
      const ready = this.gateway.tournament() != null;
      untracked(() => {
        if (!m || !ready) return;
        const baseline = !this.tecnicoBaselineDone;
        this.tecnicoBaselineDone = true;
        const prev = this.tecnicoAuto();
        const next = tecnicoAutoNext(prev, { key, baseline, docActive: tecnicoDocNoPlacar(m), nowMs: Date.now() });
        if (next !== prev) this.tecnicoAuto.set(next);
      });
    });

    const handle = setInterval(() => this.tick.set(Date.now()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(handle));
  }
}
