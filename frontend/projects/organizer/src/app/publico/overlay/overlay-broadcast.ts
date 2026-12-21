import type { BroadcastControl, BroadcastInterview, KocRoundEndScreen } from '../../painel/data/broadcast-control';

/** O que a página do overlay já decide sozinha (as regras de antes do painel). */
export interface OverlayAutoLayers {
  duel: boolean;
  kocBar: boolean;
  kocPreRound: boolean;
  roundEnd: boolean;
  champions: boolean;
}

export interface OverlayLayers extends OverlayAutoLayers {
  interview: boolean;
}

/** O que vai ao ar: a regra automática de cada tela E a chave do painel. Tarja no ar toma a
 *  tela — placar e faixa KOTC ficam no rodapé, exatamente onde ela entra, e o card de campeões
 *  cobriria a câmera da entrevista. Pódio no ar toma o lugar das telas de partida. Quando a
 *  tarja (ou o pódio) sai, cada tela volta pela própria regra. */
export function overlayLayersOf(
  control: BroadcastControl,
  auto: OverlayAutoLayers,
  interviewOnAir: boolean,
): OverlayLayers {
  if (interviewOnAir) {
    return { duel: false, kocBar: false, kocPreRound: false, roundEnd: false, champions: false, interview: true };
  }
  const g = control.graphics;
  // O pódio pode ser de OUTRA categoria (escolhida no painel), com jogo rolando na quadra: ele
  // toma a tela, e o placar volta quando o pódio sai.
  const champions = auto.champions && g.champions;
  return {
    duel: !champions && auto.duel && g.scoreboard,
    kocBar: !champions && auto.kocBar && g.kocBar,
    kocPreRound: !champions && auto.kocPreRound && g.kocPreRound,
    roundEnd: !champions && auto.roundEnd && g.kocRoundEnd,
    champions,
    interview: false,
  };
}

export interface CommandMemory {
  donationNowAt: number;
  sponsorsNowAt: number;
  votingCallNowAt: number;
  /** Carimbo do último "Destaque eleito" (a categoria vem junto no comando). */
  votingWinnerAt: number;
}

export interface CommandStep {
  memory: CommandMemory;
  donationNow: boolean;
  sponsorsNow: boolean;
  votingCallNow: boolean;
  /** Categoria do "Destaque eleito" que acabou de chegar; `null` = nenhum comando novo. */
  votingWinnerCategoryId: string | null;
}

function memoryOf(control: BroadcastControl): CommandMemory {
  const c = control.commands;
  return {
    donationNowAt: c.donationNowAt,
    sponsorsNowAt: c.sponsorsNowAt,
    votingCallNowAt: c.votingCallNowAt,
    votingWinnerAt: c.votingWinnerNow?.at ?? 0,
  };
}

function changed(now: number, before: number): boolean {
  return now > 0 && now !== before;
}

/** "Mostrar agora" é carimbo: dispara quando o valor MUDA em relação ao snapshot anterior. O 1º
 *  snapshot (`prev === null`) é só linha de base — recarregar o OBS não repete um comando velho. */
export function nextCommandStep(prev: CommandMemory | null, control: BroadcastControl): CommandStep {
  const memory = memoryOf(control);
  if (!prev) return { memory, donationNow: false, sponsorsNow: false, votingCallNow: false, votingWinnerCategoryId: null };
  return {
    memory,
    donationNow: changed(memory.donationNowAt, prev.donationNowAt),
    sponsorsNow: changed(memory.sponsorsNowAt, prev.sponsorsNowAt),
    votingCallNow: changed(memory.votingCallNowAt, prev.votingCallNowAt),
    votingWinnerCategoryId: changed(memory.votingWinnerAt, prev.votingWinnerAt)
      ? (control.commands.votingWinnerNow?.categoryId ?? null)
      : null,
  };
}

export interface VotingLayers {
  call: boolean;
  winner: boolean;
}

/** Votação do destaque no ar: o que a votação pede (chamada no ciclo com conteúdo; destaque
 *  anunciado pedido) E a chave do painel. Tarja no ar toma a tela, como nos outros gráficos. */
export function votingLayersOf(control: BroadcastControl, wants: VotingLayers, interviewOnAir: boolean): VotingLayers {
  if (interviewOnAir) return { call: false, winner: false };
  return { call: wants.call && control.graphics.votingCall, winner: wants.winner && control.graphics.votingWinner };
}

/** Tarja que o overlay recebeu e quando. A duração conta do RECEBIMENTO, nunca do `shownAt`:
 *  painel e OBS podem estar em máquinas com relógios diferentes. */
export interface InterviewAir {
  data: BroadcastInterview;
  receivedAtMs: number;
}

/** Tarja temporizada já presente no 1º snapshot (OBS recarregado no meio dela) vira registro
 *  JÁ EXPIRADO, em vez de `null`: guardar o `shownAt` é o que impede o snapshot seguinte — de
 *  qualquer outra chave — de tratá-la como comando novo e reexibi-la. */
export function nextInterviewAir(
  prev: InterviewAir | null,
  interview: BroadcastInterview | null,
  isBaseline: boolean,
  nowMs: number,
): InterviewAir | null {
  if (!interview) return null;
  // Mesmo carimbo = mesmo comando: a duração continua contando de quando ele chegou. O card
  // pode ter mudado (chave ligada com a tarja no ar), então os dados acompanham.
  if (prev && prev.data.shownAt === interview.shownAt) {
    return sameInterview(prev.data, interview) ? prev : { data: interview, receivedAtMs: prev.receivedAtMs };
  }
  if (isBaseline && interview.durationSec != null) {
    return { data: interview, receivedAtMs: Number.NEGATIVE_INFINITY };
  }
  return { data: interview, receivedAtMs: nowMs };
}

/** O parser devolve objeto novo a cada snapshot; comparar o conteúdo evita redesenhar a tarja
 *  quando o snapshot é de outra chave do painel. O card é pequeno — serializar é barato. */
function sameInterview(a: BroadcastInterview, b: BroadcastInterview): boolean {
  return JSON.stringify(a) === JSON.stringify(b);
}

export function interviewVisibleAt(air: InterviewAir | null, nowMs: number): boolean {
  if (!air) return false;
  const d = air.data.durationSec;
  return d == null || nowMs - air.receivedAtMs < d * 1000;
}

/** Escolha do painel para o fim de rodada KOTC; `null` = rodízio (o overlay decide). */
export function panelRoundEndScreen(screen: KocRoundEndScreen): 'resultado' | 'classificadas' | null {
  return screen === 'rodizio' ? null : screen;
}

/** Visual Grande final efetivo: preferência do painel manda; sem ela, segue o matchType. */
export function overlayFinalModeOf(matchIsFinal: boolean, pref: boolean | null): boolean {
  return pref ?? matchIsFinal;
}
