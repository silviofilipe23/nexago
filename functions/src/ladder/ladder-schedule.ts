/**
 * Ranking Escada: agendamento do grupo e W.O. pelos prazos (puro).
 *
 * Regras (documento de dúvidas, itens 1 e 5):
 * - Dia 3: lembrete ao responsável (o último do grupo) se ninguém propôs data.
 * - Fim do dia 5: sem nenhuma proposta no grupo, o responsável leva W.O.
 * - Dias 6 e 7: sem consenso, o 1º do grupo pode fixar uma das datas propostas.
 * - Fim do dia 7: quem não respondeu a nenhuma proposta leva W.O.
 * - Início do dia 8: sem data fixada, o servidor fixa a proposta com mais
 *   aceites; quem recusou a data fixada leva W.O.
 *
 * Na Fase 1 (sem coringa) um W.O. já impede o grupo de jogar, então depois do
 * primeiro W.O. os prazos param de correr para os outros.
 */
import {schedulerIndex} from "./ladder-groups";
import type {RoundWindow} from "./ladder-calendar";

export type ProposalAnswer = "yes" | "no";

export interface ScheduleProposal {
  readonly id: string;
  readonly by: string;
  readonly startsAtMs: number;
  readonly place: string;
  readonly answers: Readonly<Record<string, ProposalAnswer>>;
}

export type FixedBy = "consensus" | "first" | "server" | "organizer";

export interface FixedDate {
  readonly proposalId: string;
  readonly by: FixedBy;
}

export type WalkoverReason = "no_proposal" | "no_answer" | "refused_fixed_date" | "organizer";

export interface DeadlineFlags {
  readonly reminderSent?: boolean;
  readonly proposalDeadlineApplied?: boolean;
  readonly scheduleDeadlineApplied?: boolean;
}

export interface GroupScheduleState {
  readonly athleteIds: readonly string[];
  readonly proposals: readonly ScheduleProposal[];
  readonly fixed: FixedDate | null;
  readonly walkovers: Readonly<Record<string, WalkoverReason>>;
  readonly deadlines: DeadlineFlags;
  /** Placar já lançado: os prazos de agendamento deixam de valer. */
  readonly hasResult: boolean;
}

export interface DeadlineActions {
  readonly remindUid: string | null;
  readonly walkovers: readonly {uid: string; reason: WalkoverReason}[];
  readonly fix: FixedDate | null;
  readonly flags: DeadlineFlags;
}

/** Resposta efetiva do atleta à proposta: o autor aceita a própria. */
export function answerOf(proposal: ScheduleProposal, uid: string): ProposalAnswer | null {
  if (proposal.by === uid) return "yes";
  return proposal.answers[uid] ?? null;
}

export function hasResponded(state: GroupScheduleState, uid: string): boolean {
  return state.proposals.some((p) => answerOf(p, uid) != null);
}

export function activeAthletes(state: GroupScheduleState): string[] {
  return state.athleteIds.filter((uid) => !(uid in state.walkovers));
}

/** Primeira proposta que todos aceitaram. */
export function consensusProposal(state: GroupScheduleState): ScheduleProposal | null {
  const active = activeAthletes(state);
  return state.proposals.find((p) => active.every((uid) => answerOf(p, uid) === "yes")) ?? null;
}

/** O mais bem ranqueado do grupo, que fixa a data sem consenso. */
export function firstOfGroup(state: GroupScheduleState): string | null {
  return activeAthletes(state)[0] ?? null;
}

export function responsibleOf(athleteIds: readonly string[]): string {
  return athleteIds[schedulerIndex(athleteIds.length)]!;
}

/**
 * Proposta que o servidor fixa: mais aceites; empate, a aceita pelo mais bem
 * ranqueado; depois, a mais cedo.
 */
export function serverPick(state: GroupScheduleState): ScheduleProposal | null {
  if (state.proposals.length === 0) return null;
  const active = activeAthletes(state);
  const yesVoters = (p: ScheduleProposal) => active.filter((uid) => answerOf(p, uid) === "yes");
  const bestVoter = (p: ScheduleProposal) => {
    const voters = yesVoters(p).map((uid) => state.athleteIds.indexOf(uid));
    return voters.length ? Math.min(...voters) : Number.MAX_SAFE_INTEGER;
  };
  return [...state.proposals].sort((x, y) =>
    yesVoters(y).length - yesVoters(x).length ||
    bestVoter(x) - bestVoter(y) ||
    x.startsAtMs - y.startsAtMs)[0]!;
}

function hasWalkover(state: GroupScheduleState): boolean {
  return Object.keys(state.walkovers).length > 0;
}

/** O que o sweeper aplica agora no grupo. Idempotente pelas `flags`. */
export function evaluateDeadlines(state: GroupScheduleState, window: RoundWindow, nowMs: number): DeadlineActions {
  const none: DeadlineActions = {remindUid: null, walkovers: [], fix: null, flags: state.deadlines};
  if (state.hasResult || hasWalkover(state) || state.athleteIds.length === 0) return none;

  let flags: DeadlineFlags = {...state.deadlines};
  let remindUid: string | null = null;
  const responsible = responsibleOf(state.athleteIds);

  if (!flags.reminderSent && nowMs >= window.reminderAtMs) {
    flags = {...flags, reminderSent: true};
    if (state.proposals.length === 0 && nowMs < window.proposalDeadlineMs) remindUid = responsible;
  }

  if (!flags.proposalDeadlineApplied && nowMs >= window.proposalDeadlineMs) {
    flags = {...flags, proposalDeadlineApplied: true};
    if (state.proposals.length === 0) {
      return {remindUid, walkovers: [{uid: responsible, reason: "no_proposal"}], fix: null, flags};
    }
  }

  if (!flags.scheduleDeadlineApplied && nowMs >= window.scheduleDeadlineMs) {
    flags = {...flags, scheduleDeadlineApplied: true};
    const silent = activeAthletes(state).filter((uid) => !hasResponded(state, uid));
    if (silent.length > 0) {
      return {remindUid, walkovers: silent.map((uid) => ({uid, reason: "no_answer" as const})), fix: null, flags};
    }
    const fix = state.fixed ?? (serverPick(state) ? {proposalId: serverPick(state)!.id, by: "server" as const} : null);
    const fixedProposal = fix ? state.proposals.find((p) => p.id === fix.proposalId) : undefined;
    const refusers = fixedProposal ?
      activeAthletes(state).filter((uid) => answerOf(fixedProposal, uid) === "no") :
      [];
    return {
      remindUid,
      walkovers: refusers.map((uid) => ({uid, reason: "refused_fixed_date" as const})),
      fix: state.fixed ? null : fix,
      flags,
    };
  }

  return {remindUid, walkovers: [], fix: null, flags};
}

export interface ProposalValidationInput {
  readonly startsAtMs: number;
  readonly nowMs: number;
  readonly window: RoundWindow;
}

/** A data proposta precisa estar no futuro e dentro da rodada. */
export function proposalDateError({startsAtMs, nowMs, window}: ProposalValidationInput): string | null {
  if (!Number.isFinite(startsAtMs)) return "Informe a data e a hora do jogo.";
  if (startsAtMs <= nowMs) return "Escolha uma data no futuro.";
  if (startsAtMs >= window.endsAtMs) return "A data precisa estar dentro da rodada.";
  return null;
}
