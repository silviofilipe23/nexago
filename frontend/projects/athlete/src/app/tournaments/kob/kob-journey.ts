import {
  kobGroupLabel,
  kobStageName,
  kobStageTitle,
  kobWords,
  type KobGroupView,
  type KobPhasesView,
  type KobStageView,
  type KobStandingRow,
  type KobWordGender,
} from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import { sideOf } from '../tournament-live.selectors';
import { kobPartnerIdOf, type KobAthleteMatch } from './kob-category';
import { kobCutChanceOf, kobCutRuleText } from './kob-cut-rule';

/**
 * A campanha INDIVIDUAL do atleta no Rei/Rainha da Praia, em texto: onde está na tabela, o que a
 * fase decide, quando folga, com quem joga em seguida e como terminou. Alimenta o Modo Focus e a
 * tela da partida. Pura, a partir das fases (`kobPhasesOf`).
 *
 * Antes de o organizador montar a fase seguinte, a vaga é sempre "pela tabela": um empate na linha
 * de corte é ele quem confirma, então a tela nunca a dá por certa.
 */

export interface KobJourneyDeps {
  gender: KobWordGender;
  /** As inscrições individuais do atleta logado. */
  myAthleteIds: ReadonlySet<string>;
  athleteNameOf(soloTeamId: string): string;
  /** Nome de um lado da partida ("Cida / Duda"). */
  sideNameOf(m: TournamentMatch, side: 'A' | 'B'): string;
}

export interface KobJourneyView {
  /** Fase e grupo: "Classificatória · Grupo A". */
  kicker: string;
  title: string;
  text: string | null;
  /** "2 vitórias em 3 jogos" no grupo em disputa; `null` antes da estreia e fora dele. */
  standingLine: string | null;
  /** "Rodada 3: você joga com Cida contra Bia / Duda."; `null` sem próximo jogo. */
  nextGameLine: string | null;
  /** "Você folga na rodada 2."; `null` sem folga pela frente. */
  restLine: string | null;
  /** Boa notícia: título, final ou vaga na fase seguinte. */
  isWin: boolean;
  /** Acabou: ficou fora da fase seguinte ou a final terminou. */
  isOver: boolean;
  /** Joga a final como finalista, e não como parceiro escolhido. */
  isFinalist: boolean;
  /** A pior colocação já certa na premiação; `null` = nenhuma. */
  guaranteedPlace: number | null;
}

type Phases = KobPhasesView<KobAthleteMatch>;

interface Spot {
  stage: KobStageView<KobAthleteMatch>;
  group: KobGroupView<KobAthleteMatch>;
  row: KobStandingRow;
}

type Status = Pick<KobJourneyView, 'title' | 'text' | 'isWin' | 'isOver'> & Partial<Pick<KobJourneyView, 'kicker' | 'isFinalist' | 'guaranteedPlace'>>;

function count(total: number, singular: string, plural: string): string {
  return `${total} ${total === 1 ? singular : plural}`;
}

function recordOf(row: KobStandingRow): string {
  return `${count(row.wins, 'vitória', 'vitórias')} em ${count(row.played, 'jogo', 'jogos')}`;
}

/** O lugar do atleta em cada fase que ele jogou ou joga, da mais recente para a primeira. */
function spotsOf(phases: Phases, isMe: (id: string) => boolean): Spot[] {
  return phases.stages
    .flatMap((stage) => stage.groups.map((group) => ({ stage, group, row: group.rows.find((row) => isMe(row.teamId)) })))
    .filter((spot): spot is Spot => spot.row !== undefined)
    .reverse();
}

/** "no Grupo A"; `null` quando a fase tem um grupo só. */
function groupPlaceOf({ stage, group }: Spot): string | null {
  return stage.groupCount > 1 ? (kobGroupLabel(group.groupId) ?? null) : null;
}

function kickerOf(spot: Spot): string {
  return [kobStageTitle(spot.stage.stage), groupPlaceOf(spot)].filter(Boolean).join(' · ');
}

/** "Classificatória: 3º lugar no Grupo A, 1 vitória em 3 jogos." */
function finishedLineOf(spot: Spot): string {
  const group = groupPlaceOf(spot);
  return `${kobStageTitle(spot.stage.stage)}: ${spot.row.place}º lugar${group ? ` no ${group}` : ''}, ${recordOf(spot.row)}.`;
}

/** A linha de um atleta na fase desta partida ("Classificatória: 3º lugar no Grupo A, 1 vitória em 3
 *  jogos."). Na final (`stage` nulo) vale a última fase que ele jogou. */
export function kobAthleteStandingLineOf(phases: Phases, athleteId: string, stage: number | null): string | null {
  const spot = spotsOf(phases, (id) => id === athleteId).find((entry) => stage === null || entry.stage.stage === stage);
  if (!spot) return null;
  return spot.row.played > 0 ? finishedLineOf(spot) : `${kobStageTitle(spot.stage.stage)}: ainda não jogou nesta fase.`;
}

/** A final já com elenco, para quem está nela; `null` para os demais. */
function finalStatusOf(deps: KobJourneyDeps, phases: Phases, me: string): Status | null {
  const { match, finalists, partners } = phases.final;
  if (!match || !finalists || !partners) return null;
  const finalistIndex = finalists.indexOf(me);
  const index = finalistIndex >= 0 ? finalistIndex : partners.indexOf(me);
  if (index < 0) return null;

  const isFinalist = finalistIndex >= 0;
  const finalist = deps.athleteNameOf(finalists[index]!);
  const partner = deps.athleteNameOf(partners[index]!);
  const rivals = deps.sideNameOf(match.match, index === 0 ? 'B' : 'A');
  const title = titleOf(deps.gender);
  const base = { kicker: 'Final', isFinalist };
  if (!phases.podium) {
    const text = isFinalist ? `Você joga com ${partner} contra ${rivals}. Se vencer, ${title.goal}.` : `Vocês enfrentam ${rivals}. Se vencerem, o título é de ${finalist}.`;
    return { ...base, title: isFinalist ? 'Você está na final!' : `Você joga a final com ${finalist}.`, text, isWin: true, isOver: false, guaranteedPlace: isFinalist ? 2 : null };
  }

  const won = phases.podium.champion === finalists[index];
  if (isFinalist) {
    return won
      ? { ...base, title: title.champion, text: `Você venceu a final ao lado de ${partner}.`, isWin: true, isOver: true, guaranteedPlace: 1 }
      : { ...base, title: 'Você terminou em 2º lugar.', text: `Você jogou a final ao lado de ${partner}.`, isWin: true, isOver: true, guaranteedPlace: 2 };
  }
  // O parceiro escolhido leva a vitória, nunca o título; o 3º lugar dele, se houver, vem da fase
  // anterior.
  const isThird = phases.podium.third === me;
  const outcome = won ? `Vocês venceram a final, e o título é de ${finalist}.` : `Vocês jogaram a final, e ${finalist} ficou em 2º lugar.`;
  return {
    ...base,
    title: isThird ? 'Você terminou em 3º lugar.' : `Você jogou a final com ${finalist}.`,
    text: outcome,
    isWin: won || isThird,
    isOver: true,
    guaranteedPlace: isThird ? 3 : null,
  };
}

function titleOf(gender: KobWordGender): { champion: string; goal: string } {
  if (gender === 'female') return { champion: 'Você é a Rainha da Praia!', goal: 'você é a Rainha da Praia' };
  if (gender === 'male') return { champion: 'Você é o Rei da Praia!', goal: 'você é o Rei da Praia' };
  return { champion: 'Você venceu a final!', goal: 'o título é seu' };
}

/** A última fase do atleta foi superada sem ele: a seguinte já foi montada, ou a final. */
function outStatusOf(deps: KobJourneyDeps, phases: Phases, me: string, spot: Spot): Status {
  const isThird = phases.podium?.third === me;
  const champion = phases.podium ? ` ${deps.athleteNameOf(phases.podium.champion)} ficou com o título.` : '';
  return {
    title: isThird ? 'Você terminou em 3º lugar.' : `Sua campanha terminou na ${kobStageName(spot.stage.stage)}.`,
    text: `${finishedLineOf(spot)}${champion}${partnerChanceOf(deps.gender, phases)}`,
    isWin: isThird,
    isOver: true,
    guaranteedPlace: isThird ? 3 : null,
  };
}

/** Quem parou antes ainda pode jogar a final: a escolha do parceiro vale para qualquer inscrito. */
function partnerChanceOf(gender: KobWordGender, phases: Phases): string {
  if (phases.final.finalists) return '';
  return gender === 'female' ? ' Uma finalista ainda pode escolher você para a final.' : ' Um finalista ainda pode escolher você para a final.';
}

function partnerChoiceTextOf(gender: KobWordGender, choosesFirst: boolean): string {
  const { partner } = kobWords(gender);
  const isFemale = gender === 'female';
  const order = choosesFirst
    ? `Você escolhe primeiro ${isFemale ? 'a' : 'o'} ${partner} da final.`
    : `${isFemale ? 'A outra' : 'O outro'} finalista escolhe ${isFemale ? 'a' : 'o'} ${partner} primeiro, depois é a sua vez.`;
  return `${order} Fale com o organizador: é ele quem registra.`;
}

function passedStatusOf(deps: KobJourneyDeps, spot: Spot, isDecisive: boolean): Status {
  const finished = finishedLineOf(spot);
  if (!isDecisive) {
    return { title: `Pela tabela, você passa para a ${kobStageName(spot.stage.stage + 1)}.`, text: `${finished} O organizador ainda confirma e monta a fase.`, isWin: true, isOver: false };
  }
  // Com outros grupos ainda em jogo a ordem entre os finalistas não está fechada.
  const choice = spot.stage.complete ? partnerChoiceTextOf(deps.gender, spot.stage.ranking[0] === spot.row.teamId) : 'O organizador confirma quando os outros grupos terminarem.';
  return { title: 'Pela tabela, você está na final!', text: `${finished} ${choice}`, isWin: true, isOver: false };
}

function groupStatusOf(deps: KobJourneyDeps, phases: Phases, me: string, spot: Spot): Status {
  const { stage, group, row } = spot;
  const next = phases.stages[stage.stage];
  const isDecisive = !next;
  const isNextBuilt = next ? next.groups.length > 0 : phases.final.finalists !== null;
  if (isNextBuilt) return outStatusOf(deps, phases, me, spot);

  const rule = kobCutRuleText(deps.gender, stage, isDecisive);
  if (!group.complete) {
    const hasStarted = group.done > 0;
    return { title: hasStarted ? `Você está em ${row.place}º lugar entre ${group.rows.length}.` : 'Seu grupo está definido.', text: rule, isWin: false, isOver: false };
  }
  const chance = stage.complete
    ? row.qualifying ? 'in' : 'out'
    : kobCutChanceOf(stage.groups.map((other) => other.rows.length), stage.cutSize, row.place);
  if (chance === 'in') return passedStatusOf(deps, spot, isDecisive);
  if (chance === 'open') return { title: 'Sua vaga depende dos outros grupos.', text: `${finishedLineOf(spot)} ${rule}`, isWin: false, isOver: false };
  const target = isDecisive ? 'da final' : `da ${kobStageName(stage.stage + 1)}`;
  // Ainda não acabou: num empate na linha de corte, quem decide a vaga é o organizador.
  return { title: `Pela tabela, você ficou fora ${target}.`, text: `${finishedLineOf(spot)}${partnerChanceOf(deps.gender, phases)}`, isWin: false, isOver: false };
}

function listOf(items: readonly number[]): string {
  return items.length <= 1 ? items.join('') : `${items.slice(0, -1).join(', ')} e ${items.at(-1)}`;
}

/** As folgas que ainda vêm: rodadas do grupo com jogo por terminar em que o atleta não joga. */
function restLineOf({ group, row }: Spot): string | null {
  const rounds = group.rounds.filter((round) => round.sitsOut.includes(row.teamId) && round.matches.some((game) => !game.completed)).map((round) => round.round);
  if (rounds.length === 0) return null;
  return rounds.length === 1 ? `Você folga na rodada ${rounds[0]}.` : `Você folga nas rodadas ${listOf(rounds)}.`;
}

/** "Rodada 2: você joga com Bia contra Cida / Duda." `null` quando a partida não é do atleta. */
export function kobGameLineOf(deps: KobJourneyDeps, m: TournamentMatch | null): string | null {
  const side = m ? sideOf(m, deps.myAthleteIds) : null;
  if (!m?.kob || !side) return null;
  const partner = kobPartnerIdOf(m, deps.myAthleteIds);
  const when = m.kob.isFinal ? 'Final' : `Rodada ${m.round}`;
  return `${when}: você joga com ${partner ? deps.athleteNameOf(partner) : 'Atleta'} contra ${deps.sideNameOf(m, side === 'A' ? 'B' : 'A')}.`;
}

/** `null` enquanto o atleta não está em nenhum grupo sorteado nem na final. */
export function kobJourneyOf(deps: KobJourneyDeps, phases: Phases, nextMatch: TournamentMatch | null): KobJourneyView | null {
  const isMe = (id: string): boolean => deps.myAthleteIds.has(id);
  const spot = spotsOf(phases, isMe)[0];
  const lineup = [...(phases.final.finalists ?? []), ...(phases.final.partners ?? [])];
  const me = spot?.row.teamId ?? lineup.find(isMe);
  if (!me) return null;

  const inFinal = finalStatusOf(deps, phases, me);
  const status = inFinal ?? (spot ? groupStatusOf(deps, phases, me, spot) : null);
  if (!status) return null;
  const currentSpot = !inFinal && !status.isOver && spot && !spot.group.complete ? spot : null;
  return {
    kicker: spot ? kickerOf(spot) : 'Final',
    isFinalist: false,
    guaranteedPlace: null,
    ...status,
    standingLine: currentSpot && currentSpot.row.played > 0 ? recordOf(currentSpot.row) : null,
    nextGameLine: inFinal ? null : kobGameLineOf(deps, nextMatch),
    restLine: currentSpot ? restLineOf(currentSpot) : null,
  };
}
