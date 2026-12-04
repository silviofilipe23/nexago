import type {
  Prize,
  PrizeEligibility,
  PrizeRequirement,
  PrizeRequirementType,
  PrizeStatus,
} from './prize-draw.model';
import { usedUnits } from './prize-draw-selectors';

/**
 * Editor do brinde (gaveta "Novo brinde"): rascunho, validação e payload da callable
 * `upsertPrizeDrawPrize`. Puro — a gaveta só chama estas funções.
 */

export const MAX_PRIZE_REQUIREMENTS = 5;
export const MAX_PRIZE_NAME_LENGTH = 80;
export const MAX_PRIZE_QUANTITY = 999;
export const MAX_REQUIREMENT_TEXT_LENGTH = 200;

const HANDLE_PATTERN = /^@[A-Za-z0-9._]{1,30}$/;
const URL_PATTERN = /^https:\/\/\S+\.\S+/i;

export interface PrizeDraft {
  readonly id: string | null;
  readonly name: string;
  readonly quantity: number;
  readonly sponsorName: string;
  readonly imageUrl: string | null;
  readonly eligibility: PrizeEligibility;
  readonly requirements: readonly PrizeRequirement[];
}

export interface PrizeUpsertPayload {
  readonly id?: string;
  readonly name: string;
  readonly quantity: number;
  readonly sponsorName: string | null;
  readonly imageUrl: string | null;
  readonly eligibility: PrizeEligibility;
  readonly requirements: readonly PrizeRequirement[];
  readonly status: PrizeStatus;
}

export function emptyPrizeDraft(): PrizeDraft {
  return {
    id: null,
    name: '',
    quantity: 1,
    sponsorName: '',
    imageUrl: null,
    eligibility: 'registered',
    requirements: [],
  };
}

export function draftFromPrize(prize: Prize): PrizeDraft {
  return {
    id: prize.id,
    name: prize.name,
    quantity: prize.quantity,
    sponsorName: prize.sponsorName ?? '',
    imageUrl: prize.imageUrl,
    eligibility: prize.eligibility,
    requirements: prize.requirements,
  };
}

/**
 * "@perfil" a partir do que o organizador colar: `perfil`, `@perfil` ou o link
 * `instagram.com/perfil/`. Contrato: handle sem URL.
 */
export function normalizeHandle(raw: string | null): string | null {
  const value = (raw ?? '').trim();
  if (!value) return null;
  const fromUrl = value.match(/instagram\.com\/([A-Za-z0-9._]+)/i)?.[1];
  const bare = (fromUrl ?? value).replace(/^@+/, '').replace(/\/+$/, '');
  return bare ? `@${bare}` : null;
}

let requirementSeq = 0;

/** Id local do requisito — o servidor guarda o que receber. */
export function newRequirementId(now: number = Date.now()): string {
  requirementSeq = (requirementSeq + 1) % 1000;
  return `req_${now.toString(36)}${requirementSeq.toString(36)}`;
}

export function newRequirement(type: PrizeRequirementType, id: string = newRequirementId()): PrizeRequirement {
  return { id, type, handle: null, url: null, text: null };
}

export function addRequirement(
  list: readonly PrizeRequirement[],
  type: PrizeRequirementType,
  id?: string,
): readonly PrizeRequirement[] {
  if (list.length >= MAX_PRIZE_REQUIREMENTS) return list;
  return [...list, newRequirement(type, id)];
}

export function updateRequirement(
  list: readonly PrizeRequirement[],
  id: string,
  patch: Partial<Omit<PrizeRequirement, 'id'>>,
): readonly PrizeRequirement[] {
  return list.map((r) => (r.id === id ? { ...r, ...patch } : r));
}

export function removeRequirement(list: readonly PrizeRequirement[], id: string): readonly PrizeRequirement[] {
  return list.filter((r) => r.id !== id);
}

export function moveRequirement(
  list: readonly PrizeRequirement[],
  id: string,
  delta: -1 | 1,
): readonly PrizeRequirement[] {
  const from = list.findIndex((r) => r.id === id);
  const to = from + delta;
  if (from < 0 || to < 0 || to >= list.length) return list;
  const next = [...list];
  [next[from], next[to]] = [next[to]!, next[from]!];
  return next;
}

/** Mensagem do primeiro problema do requisito, ou `null`. */
export function requirementError(req: PrizeRequirement): string | null {
  const text = req.text?.trim() ?? '';
  if (text.length > MAX_REQUIREMENT_TEXT_LENGTH) return `Texto com no máximo ${MAX_REQUIREMENT_TEXT_LENGTH} caracteres.`;
  switch (req.type) {
    case 'follow':
    case 'post_tag': {
      const handle = normalizeHandle(req.handle);
      if (!handle) return 'Informe o @perfil do apoiador.';
      if (!HANDLE_PATTERN.test(handle)) return 'Perfil inválido: use só letras, números, ponto e _.';
      return null;
    }
    case 'comment': {
      const url = req.url?.trim() ?? '';
      if (!url) return 'Cole o link do post.';
      if (!URL_PATTERN.test(url)) return 'Link inválido: comece com https://';
      return null;
    }
    case 'custom':
      return text ? null : 'Descreva o requisito.';
  }
}

export function requirementsError(list: readonly PrizeRequirement[]): string | null {
  if (list.length > MAX_PRIZE_REQUIREMENTS) return `No máximo ${MAX_PRIZE_REQUIREMENTS} requisitos por brinde.`;
  const index = list.findIndex((r) => requirementError(r) != null);
  return index < 0 ? null : `Requisito ${index + 1}: ${requirementError(list[index]!)}`;
}

/** Brinde já sorteado: o servidor só deixa mexer em nome, foto, apoiador e aumentar unidades. */
export function prizeIsLocked(prize: Prize | null): boolean {
  return (prize?.awards.length ?? 0) > 0;
}

export function prizeDraftError(draft: PrizeDraft, original: Prize | null = null): string | null {
  const name = draft.name.trim();
  if (!name) return 'Dê um nome ao brinde.';
  if (name.length > MAX_PRIZE_NAME_LENGTH) return `Nome com no máximo ${MAX_PRIZE_NAME_LENGTH} caracteres.`;
  if (!Number.isInteger(draft.quantity) || draft.quantity < 1) return 'Unidades: no mínimo 1.';
  if (draft.quantity > MAX_PRIZE_QUANTITY) return `Unidades: no máximo ${MAX_PRIZE_QUANTITY}.`;
  if (original && prizeIsLocked(original)) {
    if (draft.quantity < original.quantity) {
      return `Brinde já sorteado: as unidades só podem aumentar (mínimo ${Math.max(original.quantity, usedUnits(original))}).`;
    }
    return null;
  }
  return requirementsError(draft.requirements);
}

function cleanRequirement(req: PrizeRequirement): PrizeRequirement {
  const text = req.text?.trim() || null;
  switch (req.type) {
    case 'follow':
    case 'post_tag':
      return { id: req.id, type: req.type, handle: normalizeHandle(req.handle), url: null, text };
    case 'comment':
      return { id: req.id, type: req.type, handle: normalizeHandle(req.handle), url: req.url?.trim() || null, text };
    case 'custom':
      return { id: req.id, type: req.type, handle: null, url: null, text };
  }
}

export function prizePayload(draft: PrizeDraft, status: PrizeStatus): PrizeUpsertPayload {
  return {
    ...(draft.id ? { id: draft.id } : {}),
    name: draft.name.trim(),
    quantity: draft.quantity,
    sponsorName: draft.sponsorName.trim() || null,
    imageUrl: draft.imageUrl,
    eligibility: draft.eligibility,
    requirements: draft.requirements.map(cleanRequirement),
    status,
  };
}
