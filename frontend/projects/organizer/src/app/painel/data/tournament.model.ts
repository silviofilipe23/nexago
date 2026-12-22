/** Espelha `tournaments/{id}` (top-level, mesma coleção pública lida pelo athlete/arena),
 *  filtrado por `managerId == uid` — quem organiza o torneio. Ver `tournaments-repository.ts`
 *  pro mapeamento de campos. */

import type { TournamentLiveStream } from '@nexago/live-stream';
import type { TournamentPaymentMode, TournamentVisibility } from './tournament-create.model';
import type { TournamentCollected } from './tournament-collected';
import type { KobBracketConfig } from './kob';
import type { KobCategoryOps } from './kob-category';
import type { KocPhaseSpec } from './koc-phase-plan';
import type { QualifyLink } from './qualify-link';

/** `encerradas`: inscrições fechadas (`closed`) e o evento ainda não começou — ver `statusFromRaw`. */
export type OrganizerTournamentStatus = 'inscricoes' | 'encerradas' | 'andamento' | 'concluido' | 'cancelado';

/** O papel de quem está logado num torneio, do ponto de vista deste portal.
 *
 *  `scorer` (mesário) não aparece aqui: sem a role `organizer` ele não loga no
 *  portal. O papel `eventAdmin` ("administrador", criado em 16/09/2026) opera o
 *  evento inteiro mas não alcança dinheiro — é essa distinção que o portal não
 *  tinha e que o guard do Financeiro precisa. `media` (Mídia, 01/10/2026) entra no portal
 *  só para a tela Transmissão — ver `media-access.ts`. */
export type TournamentRole = 'owner' | 'manager' | 'eventAdmin' | 'media';

export interface OrganizerTournamentCategory {
  id: string; // categoryId usado em inscriptions/matches
  name: string;
  /** `male` | `female` | `mixed` do Firestore; null em docs legados sem o campo. */
  gender: 'male' | 'female' | 'mixed' | null;
  maxTeams: number | null;
  /** Taxa de inscrição em reais; `0` = categoria gratuita. */
  entryFee: number;
  /** Tamanho do elenco em categoria de equipe (3–5); `null` = dupla clássica. */
  teamSize: number | null;
  /** Formato salvo na categoria (`bracketFormat`: groups_knockout/single_elimination/…) e a
   *  config de grupos/sets — usados pela geração de chave (Task O11). */
  bracketFormat: string | null;
  teamsPerGroup: number;
  /** Classificados por grupo DECLARADOS na categoria (wizard). Para exibir quantos passam,
   *  usar `effectiveQualifiersPerGroup`, que considera o valor gravado na geração da chave. */
  qualifiersPerGroup: number;
  /** Classificados por grupo gravados ao gerar a chave/sorteio
   *  (`categoryOps[cat].bracketConfig.qualifiersPerGroup`); ausente = chave sem esse valor. */
  bracketQualifiersPerGroup?: number | null;
  /** Modo "melhores campanhas" DECLARADO na categoria: quantas duplas da classificação geral
   *  (todos os grupos juntos) vão ao mata-mata. 0 ou ausente = por grupo. Para exibir, usar
   *  `effectiveOverallQualifiers`. */
  overallQualifiers?: number;
  /** `categoryOps[cat].bracketConfig.overallQualifiers` da chave publicada: 0 quando ela foi
   *  gerada por grupo, null/ausente quando ainda não há `bracketConfig`. */
  bracketOverallQualifiers?: number | null;
  /** Modo "N por grupo + os melhores X-ésimos" DECLARADO na categoria: quantas Q-ésimas
   *  colocadas (as de melhor campanha) também passam, com Q = `qualifiersPerGroup`. 0 ou
   *  ausente = desligado. Para exibir, usar `effectiveExtraQualifiers`. */
  extraQualifiers?: number;
  /** `categoryOps[cat].bracketConfig.extraQualifiers` da chave publicada: 0 quando ela foi
   *  gerada sem vagas extras, null/ausente quando ainda não há `bracketConfig`. */
  bracketExtraQualifiers?: number | null;
  /** `categoryOps[cat].bracketStatus` (published/completed/…); ausente = sem chave. Só o qualify
   *  precisa dele: o sorteio da principal espera esse status chegar a `completed`. */
  bracketStatus?: string | null;
  /** `categoryOps[q].qualifyDrift`: um resultado do qualify mudou depois do sorteio da principal. */
  qualifyDrift?: boolean;
  /** `categoryOps[q].bracketConfig.directQualifiers`: duplas do qualify classificadas sem jogar. */
  qualifyDirectQualifiers?: string[];
  /** Config da King of the Court gravada na categoria. É o que a geração da
   *  chave lê — e é comparando com o SNAPSHOT que ficou na rodada gerada que a
   *  tela sabe dizer se a chave publicada ainda corresponde à configuração. */
  kocTeamsPerCourt: number;
  kocRoundsPerBracket: number;
  kocQualifiersPerRound: number;
  /** Plano explícito de fases; nulo ⇒ o servidor deriva pelas regras antigas. */
  kocPhases: KocPhaseSpec[] | null;
  kocMaxTeamsPerRound: number;
  /** Duração padrão da bateria. A tela de gerar chave semeia a proposta com
   *  ela; hoje o campo existe no Firestore e ninguém o lia de volta. */
  kocRoundDurationSec: number;
  /** Rei/Rainha da Praia: plano do cadastro. Ausente nas outras modalidades. */
  kobConfig?: KobBracketConfig | null;
  /** Rei/Rainha da Praia: o que o servidor gravou ao gerar cada fase (`categoryOps[cat]`). */
  kobOps?: KobCategoryOps | null;
  bestOf: string | null; // singleSet | bestOf3 | bestOf5
  /** Pontos do set no placar próprio da categoria (`scoringProfile`); ausente = padrão do esporte. */
  setTarget?: number | null;
  /** Uniforme CRU da categoria (`none`/`top_only`/`top`/`full`). A herança das flags da raiz
   *  (categoria sem exigência própria em torneio com `uniformRequired`) fica em `uniforms.ts`,
   *  igual ao portal do atleta — aqui só o que está gravado no doc. */
  uniformType: string | null;
  uniformNumberOnShirt: boolean;
  uniformNameOnShirt: boolean;
  uniformSizeOptionsTop: string[];
  uniformSizeOptionsShorts: string[];
}

export interface OrganizerTournamentCourt {
  id: string;
  name: string;
  order: number;
}

/** Patrocinador do torneio — cadastro simples (nome + logo), gerenciado direto na tela de
 *  detalhe (`torneio-detalhe.component.ts`), fora do wizard de criar/editar. Ainda sem exibição
 *  pro atleta (app/portal/mini-site): hoje só o painel do organizador lê e grava. */
export interface OrganizerTournamentSponsor {
  id: string;
  name: string;
  logoUrl: string;
}

/** Config do telão ao vivo (`tournaments/{id}.bigScreen`) — escrita só pelo painel do
 *  organizador; a TV escuta o doc e reage ao vivo. Ausente = defaults de
 *  `effectiveTelaoConfig` (todas as quadras, tudo ligado). */
export interface TelaoConfig {
  courtIds: string[];
  showUpcoming: boolean;
  showCall: boolean;
  showAvatars: boolean;
  autoRotate: boolean;
  /** Destaque "em chamas" na dupla com 3+ pontos seguidos. */
  showStreak: boolean;
  /** Modo GRANDE FINAL: final/grand final/3º lugar assumem a tela inteira. */
  showFinalMode: boolean;
  /** QR de acompanhamento no rodapé do telão — leva à página pública `/t/{id}`. */
  showPublicQr: boolean;
}

/** Espelha `TournamentMatchOpsConfig` (Flutter): jornada e durações do dia de jogo. */
export interface OrganizerMatchOpsConfig {
  dayStart: string; // "07:00"
  dayEnd: string; // "24:00" (exclusivo)
  defaultMatchDurationMin: number;
  minRestBetweenMatchesMin: number;
  /** Ligado por padrão (só `false` gravado desliga) — `functions/src/match-dynamic-reschedule.ts`:
   *  recalcula o horário das próximas partidas da quadra quando uma termina antes/depois ou
   *  vira W.O. Mesmo campo que o app organizador lê/grava (`TournamentMatchOpsConfig`). */
  dynamicRescheduleEnabled: boolean;
}

export interface OrganizerTournament {
  id: string;
  name: string;
  /** uid do dono do torneio — só quem organiza gerencia a equipe (rules: `isTournamentOwner`). */
  managerId: string;
  sportLabel: string;
  /** `sport` cru do documento (`beachVolleyball`/`beachTennis`/…) — usado pra resolver o
   *  código de esporte do perfil (`tournamentSportToLevelSportCode`) na pontuação de nível. */
  sportId: string | null;
  /** Capa do torneio (`coverUrl`/`imageUrl`/… no Firestore) — nula quando não enviada. */
  coverUrl: string | null;
  status: OrganizerTournamentStatus;
  /** `linkOnly` fica fora da listagem pública do site — o único caminho até ele é o link que o
   *  organizador compartilha, e é isso que decide o destino em `tournament-share.ts`. */
  visibility: TournamentVisibility;
  /** `directWithOrganizer` não tem webhook: o atleta declara que pagou e o dinheiro cai fora do
   *  app. É o que separa "pagou" de "disse que pagou" na tela de Inscrições. */
  paymentMode: TournamentPaymentMode;
  /** Arrecadação já separada por canal (plataforma / por fora), mantida pela CF
   *  `tournament-collected-stats.ts`. Ver `tournament-collected.ts`. */
  collected: TournamentCollected;
  startAt: Date | null;
  endAt: Date | null;
  city: string | null;
  location: string | null;
  categories: OrganizerTournamentCategory[];
  /** Vínculos qualify → principal válidos (`tournaments/{id}.qualify`), ver `qualify-link.ts`. */
  qualifyLinks: QualifyLink[];
  capacity: number | null;
  /** Categoria lotada joga a inscrição nova na fila em vez de recusá-la. Ausente no doc = `true`
   *  (mesma leitura do servidor: só `waitlistEnabled: false` desliga a fila). */
  waitlistEnabled: boolean;
  leagueId: string | null;
  courts: OrganizerTournamentCourt[];
  courtsCount: number;
  matchOps: OrganizerMatchOpsConfig;
  bigScreen: TelaoConfig | null;
  /** Flags de uniforme da RAIZ do torneio (`uniformRequired`/`uniformNumberOnShirt`/
   *  `uniformNameOnShirt`) — o wizard grava as duas coisas (raiz + categoria), e categoria sem
   *  exigência própria herda daqui (ver `uniforms.ts`). */
  uniformRequired: boolean;
  uniformNumberOnShirt: boolean;
  uniformNameOnShirt: boolean;
  /** Tempo técnico automático no 21º ponto (opção do wizard, só vôlei de praia): a mesa abre o
   *  minuto sozinha quando a soma do set chega a 21. Ausente = desligado. */
  autoTechnicalTimeout?: boolean;
  sponsors: OrganizerTournamentSponsor[];
  /** Live do YouTube no ar (espelho que a CF grava a partir de `broadcast/stream`). Ausente/null
   *  = sem live. Opcional: fixtures antigas não precisam declarar. */
  liveStream?: TournamentLiveStream | null;
  /** Papel de quem está logado NESTE torneio — `'owner'` quando `managerId` é o
   *  próprio uid, senão vem do espelho de staff. Só `listMyTournaments` sabe
   *  calcular isso hoje (é quem recebe o uid). As outras fontes de
   *  `OrganizerTournament` (`getTournament`, `listTournamentsByLeague`,
   *  `watchTournament`, `listAllTournaments`) não recebem uid e gravam `null`
   *  de propósito — `null` = papel desconhecido ou não aplicável (leitura
   *  pública, telão, torneio alheio visto em suporte). `null` nunca alcança
   *  dinheiro (`roleReachesMoney(null)` é sempre `false`), e o campo é
   *  obrigatório: cada fonte precisa escrever `null` de propósito em vez de
   *  deixá-lo de fora. */
  myRole: TournamentRole | null;
}
