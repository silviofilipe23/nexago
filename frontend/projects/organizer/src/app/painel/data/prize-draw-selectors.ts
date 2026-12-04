import type { PillTone } from './mock-data';
import type {
  Prize,
  PrizeAward,
  PrizeDraw,
  PrizeEligibility,
  PrizeLogEntry,
  PrizeLogKind,
  PrizeRequirement,
  PrizeRequirementType,
} from './prize-draw.model';

/**
 * Leituras derivadas do Sorteio de brindes — funções puras, sem Angular nem Firestore.
 * Servem a lista (A1), o console (A3), o telão e o comprovante públicos.
 */

/** Award que ocupa unidade: `absent` e `unmet` devolvem a unidade ao sorteio. */
export function occupiesUnit(award: PrizeAward): boolean {
  return award.status === 'pending' || award.status === 'delivered';
}

/** Unidades já sorteadas (pendentes de entrega + entregues). */
export function usedUnits(prize: Prize): number {
  return prize.awards.filter(occupiesUnit).length;
}

/** Contrato: `quantity − awards com status pending|delivered`. */
export function remainingUnits(prize: Prize): number {
  return Math.max(0, prize.quantity - usedUnits(prize));
}

export function deliveredUnits(prize: Prize): number {
  return prize.awards.filter((a) => a.status === 'delivered').length;
}

export function pendingAwards(prize: Prize): PrizeAward[] {
  return prize.awards.filter((a) => a.status === 'pending');
}

/** Índice que o console manda em `drawNextPrizeAward` — a posição do próximo award. */
export function nextAwardIndex(prize: Prize): number {
  return prize.awards.length;
}

export function luckyLabel(n: number): string {
  return String(Math.max(0, Math.floor(n))).padStart(3, '0');
}

export function shortHash(hash: string): string {
  return hash ? `${hash.slice(0, 10)}…` : '—';
}

export function eligibilityLabel(eligibility: PrizeEligibility): string {
  return eligibility === 'registered' ? 'Só inscritos' : 'Todos os atletas';
}

const REQUIREMENT_SHORT: Record<PrizeRequirementType, string> = {
  follow: 'Seguir',
  post_tag: 'Postar e marcar',
  comment: 'Comentar',
  custom: 'Outro',
};

export const REQUIREMENT_TYPE_LABEL: Record<PrizeRequirementType, string> = {
  follow: 'Seguir perfil',
  post_tag: 'Postar e marcar',
  comment: 'Comentar no post',
  custom: 'Outro (texto livre)',
};

/** Frase do requisito como o atleta e a organização leem. */
export function requirementLabel(req: PrizeRequirement): string {
  switch (req.type) {
    case 'follow':
      return req.handle ? `Seguir ${req.handle} no Instagram` : 'Seguir o perfil no Instagram';
    case 'post_tag':
      return req.handle ? `Postar marcando ${req.handle}` : 'Postar marcando o perfil';
    case 'comment':
      return 'Comentar no post';
    case 'custom':
      return req.text ?? 'Requisito do apoiador';
  }
}

/** Linha de apoio (observação, link) mostrada embaixo da frase. */
export function requirementDetail(req: PrizeRequirement): string | null {
  if (req.type === 'custom') return null;
  if (req.type === 'comment') return [req.url, req.text].filter(Boolean).join(' · ') || null;
  return req.text;
}

export function requirementsShortLabel(reqs: readonly PrizeRequirement[]): string {
  if (reqs.length === 0) return 'Nenhum';
  return [...new Set(reqs.map((r) => REQUIREMENT_SHORT[r.type]))].join(' · ');
}

export interface PrizeRowSummary {
  readonly id: string;
  readonly name: string;
  readonly sponsorLabel: string;
  readonly eligibilityLabel: string;
  readonly requirementsLabel: string;
  readonly quantity: number;
  readonly entrants: number;
  readonly used: number;
  readonly delivered: number;
  readonly remaining: number;
  readonly statusLabel: string;
  readonly statusTone: PillTone;
}

export function prizeStatusOf(
  prize: Prize,
  drawStatus: PrizeDraw['status'],
): { label: string; tone: PillTone } {
  if (prize.status === 'draft') return { label: 'Rascunho', tone: 'dim' };
  const remaining = remainingUnits(prize);
  const delivered = deliveredUnits(prize);
  if (remaining === 0 && delivered === prize.quantity) return { label: 'Entregue', tone: 'green' };
  if (remaining === 0) return { label: 'Sorteado', tone: 'orange' };
  if (drawStatus === 'closed') return { label: 'Encerrado', tone: 'dim' };
  if (drawStatus === 'live') return { label: 'Ao vivo', tone: 'red' };
  return { label: 'Lista aberta', tone: 'green' };
}

export function prizeRowSummary(prize: Prize, draw: Pick<PrizeDraw, 'status' | 'entrantCounts'>): PrizeRowSummary {
  const status = prizeStatusOf(prize, draw.status);
  return {
    id: prize.id,
    name: prize.name,
    sponsorLabel: prize.sponsorName ? `Oferecido por ${prize.sponsorName}` : 'Sem apoiador',
    eligibilityLabel: eligibilityLabel(prize.eligibility),
    requirementsLabel: requirementsShortLabel(prize.requirements),
    quantity: prize.quantity,
    entrants: draw.entrantCounts[prize.id] ?? 0,
    used: usedUnits(prize),
    delivered: deliveredUnits(prize),
    remaining: remainingUnits(prize),
    statusLabel: status.label,
    statusTone: status.tone,
  };
}

export interface PrizeDrawTotals {
  readonly prizes: number;
  readonly published: number;
  readonly units: number;
  readonly drawn: number;
  readonly delivered: number;
}

export function prizeDrawTotals(draw: PrizeDraw | null): PrizeDrawTotals {
  const prizes = draw?.prizes ?? [];
  return {
    prizes: prizes.length,
    published: prizes.filter((p) => p.status === 'published').length,
    units: prizes.reduce((sum, p) => sum + p.quantity, 0),
    drawn: prizes.reduce((sum, p) => sum + usedUnits(p), 0),
    delivered: prizes.reduce((sum, p) => sum + deliveredUnits(p), 0),
  };
}

export function findAward(draw: PrizeDraw, prizeId: string | null, awardIndex: number | null): {
  prize: Prize | null;
  award: PrizeAward | null;
} {
  const prize = prizeId ? draw.prizes.find((p) => p.id === prizeId) ?? null : null;
  const award = prize && awardIndex != null ? prize.awards.find((a) => a.index === awardIndex) ?? null : null;
  return { prize, award };
}

// ── Telão ─────────────────────────────────────────────────────────────────────

export type TelaoFocusKind = 'waiting' | 'drawn' | 'closed';

export interface PrizeTelaoFocus {
  readonly kind: TelaoFocusKind;
  /** Brinde em foco: o do último sorteado, ou o primeiro publicado com unidade sobrando. */
  readonly prize: Prize | null;
  /** Último sorteado (mesmo se depois foi marcado ausente / não cumpriu). */
  readonly award: PrizeAward | null;
}

function lastDrawnEntry(log: readonly PrizeLogEntry[]): PrizeLogEntry | null {
  return log.reduce<PrizeLogEntry | null>(
    (last, e) => (e.kind === 'drawn' && (last == null || e.index > last.index) ? e : last),
    null,
  );
}

/** O que o telão mostra agora — só do documento, para TV e espelho ficarem iguais. */
export function telaoFocusOf(draw: PrizeDraw): PrizeTelaoFocus {
  const published = draw.prizes.filter((p) => p.status === 'published');
  if (draw.status === 'closed') return { kind: 'closed', prize: null, award: null };
  const last = lastDrawnEntry(draw.log);
  if (last) {
    const { prize, award } = findAward(draw, last.prizeId, last.awardIndex);
    if (prize && award) return { kind: 'drawn', prize, award };
  }
  const next = published.find((p) => remainingUnits(p) > 0) ?? published[0] ?? null;
  return { kind: 'waiting', prize: next, award: null };
}

/** Ganhadores com unidade (pendente ou entregue), na ordem do sorteio — tela de encerramento. */
export function winnersOf(draw: PrizeDraw): Array<{ prize: Prize; award: PrizeAward }> {
  return draw.prizes
    .flatMap((prize) => prize.awards.filter(occupiesUnit).map((award) => ({ prize, award })))
    .sort((a, b) => (a.award.drawnAt ?? 0) - (b.award.drawnAt ?? 0));
}

// ── Registro ─────────────────────────────────────────────────────────────────

export interface PrizeLogRow {
  readonly index: number;
  readonly at: number | null;
  readonly kind: PrizeLogKind;
  readonly prizeName: string | null;
  readonly text: string;
  readonly hash: string;
}

function who(award: PrizeAward | null): string {
  return award ? `${award.displayName} (${luckyLabel(award.luckyNumber)})` : 'Atleta';
}

export function logRowOf(entry: PrizeLogEntry, draw: PrizeDraw): PrizeLogRow {
  const { prize, award } = findAward(draw, entry.prizeId, entry.awardIndex);
  const base = { index: entry.index, at: entry.at, kind: entry.kind, prizeName: prize?.name ?? null, hash: entry.hash };
  switch (entry.kind) {
    case 'started':
      return { ...base, text: 'Sorteio iniciado' };
    case 'closed':
      return { ...base, text: 'Sorteio encerrado' };
    case 'drawn': {
      const among = entry.eligibleCount != null ? ` entre ${entry.eligibleCount} elegíveis` : '';
      return { ...base, text: `sorteado ${who(award)}${among}` };
    }
    case 'delivered':
      return { ...base, text: `${who(award)} retirou o brinde` };
    case 'absent':
      return { ...base, text: `${who(award)} ausente · unidade volta ao sorteio` };
    case 'unmet': {
      const req = prize?.requirements.find((r) => r.id === award?.unmetRequirementId);
      const reqLabel = req ? ` (${requirementLabel(req)})` : '';
      return { ...base, text: `${who(award)} não cumpriu requisito${reqLabel} · unidade volta ao sorteio` };
    }
  }
}

/** Registro do mais novo para o mais antigo (console). */
export function logRowsNewestFirst(draw: PrizeDraw): PrizeLogRow[] {
  return [...draw.log].sort((a, b) => b.index - a.index).map((e) => logRowOf(e, draw));
}

export function prizeDrawStatusLabel(status: PrizeDraw['status']): string {
  return { draft: 'Rascunho', open: 'Lista aberta', live: 'Ao vivo', closed: 'Encerrado' }[status];
}
