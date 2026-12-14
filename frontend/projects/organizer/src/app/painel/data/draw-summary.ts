import { groupsOf } from './draw-session-selectors';
import type { DrawSession } from './draw-session.model';

/**
 * Números que a tela de configuração mostra sobre a sessão: formato detectado,
 * combinações possíveis e a trava de segurança antes de começar.
 *
 * Tudo derivado do que já está gravado — nenhuma métrica inventada. É o que
 * permite o organizador conferir "16 duplas, 4 grupos, nenhum bye" antes de
 * apertar o botão que congela o sorteio.
 */

export interface GroupsFormatSummary {
  kind: 'groups';
  teams: number;
  groups: number;
  perGroup: number;
  qualifiers: number;
  /** Modo "melhores campanhas": total geral que avança. Só vem quando > 0 —
   *  e aí é ele que a tela mostra, não `qualifiers` (por grupo). */
  overallQualifiers?: number;
  /** Modo "N por grupo + os melhores X-ésimos": quantas `qualifiers`-ésimas
   *  passam. Só vem quando > 0 (e sem melhores campanhas, que vence). */
  extraQualifiers?: number;
  /** A divisão fecha sem grupo desigual. */
  exact: boolean;
}

export interface DeFormatSummary {
  kind: 'de';
  teams: number;
  locked: number;
  byes: number;
  /** Quantas posições o sorteio distribui. */
  drawn: number;
  /** A planta fecha sem bye. */
  exact: boolean;
}

export type DrawFormatSummary = GroupsFormatSummary | DeFormatSummary;

export function formatSummaryOf(session: DrawSession): DrawFormatSummary {
  const teams = session.entrants.length;

  if (session.format === 'double_elimination') {
    const locked = Math.min(session.config.lockedSeedCount, teams);
    const byes = session.bracketOutline?.byeSeeds.length ?? 0;
    return { kind: 'de', teams, locked, byes, drawn: Math.max(0, teams - locked), exact: byes === 0 };
  }

  const groups = groupsOf(session, 0);
  const capacities = groups.map((g) => g.capacity);
  const overallQualifiers = session.config.overallQualifiers ?? 0;
  const extraQualifiers = overallQualifiers > 0 ? 0 : session.config.extraQualifiers ?? 0;
  return {
    kind: 'groups',
    teams,
    groups: groups.length,
    perGroup: session.config.teamsPerGroup,
    qualifiers: session.config.qualifiersPerGroup,
    ...(overallQualifiers > 0 ? { overallQualifiers } : {}),
    ...(extraQualifiers > 0 ? { extraQualifiers } : {}),
    // "Fecha exatamente" = todos os grupos do mesmo tamanho.
    exact: capacities.length > 0 && capacities.every((c) => c === capacities[0]),
  };
}

/** `Number` perde precisão bem antes disso; acima do teto a tela diz "praticamente infinitas". */
const MAX_DISPLAYABLE = 1e21;

function permutations(total: number, taken: number): number {
  let out = 1;
  for (let i = 0; i < taken; i++) out *= total - i;
  return out;
}

function factorial(n: number): number {
  let out = 1;
  for (let i = 2; i <= n; i++) out *= i;
  return out;
}

/**
 * As cabeças escolhidas têm a POSIÇÃO sorteada, ou entram no lugar que o
 * ranking define (1ª → grupo A / seed 1)?
 *
 * Um conceito, dois campos: nos formatos de caixa é o `seedsPreassigned`
 * desligado; na dupla eliminatória é o `lockedSeedsDrawn`, porque lá o outro
 * campo sempre veio `false` com seed por ranking.
 */
export function seedPositionsDrawn(session: DrawSession): boolean {
  const { constraints } = session.config;
  return session.format === 'double_elimination' ?
    !!constraints.lockedSeedsDrawn :
    !constraints.seedsPreassigned;
}

/** O patch de restrições que liga ou desliga o sorteio da posição das cabeças. */
export function seedPositionsDrawnPatch(
  session: DrawSession,
  drawn: boolean,
): Partial<DrawSession['config']['constraints']> {
  return session.format === 'double_elimination' ?
    { lockedSeedsDrawn: drawn } :
    { seedsPreassigned: !drawn };
}

/**
 * Quantos sorteios diferentes as regras ativas ainda permitem.
 *
 * Não é enfeite: é a resposta para "esse sorteio é mesmo aleatório?". Com potes
 * por ranking o número cai bastante em relação à distribuição livre, e mostrar
 * isso é mais honesto que esconder.
 *
 * `null` quando não há o que sortear ou quando o número passa do que dá para
 * exibir sem mentir sobre a precisão.
 */
export function combinationsOf(session: DrawSession): number | null {
  const teams = session.entrants.length;
  if (teams < 2) return null;

  let total: number;

  if (session.format === 'double_elimination') {
    const locked = Math.min(session.config.lockedSeedCount, teams);
    const open = Math.max(0, teams - locked);
    // Cabeças com posição sorteada permutam entre os seeds delas.
    total = factorial(open) * (seedPositionsDrawn(session) ? factorial(locked) : 1);
    if (total < 2) return null;
  } else if (session.config.constraints.potsPerGroup && session.pots.length > 0) {
    // Um slot de cada grupo por rodada de pote: o pote de tamanho k tem
    // P(grupos, k) arranjos. Pote 1 com lugar pelo ranking não sorteia nada.
    const groupCount = groupsOf(session, 0).length;
    const seedsFixed = !seedPositionsDrawn(session);
    total = session.pots.reduce(
      (acc, pot) =>
        pot.index === 1 && seedsFixed ?
          acc :
          acc * permutations(groupCount, Math.min(pot.teamIds.length, groupCount)),
      1,
    );
  } else {
    // Distribuição livre: multinomial das capacidades dos grupos.
    const capacities = groupsOf(session, 0).map((g) => g.capacity);
    total = capacities.reduce((acc, capacity) => acc / factorial(capacity), factorial(teams));
  }

  if (!Number.isFinite(total) || total > MAX_DISPLAYABLE || total < 1) return null;
  return Math.round(total);
}

/** Rótulo do "fecha exatamente" — a caixa muda de nome com o formato: planta na
 *  dupla eliminatória, grupo na fase de grupos, RODADA da classificatória na
 *  King of the Court. Falar em grupo numa sessão KOTC contradizia o console, o
 *  espelho e o telão, que já dizem "Rodada N". */
function exactLabelOf(session: DrawSession, summary: DrawFormatSummary): string {
  if (session.format === 'double_elimination') {
    return summary.exact ?
      'A planta fecha exatamente. Nenhum bye necessário.' :
      `A planta usa ${summary.kind === 'de' ? summary.byes : 0} bye(s).`;
  }
  if (session.format === 'king_of_court') {
    return summary.exact ?
      'As rodadas fecham exatamente. Nenhuma rodada desigual.' :
      'As rodadas ficam desiguais.';
  }
  return summary.exact ?
    'A chave fecha exatamente. Nenhum grupo desigual.' :
    'Os grupos ficam desiguais.';
}

export interface ReadinessCheck {
  id: 'teams' | 'seeds' | 'exact' | 'schedule';
  label: string;
  ok: boolean;
  /** Pendência que não impede começar. */
  optional: boolean;
}

/**
 * A trava de segurança antes de iniciar o sorteio.
 *
 * Só checa o que dá para verificar de verdade a partir do que está gravado —
 * uma lista de confirmações inventadas seria pior que não ter lista, porque
 * daria falsa segurança.
 */
export function readinessChecksOf(session: DrawSession): ReadinessCheck[] {
  const summary = formatSummaryOf(session);
  const de = session.format === 'double_elimination';
  const seedsReady = de ?
    session.entrants.some((e) => e.lockedSeed != null) || session.config.lockedSeedCount === 0 :
    (session.pots[0]?.teamIds.length ?? 0) > 0;

  return [
    {
      id: 'teams',
      label: `${summary.teams} duplas confirmadas e congeladas na sessão`,
      ok: summary.teams >= 2,
      optional: false,
    },
    {
      id: 'seeds',
      label: de ? 'Cabeças de chave travadas nos primeiros seeds' : 'Potes montados por ranking',
      ok: seedsReady,
      optional: false,
    },
    {
      id: 'exact',
      label: exactLabelOf(session, summary),
      ok: summary.exact,
      optional: true,
    },
    {
      id: 'schedule',
      label: session.scheduledAt ? 'Data e hora da transmissão definidas' : 'Data e hora da transmissão',
      ok: session.scheduledAt != null,
      optional: true,
    },
  ];
}
