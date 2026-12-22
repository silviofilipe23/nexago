import { DestroyRef, Injectable, computed, effect, inject, signal, untracked } from '@angular/core';
import { getApps, initializeApp } from 'firebase/app';
import { getFirestore, type Firestore, type Unsubscribe } from 'firebase/firestore';
import { environment } from '../../environments/environment';
import { AuthService } from '../auth/auth.service';
import { buildGroupStandings, distinctPoolIds, fetchMatchesForTournament, watchMatchesForTournament, type TournamentMatch } from '../data/matches-repository';
import { fetchPublicProfilesByIds, type AthletePublicProfile } from '../data/public-profiles-repository';
import { fetchTeamsByIds, type ArenaTeam } from '../data/teams-repository';
import { fetchTournamentAnnouncements, type TournamentAnnouncement } from '../data/tournament-announcements-repository';
import { watchMyRegistrations, type AthleteTournamentRegistration } from '../data/tournament-registrations-repository';
import { fetchCategoryEnrolledCounts, fetchTournament, type TournamentCategoryOffer, type TournamentSummary } from '../data/tournaments-repository';
import { fetchMyTournamentReview, watchTournamentReviewInvite } from '../data/tournament-reviews-repository';
import type { OrganizerNameLookup } from '../data/organizer-name-lookup';
import { PublicTournamentReviewsSource } from '../data/public-tournament-reviews.source';
import { TournamentLiveStreamSource } from '../data/tournament-live-stream.source';
import type { TournamentLiveStream } from '@nexago/live-stream';
import {
  shouldLoadMyReview,
  type MyReviewStatus,
  type MyTournamentReview,
  type OrganizerReputation,
  type PublicReviewSummary,
  type TournamentReviewInvite,
} from '../data/tournament-reviews';
import {
  duoAvatarsOf,
  duoInitialsOf,
  duoNameOf,
  duoPlayersOf,
  type DuoPlayer as DuoPlayerType,
} from './duo-identity';
import { isKingOfBeachCategory, kobGenderOf, teamIdsToHydrateOf } from './kob/kob-category';
import { kobAthleteNameOf, kobAthletePlayerOf, kobSideIdentityOf } from './kob/kob-identity';
import { eventDayOf } from './tournament-days';
import {
  defaultTabOf,
  hasPredictableMatchup,
  isMyMatch,
  liveMatchesOf,
  myDayTimeline,
  myMatches,
  nextMatchOf,
  sideOf,
  visibleTabsOf,
  type MatchSide,
  type TournamentTabId,
} from './tournament-live.selectors';

/** Um lado da partida pronto para a tela, em qualquer formato. */
export interface MatchSideIdentity {
  name: string;
  players: [DuoPlayerType, DuoPlayerType];
  /** O atleta logado joga deste lado. */
  mine: boolean;
  /** Lado ainda sem ninguém ("Vencedor do jogo 3", "1º e 4º classificados"). */
  tbd: boolean;
}

function createFirestore(): Firestore | null {
  const cfg = environment.firebase;
  if (cfg == null || (cfg.apiKey ?? '').length === 0) return null;
  const app = getApps().length ? getApps()[0]! : initializeApp(cfg);
  return getFirestore(app);
}

// `DuoPlayer` e as regras de nome/retrato da dupla moram em `./duo-identity`, compartilhadas com
// a HOME do atleta (que monta o card de campanha sem entrar na rota do torneio). Re-exportado
// aqui porque onze arquivos já importam o tipo deste módulo.
export type { DuoPlayer } from './duo-identity';

/** Intervalos do relógio: 1s enquanto alguma tela mostra placar ao vivo (o cronômetro "0:52 em
 *  quadra" precisa disso), 60s no resto do tempo — a contagem regressiva do card de próxima
 *  partida é exibida em minutos e não justifica um tick por segundo. */
const TICK_LIVE_MS = 1_000;
const TICK_IDLE_MS = 60_000;

/**
 * Fonte única de dados de um torneio para todas as abas + a tela de partida.
 *
 * É providenciado no `TournamentShellComponent` (NÃO em `root`): nasce ao entrar no torneio e
 * morre ao sair, junto com o listener. Sem isso cada aba refaria a mesma cadeia de fetches —
 * hoje `tournament-brackets` sozinho encadeia quatro.
 *
 * Tempo real é opt-in por tela: `acquireLive()` liga o `onSnapshot` e devolve a função de
 * baixa. Enquanto houver ao menos um assinante o listener fica de pé; ao chegar em zero volta
 * ao `getDocs` one-shot. Só a aba Hoje e o detalhe da partida assinam.
 */
@Injectable()
export class TournamentLiveStore {
  private readonly auth = inject(AuthService);
  private readonly destroyRef = inject(DestroyRef);
  private readonly publicReviews = inject(PublicTournamentReviewsSource);
  private readonly liveStreamSource = inject(TournamentLiveStreamSource);
  private readonly db = createFirestore();
  private readonly projectId = environment.firebase.projectId ?? '';

  private unsubscribeMatches: Unsubscribe | null = null;
  private liveSubscribers = 0;
  private tickHandle: ReturnType<typeof setInterval> | undefined;
  private loadToken = 0;
  /** Ids de `teams` já pedidos na última hidratação que deu certo — ver `openLiveListener`. */
  private hydratedTeamIds: ReadonlySet<string> = new Set();

  readonly tournamentId = signal('');
  readonly loading = signal(true);
  readonly tournament = signal<TournamentSummary | null>(null);
  readonly matches = signal<readonly TournamentMatch[]>([]);
  readonly announcements = signal<readonly TournamentAnnouncement[]>([]);
  readonly myRegistrations = signal<readonly AthleteTournamentRegistration[]>([]);
  readonly enrolledByCategory = signal<ReadonlyMap<string, number>>(new Map());
  readonly isLiveConnected = signal(false);
  /** Live do YouTube no ar (player da Visão geral e da partida); `null` = sem live. */
  readonly liveStream = signal<TournamentLiveStream | null>(null);
  /** Convite do atleta para avaliar ESTE torneio (`users/{uid}/tournamentReviewInvites/{id}`). */
  readonly reviewInvite = signal<TournamentReviewInvite | null>(null);
  /** A avaliação do próprio atleta — só é lida depois de o convite dizer `submitted`. */
  readonly myReview = signal<MyTournamentReview | null>(null);
  /** Estado da leitura de `myReview`: o diálogo só monta o formulário de edição em `ready`. */
  readonly myReviewStatus = signal<MyReviewStatus>('idle');
  /** Resumo público da avaliação (`tournamentReviewSummaries/{id}`), ao vivo — selo e seção. */
  readonly reviewSummary = signal<PublicReviewSummary | null>(null);
  /** Reputação pública do organizador do torneio, ao vivo. */
  readonly organizerReputation = signal<OrganizerReputation | null>(null);
  /** Nome do organizador (`organizerPublicProfiles`, senão `public_profiles`) e se ele tem página
   *  pública — `null` esconde a linha. */
  readonly organizer = signal<OrganizerNameLookup | null>(null);
  /** Computed para o efeito do organizador não reabrir a cada `tournament.set` do mesmo dono. */
  private readonly managerId = computed(() => this.tournament()?.managerId ?? null);

  /** Exposto para as abas que precisam de uma consulta pontual fora do escopo do store
   *  (a Visão geral carrega ligas só para a linha de contexto). */
  get firestore(): Firestore | null {
    return this.db;
  }

  private readonly teams = signal<ReadonlyMap<string, ArenaTeam>>(new Map());
  private readonly profiles = signal<ReadonlyMap<string, AthletePublicProfile>>(new Map());

  /** Relógio compartilhado — tudo que depende de "agora" lê este signal em vez de `new Date()`,
   *  senão o valor congela (computed não reavalia sozinho com o tempo). */
  readonly now = signal(new Date());

  readonly myTeamIds = computed<ReadonlySet<string>>(() => {
    const ids = this.myRegistrations()
      .map((r) => r.teamId)
      .filter((id): id is string => id != null && id.length > 0);
    return new Set(ids);
  });

  readonly myCategoryIds = computed<ReadonlySet<string>>(() => new Set(this.myRegistrations().map((r) => r.categoryId)));

  readonly isRegistered = computed(() => this.myRegistrations().length > 0);

  readonly myMatches = computed(() => myMatches(this.matches(), this.myTeamIds()));

  readonly nextMatch = computed(() => nextMatchOf(this.matches(), this.myTeamIds()));

  readonly dayTimeline = computed(() => {
    const t = this.tournament();
    // `eventDayOf` devolve null fora da janela do evento — e também quando o torneio não declara
    // as duas datas, caso em que a regra antiga (só as agendadas) segue valendo.
    const running = eventDayOf(t?.startAt, t?.endAt, this.now()) != null;
    return myDayTimeline(this.matches(), this.myTeamIds(), this.now(), running);
  });

  /** A categoria que o Focus escolhe sozinho: a da próxima partida, ou a primeira inscrição. */
  readonly focusAutoCategoryId = computed<string | null>(() => {
    const next = this.nextMatch();
    if (next) return next.categoryId;
    const [first] = [...this.myCategoryIds()];
    return first ?? null;
  });

  /** Categoria escolhida no seletor do cabeçalho do Focus; `null` deixa o Focus decidir. Zera a
   *  cada torneio carregado — a mesma instância do store pode servir a outro torneio. */
  readonly focusCategoryChoice = signal<string | null>(null);

  /** As categorias em que o atleta está inscrito, na ordem do torneio. O seletor do cabeçalho só
   *  aparece com duas ou mais: sem ele, quem joga duas só via a da próxima partida. */
  readonly myFocusCategories = computed<readonly TournamentCategoryOffer[]>(() => {
    const mine = this.myCategoryIds();
    return (this.tournament()?.categories ?? []).filter((c) => mine.has(c.id));
  });

  /** A categoria em foco — base da classificação lateral e do "ao vivo na sua categoria". A
   *  escolhida no seletor vence a automática, mas só enquanto o atleta estiver inscrito nela. */
  readonly focusCategoryId = computed<string | null>(() => {
    const chosen = this.focusCategoryChoice();
    if (chosen && this.myCategoryIds().has(chosen)) return chosen;
    return this.focusAutoCategoryId();
  });

  /** Escolher a categoria da próxima partida devolve a escolha ao Focus (segue a próxima partida
   *  de novo quando ela mudar). */
  chooseFocusCategory(categoryId: string): void {
    this.focusCategoryChoice.set(categoryId === this.focusAutoCategoryId() ? null : categoryId);
  }

  readonly focusCategory = computed<TournamentCategoryOffer | null>(() => {
    const id = this.focusCategoryId();
    return this.tournament()?.categories.find((c) => c.id === id) ?? null;
  });

  /** Grupo do atleta na categoria em foco. */
  readonly focusPoolId = computed<string | null>(() => {
    const teamIds = this.myTeamIds();
    const categoryId = this.focusCategoryId();
    const mine = this.matches().find((m) => m.categoryId === categoryId && m.poolId && isMyMatch(m, teamIds));
    return mine?.poolId ?? null;
  });

  readonly myTeamIdInFocus = computed<string | null>(() => {
    const teamIds = this.myTeamIds();
    const categoryId = this.focusCategoryId();
    const mine = this.matches().find((m) => m.categoryId === categoryId && isMyMatch(m, teamIds));
    if (!mine) return null;
    // Rei/Rainha da Praia: "meu time" é a inscrição solo, não a chave do lado desta rodada.
    if (mine.kob) return [...mine.kob.sideA, ...mine.kob.sideB].find((id) => teamIds.has(id)) ?? null;
    return teamIds.has(mine.teamAId) ? mine.teamAId : mine.teamBId;
  });

  readonly liveInTournament = computed(() => liveMatchesOf(this.matches()));

  readonly hasMyMatchToday = computed(() => this.dayTimeline().length > 0);

  /** Há confronto definido em algum lugar da chave — o que destrava a aba de palpites. Torneio
   *  só de Rei/Rainha da Praia não a acende: o formato não recebe palpite. */
  readonly hasDefinedMatchups = computed(() => hasPredictableMatchup(this.matches()));

  readonly visibleTabs = computed<TournamentTabId[]>(() =>
    visibleTabsOf({
      hasMyMatchToday: this.hasMyMatchToday(),
      isRegistered: this.isRegistered(),
      hasDefinedMatchups: this.hasDefinedMatchups(),
      // Torneio ainda carregando não acende a aba: ausente no DOC significa visível, mas doc
      // ausente significa "não sei" — piscar a aba e tirá-la em seguida é pior que esperar.
      enrolledTeamsVisible: this.tournament()?.enrolledTeamsVisible ?? false,
    }),
  );

  readonly defaultTab = computed(() => defaultTabOf(this.isRegistered()));

  /** Ligado quando o atleta pede a lista de categorias ("Todas as categorias"). Enquanto for
   *  falso, quem está inscrito é levado direto para a própria categoria — sem o sinal, o atalho
   *  reagiria ao clique de voltar e prenderia o atleta na categoria dele. */
  readonly categoryListRequested = signal(false);

  /** Reconhecimento LOCAL da chamada de quadra (seção Agora do Focus) — mora aqui, não no
   *  componente da seção. `callMatchToCourt` grava `queueStatus: 'on_court'` e NUNCA o reseta —
   *  `submitMatchResult` grava `status`/`sets`/`winnerId` mas não toca em `queueStatus`; só
   *  `declareMatchWalkover` o limpa. Então, depois que o atleta confirma, o reconhecimento é o
   *  ÚNICO sinal que distingue "chamado" de "em quadra" pro resto da partida, e ele precisa
   *  sobreviver à troca de seção dentro do Focus: `agora`/`trajetória`/`grupo` são rotas irmãs,
   *  sem `RouteReuseStrategy` customizada, então o Angular destrói e recria o componente da
   *  seção a cada navegação — um signal local ali reapareceria com o alerta vermelho no meio da
   *  partida. Só em memória, de propósito: um reload deve mostrar a chamada de novo. */
  private readonly acknowledgedCallMatchId = signal<string | null>(null);

  get acknowledgedCall(): string | null {
    return this.acknowledgedCallMatchId();
  }

  acknowledgeCall(matchId: string): void {
    this.acknowledgedCallMatchId.set(matchId);
  }

  constructor() {
    this.startTicking(TICK_IDLE_MS);
    this.destroyRef.onDestroy(() => {
      this.unsubscribeMatches?.();
      this.unsubscribeMatches = null;
      clearInterval(this.tickHandle);
    });

    // Inscrições ao vivo: sem isto a aba "Minha inscrição" só aparece após refresh — o wizard
    // cria o doc no Firestore e este store antes só lia uma vez no `load()`.
    effect((onCleanup) => {
      const tournamentId = this.tournamentId();
      const uid = this.auth.user()?.uid;
      const db = this.db;
      const projectId = this.projectId;
      if (!db || !projectId || !uid || !tournamentId) {
        this.myRegistrations.set([]);
        return;
      }
      onCleanup(
        watchMyRegistrations(
          db,
          projectId,
          uid,
          (all) => this.myRegistrations.set(all.filter((r) => r.tournamentId === tournamentId)),
          () => this.myRegistrations.set([]),
        ),
      );
    });

    // Convite de avaliação ao vivo: quando o atleta envia, o servidor vira o convite para
    // `submitted` e o botão das abas troca de "Avaliar" para "Você avaliou" sem refresh.
    effect((onCleanup) => {
      const tournamentId = this.tournamentId();
      const uid = this.auth.user()?.uid;
      const db = this.db;
      // O store vive entre torneios (é provido na rota): o convite do anterior não pode valer
      // aqui nem por um instante.
      this.reviewInvite.set(null);
      if (!db || !uid || !tournamentId) return;
      onCleanup(
        watchTournamentReviewInvite(
          db,
          uid,
          tournamentId,
          (invite) => this.reviewInvite.set(invite),
          () => this.reviewInvite.set(null),
        ),
      );
    });

    effect(() => {
      if (shouldLoadMyReview(this.reviewInvite(), this.tournamentId())) {
        // `untracked`: a leitura em si não deve virar dependência deste effect.
        untracked(() => void this.reloadMyReview());
      } else {
        this.myReview.set(null);
        this.myReviewStatus.set('idle');
      }
    });

    // Avaliação pública (spec §5): resumo do torneio ao vivo. O doc é público — não depende de
    // login. Zera na troca de torneio para o selo do anterior não aparecer aqui.
    effect((onCleanup) => {
      const tournamentId = this.tournamentId();
      this.reviewSummary.set(null);
      if (!tournamentId) return;
      onCleanup(this.publicReviews.watchSummary(tournamentId, (summary) => this.reviewSummary.set(summary)));
    });

    // Live do YouTube ao vivo: o player aparece quando a mídia põe no ar e some ao encerrar, sem
    // refresh. Um doc só, que muda poucas vezes por dia — barato deixar ligado em toda aba.
    effect((onCleanup) => {
      const tournamentId = this.tournamentId();
      this.liveStream.set(null);
      if (!tournamentId) return;
      onCleanup(this.liveStreamSource.watch(tournamentId, (stream) => this.liveStream.set(stream)));
    });

    // Organizador do torneio: nome (uma leitura) e reputação (ao vivo). O nome que chegar depois
    // de trocar de organizador é descartado.
    effect((onCleanup) => {
      const organizerId = this.managerId();
      this.organizerReputation.set(null);
      this.organizer.set(null);
      if (!organizerId) return;
      let active = true;
      const stop = this.publicReviews.watchReputation(organizerId, (reputation) => this.organizerReputation.set(reputation));
      void this.publicReviews.fetchOrganizerName(organizerId).then((organizer) => {
        if (active) this.organizer.set(organizer);
      });
      onCleanup(() => {
        active = false;
        stop();
      });
    });
  }

  /** Relê a avaliação própria — também chamado pela casca depois de uma edição, quando o
   *  convite não muda (continua `submitted`) e o effect não dispararia sozinho. */
  async reloadMyReview(): Promise<void> {
    const tournamentId = this.tournamentId();
    const uid = this.auth.user()?.uid;
    const db = this.db;
    if (!db || !uid || !tournamentId || !shouldLoadMyReview(this.reviewInvite(), tournamentId)) {
      this.myReview.set(null);
      this.myReviewStatus.set('idle');
      return;
    }
    this.myReviewStatus.set('loading');
    try {
      const review = await fetchMyTournamentReview(db, uid, tournamentId);
      // Resposta atrasada de outro torneio não cai neste.
      if (this.tournamentId() !== tournamentId) return;
      this.myReview.set(review);
      this.myReviewStatus.set(review ? 'ready' : 'error');
    } catch {
      if (this.tournamentId() !== tournamentId) return;
      this.myReviewStatus.set('error');
    }
  }

  /** Carrega tudo que as abas precisam. Idempotente por id: chamar de novo com o mesmo torneio
   *  não refaz o trabalho. */
  async load(tournamentId: string): Promise<void> {
    if (!tournamentId || tournamentId === this.tournamentId()) return;
    this.tournamentId.set(tournamentId);
    this.focusCategoryChoice.set(null);
    const db = this.db;
    if (!db || !this.projectId) {
      this.loading.set(false);
      return;
    }

      const token = ++this.loadToken;
      this.loading.set(true);
      try {
        // Cada leitura degrada por conta própria. O doc do torneio é público, mas partidas e
      // avisos dependem de permissão (e o índice dos avisos pode não existir ainda) — uma
      // recusa isolada não pode apagar a página inteira. Inscrições vêm do listener ao vivo.
      const [tournament, matches, enrolled, announcements] = await Promise.all([
        fetchTournament(db, tournamentId).catch(() => null),
        fetchMatchesForTournament(db, this.projectId, tournamentId).catch(() => []),
        fetchCategoryEnrolledCounts(db, this.projectId, tournamentId).catch(() => new Map<string, number>()),
        fetchTournamentAnnouncements(db, tournamentId).catch(() => []),
      ]);
      if (token !== this.loadToken) return;

      this.tournament.set(tournament);
      this.matches.set(matches);
      this.enrolledByCategory.set(enrolled);
      this.announcements.set(announcements);

      this.hydratedTeamIds = new Set();
      await this.hydrateNames(matches);
      if (this.liveSubscribers > 0) this.openLiveListener();
    } finally {
      if (token === this.loadToken) this.loading.set(false);
    }
  }

  /** Nomes das duplas: `teams` → `public_profiles`. Roda uma vez por conjunto de partidas e é
   *  reaproveitado por todas as abas. */
  private async hydrateNames(matches: readonly TournamentMatch[]): Promise<void> {
    const db = this.db;
    if (!db || !this.projectId) return;
    const teamIds = this.teamIdsToHydrate(matches);
    if (teamIds.length === 0) return;
    try {
      const teams = await fetchTeamsByIds(db, this.projectId, teamIds);
      const profileIds = [...teams.values()].flatMap((t) => [t.player1Id, t.player2Id]).filter((id) => id.length > 0);
      const profiles = await fetchPublicProfilesByIds(db, profileIds);
      this.teams.set(teams);
      this.profiles.set(profiles);
      this.hydratedTeamIds = new Set(teamIds);
    } catch {
      // Sem os nomes, `duoNameOf` cai no `teamDescription` do próprio doc da partida.
    }
  }

  /** Liga o tempo real e devolve a baixa. A tela chama no init e guarda o retorno pro destroy. */
  acquireLive(): () => void {
    this.liveSubscribers++;
    if (this.liveSubscribers === 1) {
      this.startTicking(TICK_LIVE_MS);
      if (this.tournamentId()) this.openLiveListener();
    }
    let released = false;
    return () => {
      if (released) return;
      released = true;
      this.liveSubscribers = Math.max(0, this.liveSubscribers - 1);
      if (this.liveSubscribers === 0) {
        this.unsubscribeMatches?.();
        this.unsubscribeMatches = null;
        this.isLiveConnected.set(false);
        this.startTicking(TICK_IDLE_MS);
      }
    };
  }

  private openLiveListener(): void {
    const db = this.db;
    const tournamentId = this.tournamentId();
    if (!db || !this.projectId || !tournamentId || this.unsubscribeMatches) return;
    this.unsubscribeMatches = watchMatchesForTournament(
      db,
      this.projectId,
      tournamentId,
      (matches) => {
        this.matches.set(matches);
        this.isLiveConnected.set(true);
        // Duplas novas entram na chave conforme o mata-mata avança. Compara com o que já foi
        // PEDIDO, não com o que voltou: equipe sem doc não pode refazer a leitura a cada snapshot.
        const requested = this.hydratedTeamIds;
        if (this.teamIdsToHydrate(matches).some((id) => !requested.has(id))) void this.hydrateNames(matches);
      },
      () => this.isLiveConnected.set(false),
    );
  }

  private startTicking(intervalMs: number): void {
    clearInterval(this.tickHandle);
    this.now.set(new Date());
    this.tickHandle = setInterval(() => this.now.set(new Date()), intervalMs);
  }

  matchById(matchId: string): TournamentMatch | null {
    return this.matches().find((m) => m.id === matchId) ?? null;
  }

  /** "Marcelo / Enzo" — nome cadastrado da equipe, senão os primeiros nomes da dupla. */
  duoNameOf(teamId: string, fallback: string | null = null): string {
    return duoNameOf(this.teams(), this.profiles(), teamId, fallback);
  }

  duoInitialsOf(teamId: string): [string, string] {
    return duoInitialsOf(this.teams(), this.profiles(), teamId);
  }

  duoAvatarsOf(teamId: string): [string | null, string | null] {
    return duoAvatarsOf(this.teams(), this.profiles(), teamId);
  }

  /** Foto + inicial de cada atleta da dupla, na ordem player1/player2 — o par que os cards
   *  de partida renderizam. */
  duoPlayersOf(teamId: string): [DuoPlayerType, DuoPlayerType] {
    return duoPlayersOf(this.teams(), this.profiles(), teamId);
  }

  isMyTeam(teamId: string): boolean {
    return teamId.length > 0 && this.myTeamIds().has(teamId);
  }

  /** De que lado da partida o atleta logado joga (`null` = a partida não é dele). */
  mySideOf(m: TournamentMatch): MatchSide | null {
    return sideOf(m, this.myTeamIds());
  }

  /**
   * Nome e retratos de um lado da partida — a porta única das telas, em qualquer formato.
   *
   * Dupla/equipe: o doc de `teams` do lado. Rei/Rainha da Praia: os dois atletas do elenco da
   * rodada (o `teamId` do lado é uma chave sem doc), ou o rótulo da vaga no gênero da categoria.
   */
  matchSideOf(m: TournamentMatch, side: MatchSide): MatchSideIdentity {
    const teamId = side === 'A' ? m.teamAId : m.teamBId;
    const description = side === 'A' ? m.teamADescription : m.teamBDescription;
    const mine = this.mySideOf(m) === side;
    if (m.kob) {
      const athleteIds = side === 'A' ? m.kob.sideA : m.kob.sideB;
      const gender = kobGenderOf(this.categoryById(m.categoryId));
      return { ...kobSideIdentityOf(this.teams(), this.profiles(), athleteIds, description, gender), mine };
    }
    return { name: this.duoNameOf(teamId, description), players: this.duoPlayersOf(teamId), mine, tbd: !teamId };
  }

  /** Rei/Rainha da Praia: nome do atleta de uma inscrição solo. */
  athleteNameOf(soloTeamId: string, fallback = 'Atleta'): string {
    return kobAthleteNameOf(this.teams(), this.profiles(), soloTeamId) ?? fallback;
  }

  athletePlayerOf(soloTeamId: string): DuoPlayerType {
    return kobAthletePlayerOf(this.teams(), this.profiles(), soloTeamId);
  }

  isKingOfBeachCategory(categoryId: string | null): boolean {
    return categoryId != null && isKingOfBeachCategory(this.categoryById(categoryId));
  }

  private teamIdsToHydrate(matches: readonly TournamentMatch[]): string[] {
    return teamIdsToHydrateOf(matches, this.tournament()?.categories ?? []);
  }

  categoryById(categoryId: string): TournamentCategoryOffer | null {
    return this.tournament()?.categories.find((c) => c.id === categoryId) ?? null;
  }

  matchesOfCategory(categoryId: string): TournamentMatch[] {
    return this.matches().filter((m) => m.categoryId === categoryId);
  }

  /** Grupos da categoria, em ordem alfabética de poolId (A, B, C…). */
  poolIdsOf(categoryId: string): string[] {
    return distinctPoolIds(this.matches().filter((m) => m.categoryId === categoryId));
  }

  /** `categoryId` junto do `poolId` porque "Grupo A" existe em toda categoria do torneio e
   *  `matches()` é o torneio inteiro — ver `buildGroupStandings`. */
  standingsOf(categoryId: string, poolId: string) {
    return buildGroupStandings(this.matches(), categoryId, poolId);
  }
}
