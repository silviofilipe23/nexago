import type { TournamentInscription } from './inscriptions-repository';
import { isKingOfBeachCategory } from './kob-category';
import { KOB_MIN_GROUP_SIZE } from './tournament-create.model';

/** Quantas duplas o servidor exige pra publicar uma chave — `generateCategoryBracket` recusa
 *  com "É necessário ao menos 2 equipes pagas" (`functions/src/organizer-category-ops.ts`). */
export const MIN_TEAMS_FOR_BRACKET = 2;

/** Mínimo de inscrições confirmadas para gerar a categoria: o Rei/Rainha da Praia precisa de um
 *  grupo inteiro de atletas; os outros formatos, de duas equipes. */
export function minEligibleForCategory(category: { bracketFormat: string | null } | null): number {
  return isKingOfBeachCategory(category) ? KOB_MIN_GROUP_SIZE : MIN_TEAMS_FOR_BRACKET;
}

/** "Confirmada" no NexaGO = paga, fora da fila de espera e com dupla completa (inscrição solo
 *  esperando parceiro não entra na chave). O `teamId` é o que a geração usa como seed.
 *
 *  Mesmo filtro que o servidor aplica ao montar `paidTeamIds` — mora aqui pra a tela de Equipes
 *  (que decide se oferece o sorteio) e a de Gerar chave (que monta a lista de seeds) contarem a
 *  mesma coisa. */
export function isBracketEligible(inscription: TournamentInscription): boolean {
  return (
    inscription.paid &&
    inscription.paymentStatus !== 'waitlist' &&
    !inscription.partnerPending &&
    !!inscription.teamId
  );
}

/** Duplas confirmadas da lista — o número que o organizador vê antes de sortear. */
export function countBracketEligible(inscriptions: readonly TournamentInscription[]): number {
  return inscriptions.filter(isBracketEligible).length;
}
