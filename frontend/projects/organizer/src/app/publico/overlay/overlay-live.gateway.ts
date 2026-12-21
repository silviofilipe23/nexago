import { Injectable, signal } from '@angular/core';
import { FieldPath, collection, getCountFromServer, query, where } from 'firebase/firestore';
import { watchPointEvents as watchLivePointEvents, type LivePointEvent } from '@nexago/live-scoring';
import { environment } from '../../../environments/environment';
import type { BroadcastControl } from '../../painel/data/broadcast-control';
import { watchBroadcastControl } from '../../painel/data/broadcast-control-repository';
import { organizerFirestore } from '../../painel/data/firestore';
import { organizerLiveScoringContext } from '../../painel/data/live-scoring-context';
import { isKingOfCourtMatchType, normalizeMatchType } from '../../painel/data/koc';
import {
  listMatches,
  watchMatch,
  watchMatches,
  type TournamentMatch,
} from '../../painel/data/matches-repository';
import { nextFinishMemoryOf, type MatchFinishMemory } from '../../painel/telao/telao-finished';
import { OVERLAY_COURT_FOLLOW, overlayCourtContextOf } from './overlay-court';
import { fetchProfileDisplays, fetchTeamsByIds } from '../../painel/data/teams-repository';
import type { OrganizerTournament } from '../../painel/data/tournament.model';
import { watchTournament } from '../../painel/data/tournaments-repository';
import type { VotingConfig, VotingStandings } from '../../painel/data/tournament-voting';
import { watchVotingConfig, watchVotingStanding } from '../../painel/data/tournament-voting-repository';
import { overlayTeamIdsOf } from './overlay-selectors';
import type { BolaoContagem } from './overlay-bolao';

/** Intervalo da contagem de palpites (a agregação do Firestore não é em tempo real). */
export const PALPITES_POLL_MS = 5000;

export interface OverlayTeam {
  label: string;
  players: [string, string];
  /** Alinhado aos slots de `players` — null cai nas iniciais. */
  photos: [string | null, string | null];
}

/** Costura entre a tela do overlay e o Firestore.
 *
 *  Existe como classe própria por dois motivos: assinar `onSnapshot` dentro do componente
 *  derruba o Karma, e a tela precisa de um dublê no spec. SEM `providedIn` — a página provê a
 *  própria instância e os listeners morrem com ela.
 *
 *  Regra de transmissão embutida aqui: erro de rede NÃO limpa o estado. Se a conexão cai no
 *  meio do jogo, o último placar conhecido continua no ar em vez de o overlay sumir. */
@Injectable()
export class OverlayLiveGateway {
  readonly match = signal<TournamentMatch | null>(null);
  readonly tournament = signal<OrganizerTournament | null>(null);
  readonly teams = signal<ReadonlyMap<string, OverlayTeam>>(new Map<string, OverlayTeam>());
  /** Total de rodadas da fase, pro "Rodada 3/7" do KOTC. Zero = não foi possível contar, e a
   *  faixa simplesmente omite o total. Contado UMA vez, não é listener. */
  readonly totalRounds = signal(0);
  /** Partidas da MESMA categoria, da leitura única acima — a classificação da rodada precisa
   *  delas pra saber destino das vagas e próxima rodada. */
  readonly categoryMatches = signal<readonly TournamentMatch[]>([]);
  /** Controle do painel (`broadcast/control`). `null` = 1º snapshot ainda não chegou: a página
   *  usa o default, e a linha de base dos comandos espera por ele. */
  readonly control = signal<BroadcastControl | null>(null);
  /** O controle já respondeu (snapshot OU erro). Antes disso a página não põe nada controlável
   *  no ar — senão um gráfico desligado no painel entra e sai no reload do OBS. Erro também
   *  libera: rules antigas (sem `broadcast`) = comportamento de antes. */
  readonly controlReady = signal(false);
  /** Todas as partidas do torneio — só assinadas enquanto o painel escolheu a categoria do
   *  pódio, que pode estar em qualquer quadra. */
  readonly tournamentMatches = signal<readonly TournamentMatch[]>([]);
  /** Log ponto a ponto da partida da tela — alimenta as estatísticas do Resumo. */
  readonly pointEvents = signal<readonly LivePointEvent[]>([]);
  /** Palpites da partida da tela por dupla (`null` até a 1ª contagem) — alimenta o Bolão ao vivo. */
  readonly palpites = signal<BolaoContagem | null>(null);
  /** `tournamentVoting/{tid}` (leitura pública). `null` = sem doc = votação desligada. */
  readonly votingConfig = signal<VotingConfig | null>(null);
  /** `votingStandings/{cat}` da categoria da partida no ar (chamada V1/V2). */
  readonly votingStanding = signal<VotingStandings | null>(null);
  /** `votingStandings/{cat}` da categoria pedida no "Destaque eleito" (V3), só enquanto pedida. */
  readonly winnerStanding = signal<VotingStandings | null>(null);

  /** Config da votação. Erro (rules antigas, sem rede) vira votação desligada, sem barulho no
   *  console: o overlay fica horas no ar e a votação é opcional. */
  watchVotingConfig(tournamentId: string): () => void {
    this.votingConfig.set(null);
    return watchVotingConfig(tournamentId, (c) => this.votingConfig.set(c), () => this.votingConfig.set(null));
  }

  /** Standings da categoria da partida no ar; trocar de categoria = nova assinatura. */
  watchVotingStanding(tournamentId: string, categoryId: string): () => void {
    this.votingStanding.set(null);
    return watchVotingStanding(tournamentId, categoryId, (s) => this.votingStanding.set(s), () => this.votingStanding.set(null));
  }

  /** Standings da categoria do "Destaque eleito" — o SDK reaproveita o listener se for a mesma
   *  categoria da partida no ar. */
  watchWinnerStanding(tournamentId: string, categoryId: string): () => void {
    this.winnerStanding.set(null);
    return watchVotingStanding(tournamentId, categoryId, (s) => this.winnerStanding.set(s), () => this.winnerStanding.set(null));
  }

  /** Conta, a cada `PALPITES_POLL_MS`, quantos palpites apontaram cada dupla da partida.
   *
   *  `tournamentPredictions/{torneio}/entries/{uid}` (leitura pública) guarda `picks: {partida: teamId}`.
   *  Contar com `getCountFromServer` por dupla são 2 consultas de agregação — não leem os docs nem
   *  expõem uids, ao contrário de assinar a coleção inteira. Não é tempo real (agregação não
   *  assina), por isso o intervalo. Falha de rede mantém a última contagem. */
  watchPalpites(tournamentId: string, matchId: string, teamAId: string, teamBId: string): () => void {
    this.palpites.set(null);
    let parou = false;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const entries = collection(organizerFirestore(), 'tournamentPredictions', tournamentId, 'entries');
    const contar = async (teamId: string): Promise<number> => (await getCountFromServer(query(entries, where(new FieldPath('picks', matchId), '==', teamId)))).data().count;
    const tick = async (): Promise<void> => {
      try {
        const [a, b] = await Promise.all([contar(teamAId), contar(teamBId)]);
        if (!parou) this.palpites.set({ a, b });
      } catch {
        // mantém a última contagem
      }
      if (!parou) timer = setTimeout(() => void tick(), PALPITES_POLL_MS);
    };
    void tick();
    return () => {
      parou = true;
      clearTimeout(timer);
    };
  }

  /** Assina o log de pontos de UMA partida (o Resumo só existe pra duelo). Erro não limpa: o
   *  último log conhecido segue valendo, como no resto do overlay. */
  watchPointEvents(matchId: string): () => void {
    this.pointEvents.set([]);
    return watchLivePointEvents(organizerLiveScoringContext(), matchId, (events) => this.pointEvents.set(events));
  }

  private readonly hydrated = new Set<string>();
  private countedRounds = false;
  private finishMemory: ReadonlyMap<string, MatchFinishMemory> = new Map();
  /** Evita reler a categoria a cada snapshot — só quando a partida desta tela encerra. */
  private lastMatchStatus: string | null = null;

  start(matchId: string): () => void {
    let unsubTournament: (() => void) | null = null;
    let watchedTournamentId: string | null = null;

    const unsubMatch = watchMatch(
      matchId,
      (m) => {
        this.match.set(m);
        if (!m) return;
        void this.hydrateTeams(m);
        void this.ensureCategoryMatches(m);
        if (m.tournamentId && m.tournamentId !== watchedTournamentId) {
          watchedTournamentId = m.tournamentId;
          unsubTournament?.();
          unsubTournament = watchTournament(
            m.tournamentId,
            (t) => this.tournament.set(t),
            () => {},
          );
        }
      },
      () => {},
    );

    return () => {
      unsubMatch();
      unsubTournament?.();
    };
  }

  /** Escuta o controle do torneio. Erro de rede não limpa: o último controle conhecido continua
   *  valendo (mesma regra do placar). */
  watchControl(tournamentId: string): () => void {
    return watchBroadcastControl(
      tournamentId,
      (c) => {
        this.control.set(c);
        this.controlReady.set(true);
      },
      () => this.controlReady.set(true),
    );
  }

  /** Pódio de categoria escolhida no painel. No modo quadra a mesma consulta já está aberta e o
   *  SDK a compartilha; nos outros modos é uma assinatura a mais, só enquanto houver escolha. */
  watchTournamentMatches(tournamentId: string): () => void {
    return watchMatches(tournamentId, (ms) => this.tournamentMatches.set(ms), () => {});
  }

  /** Nome e foto de campeão e vice de uma final fora da partida da tela. */
  ensureTeams(ids: readonly string[]): void {
    void this.hydrateTeamIds(ids);
  }

  /** `/transmissao` sem quadra escolhida: só o torneio (patrocinadores), nenhuma partida. */
  startTournament(tournamentId: string): () => void {
    this.match.set(null);
    return watchTournament(tournamentId, (t) => this.tournament.set(t), () => {});
  }

  /** Nome POR ATLETA, não só o rótulo combinado: a faixa do KOTC desenha uma linha por atleta.
   *  Mesmo join que o telão faz (`teams` → `public_profiles`). */
  /** Modo QUADRA: segue o que está acontecendo numa quadra em vez de uma partida fixa.
   *
   *  É o que permite o overlay emendar a rodada seguinte sozinho, em vez de alguém trocar a URL
   *  no meio da transmissão. Custa assinar as partidas do torneio — como o telão já faz — em vez
   *  do doc único do modo partida. A escolha de QUAL partida é do `overlayCourtContextOf`, e a
   *  memória de fim de partida é o que segura a recém-encerrada na tela tempo suficiente pras
   *  telas de fim — no KOTC, depois delas entra a próxima rodada ("Próximos em quadra"). */
  startCourt(tournamentId: string, courtId: string): () => void {
    // Trocar de quadra na `/transmissao` não pode deixar a partida da quadra anterior no ar até
    // o 1º snapshot da nova.
    this.match.set(null);
    this.categoryMatches.set([]);
    this.totalRounds.set(0);
    const unsubTournament = watchTournament(
      tournamentId,
      (t) => this.tournament.set(t),
      () => {},
    );

    let ultimas: TournamentMatch[] = [];
    const resolver = () => {
      const agora = Date.now();
      this.finishMemory = nextFinishMemoryOf(this.finishMemory, ultimas, agora);
      // A rodada KOTC encerrada fica o ciclo inteiro (resultado + classificadas) antes de a
      // quadra passar pra próxima rodada.
      const ctx = overlayCourtContextOf(ultimas, courtId, agora, this.finishMemory, OVERLAY_COURT_FOLLOW);
      this.match.set(ctx.match);
      this.categoryMatches.set(ctx.categoryMatches);
      this.totalRounds.set(ctx.totalRounds);
      if (!ctx.match) return;
      void this.hydrateTeams(ctx.match);
      // Mesma razão do modo partida: sem resolver as classificadas de rodadas ANTERIORES, o
      // quadro verde fica com nome só na última vaga. `hydrateTeamIds` já ignora id conhecido,
      // então chamar a cada resolução não custa leitura.
      this.hydrateQualifiedTeams(ctx.categoryMatches);
    };

    const unsubMatches = watchMatches(
      tournamentId,
      (ms) => {
        ultimas = ms;
        resolver();
      },
      () => {},
    );

    // O `courtNowOf` depende do relógio (partida recém-encerrada sai de cena sozinha), então a
    // resolução precisa reavaliar mesmo sem snapshot novo.
    const relogio = setInterval(resolver, 1000);

    return () => {
      clearInterval(relogio);
      unsubMatches();
      unsubTournament();
    };
  }

  private async hydrateTeams(match: TournamentMatch): Promise<void> {
    await this.hydrateTeamIds(overlayTeamIdsOf(match));
  }

  /** Classificadas de rodadas anteriores já saíram da chave atual — sem isto o quadro verde
   *  só mostra nome na última vaga (as outras linhas ficam sem atletas resolvidos). */
  private async hydrateTeamIds(ids: readonly string[]): Promise<void> {
    const missing = ids.filter((id) => id !== '' && !this.hydrated.has(id));
    if (missing.length === 0) return;
    for (const id of missing) this.hydrated.add(id); // marca antes: rajada de snapshots não duplica busca
    const projectId = environment.firebase.projectId;
    if (!projectId) return;
    try {
      const db = organizerFirestore();
      const teams = await fetchTeamsByIds(db, projectId, missing);
      const playerIds = [...teams.values()]
        .flatMap((t) => [t.player1Id, t.player2Id])
        .filter((id) => id !== '');
      const profiles = await fetchProfileDisplays(db, playerIds);
      this.teams.update((current) => {
        const next = new Map(current);
        for (const [teamId, team] of teams) {
          // Ordem dos SLOTS (`player1Id`, `player2Id`) — é a ordem que a dupla usa em quadra.
          const players: [string, string] = [
            profiles.get(team.player1Id)?.name ?? '',
            profiles.get(team.player2Id)?.name ?? '',
          ];
          const photos: [string | null, string | null] = [
            profiles.get(team.player1Id)?.photoUrl ?? null,
            profiles.get(team.player2Id)?.photoUrl ?? null,
          ];
          const named = players.filter((n) => n !== '');
          next.set(teamId, {
            label: team.teamName ?? (named.length > 0 ? named.join(' / ') : ''),
            players,
            photos,
          });
        }
        return next;
      });
    } catch {
      // Falha de rede: segue com o rótulo do doc e tenta de novo no próximo snapshot.
      for (const id of missing) this.hydrated.delete(id);
    }
  }

  /** Partidas da categoria + nomes de TODAS as classificadas da fase. */
  private async ensureCategoryMatches(match: TournamentMatch): Promise<void> {
    if (!isKingOfCourtMatchType(match.matchType)) return;

    const statusMudouParaEncerrada =
      match.status === 'completed' && this.lastMatchStatus !== 'completed';
    this.lastMatchStatus = match.status;

    const precisaLer = !this.countedRounds || statusMudouParaEncerrada;
    if (!precisaLer) {
      void this.hydrateQualifiedTeams(this.categoryMatches());
      return;
    }

    try {
      const all = await listMatches(match.tournamentId);
      const daCategoria = all.filter((m) => m.categoryId === match.categoryId);
      const phase = normalizeMatchType(match.matchType);
      this.categoryMatches.set(daCategoria);
      this.totalRounds.set(
        daCategoria.filter((m) => normalizeMatchType(m.matchType) === phase).length,
      );
      this.countedRounds = true;
      void this.hydrateQualifiedTeams(daCategoria);
    } catch {
      this.countedRounds = false; // tenta de novo no próximo snapshot
    }
  }

  private hydrateQualifiedTeams(matches: readonly TournamentMatch[]): void {
    const ids = matches.flatMap((m) => overlayTeamIdsOf(m));
    void this.hydrateTeamIds(ids);
  }
}
