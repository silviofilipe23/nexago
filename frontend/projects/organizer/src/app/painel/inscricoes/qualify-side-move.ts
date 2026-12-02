import { brl } from '../data/plan-contracts';
import { qualifyLinkOfMain, qualifyLinkOfQualifier } from '../data/qualify-link';
import type { OrganizerTournament } from '../data/tournament.model';

/**
 * Troca de lado no qualify, vista pelo painel: quando a gaveta oferece "Mover para o qualify" /
 * "Mover para a principal" e o que a confirmação diz. O servidor (`organizerMoveQualifySide`) é
 * quem decide de verdade; aqui só se esconde o que ele já recusaria.
 */

export type QualifySide = 'main' | 'qualify';

export interface QualifySideMove {
  toSide: QualifySide;
  toCategoryId: string;
  label: string;
}

/** Mesmos status de "chave existe e vale" do servidor — rascunho não trava. */
const PUBLISHED_BRACKET_STATUSES = new Set(['published', 'completed']);

export function qualifySideMoveFor(
  inscription: { categoryId: string | null; viaQualify: boolean; paymentStatus: string; onWaitlist?: boolean },
  tournament: Pick<OrganizerTournament, 'qualifyLinks' | 'categories'> | null,
): QualifySideMove | null {
  const categoryId = inscription.categoryId?.trim() ?? '';
  const waitlisted = inscription.onWaitlist === true || inscription.paymentStatus === 'waitlist';
  if (!tournament || !categoryId || inscription.viaQualify || waitlisted) return null;

  const asQualifier = qualifyLinkOfQualifier(tournament, categoryId);
  const link = asQualifier ?? qualifyLinkOfMain(tournament, categoryId);
  if (!link) return null;

  const published = tournament.categories.some(
    (c) =>
      (c.id === link.mainCategoryId || c.id === link.qualifyCategoryId) &&
      PUBLISHED_BRACKET_STATUSES.has(c.bracketStatus ?? ''),
  );
  if (published) return null;

  return asQualifier
    ? { toSide: 'main', toCategoryId: link.mainCategoryId, label: 'Mover para a principal' }
    : { toSide: 'qualify', toCategoryId: link.qualifyCategoryId, label: 'Mover para o qualify' };
}

export interface QualifySideMoveConfirmParams {
  teamName: string;
  toSide: QualifySide;
  /** Nome da categoria principal (o qualify se chama "<principal> · Qualify"). */
  mainName: string;
  /** Teto do destino; `null` = sem teto declarado. */
  capacity: number | null;
  /** Inscrições do destino fora da lista de espera. */
  occupied: number;
  /** Já pago pela dupla, em reais. */
  paidAmount: number;
  /** Taxa do destino, em reais. */
  targetFee: number;
}

function toCents(reais: number): number {
  return Math.round(reais * 100);
}

/** Valor já pago fica como está (decisão de 02/12/2026): o aviso mostra a diferença para o
 *  organizador acertar à mão. */
export function feeNotice(toSide: QualifySide, paidAmount: number, targetFee: number): string {
  const paid = toCents(paidAmount);
  const fee = toCents(targetFee);
  if (paid <= 0 || paid === fee) return '';
  const target = toSide === 'qualify' ? 'do qualify' : 'da chave principal';
  const direction = paid < fee ? 'cobrar' : 'devolver';
  return (
    ` Já pago: ${brl(paid)}. Taxa ${target}: ${brl(fee)}.` +
    ` Diferença de ${brl(Math.abs(fee - paid))} a ${direction} à parte. O valor pago fica como está.`
  );
}

function capacityNotice(toSide: QualifySide, capacity: number | null, occupied: number): string {
  if (capacity == null) return '';
  if (occupied >= capacity) {
    return toSide === 'qualify'
      ? ` O qualify está lotado (${occupied} de ${capacity}).`
      : ` As vagas diretas estão preenchidas (${occupied} de ${capacity}).`;
  }
  return toSide === 'qualify'
    ? ` Vagas ocupadas no qualify: ${occupied} de ${capacity}.`
    : ` Vagas diretas ocupadas: ${occupied} de ${capacity}.`;
}

export function qualifySideMoveConfirm(params: QualifySideMoveConfirmParams): {
  title: string;
  message: string;
  confirmLabel: string;
} {
  const { teamName, toSide, mainName, capacity, occupied, paidAmount, targetFee } = params;
  const title = toSide === 'qualify' ? 'Mover para o qualify' : 'Mover para a principal';
  const lead =
    toSide === 'qualify'
      ? `${teamName} sai das vagas diretas e passa a jogar o qualify de ${mainName}.`
      : `${teamName} sai do qualify e entra direto na chave principal de ${mainName}.`;
  const message =
    lead + capacityNotice(toSide, capacity, occupied) + feeNotice(toSide, paidAmount, targetFee) + ' Os atletas são avisados.';
  return { title, message, confirmLabel: title };
}
