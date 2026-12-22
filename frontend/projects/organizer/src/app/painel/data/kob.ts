/** Rei/Rainha da Praia no painel: a leitura da partida e do plano vem do módulo que o portal do
 *  atleta também usa; aqui ficam só os erros das callables do formato. */

import { kobGroupLabel, kobStageName, type KobConfig } from '@nexago/king-of-beach';

export {
  isKingOfBeachMatchType,
  kobGroupLabel,
  kobPhaseLabel,
  kobPhaseOrder,
  kobRoundLabel,
  kobSlotLabel,
  kobStateFrom,
} from '@nexago/king-of-beach';
export type { KobMatchState } from '@nexago/king-of-beach';

/** "do Grupo A", "da segunda fase" ou, com vários grupos nela, "do Grupo A da segunda fase". */
export function kobWhereText(stage: number, groupId: string): string {
  const group = kobGroupLabel(groupId);
  return [group ? `do ${group}` : null, stage > 1 || !group ? `da ${kobStageName(stage)}` : null].filter(Boolean).join(' ');
}

/** Campos do `bracketConfig` que a geração do formato manda ao servidor. */
export type KobBracketConfig = KobConfig;

function strOf(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function idsOf(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.map(strOf).filter((id) => id.length > 0) : [];
}

function recordOf(raw: unknown): Record<string, unknown> {
  return raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {};
}

export interface KobErrorDetails {
  reason: string | null;
  /** `kob_cut_tie`: grupos de atletas empatados na linha de corte. */
  ties: string[][];
  /** `kob_cut_tie`: ordem que o servidor sugere confirmar. */
  proposed: string[];
}

/** Lê `error.details` das callables do formato, para a tela nunca depender do texto do erro. */
export function kobErrorDetails(error: unknown): KobErrorDetails {
  const details = recordOf(recordOf(error)['details']);
  const ties = details['ties'];
  return {
    reason: strOf(details['reason']) || null,
    ties: Array.isArray(ties) ? ties.map(idsOf).filter((tie) => tie.length > 0) : [],
    proposed: idsOf(details['proposed']),
  };
}
