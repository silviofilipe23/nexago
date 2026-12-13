import {
  AUTO_REQUIREMENT_KINDS,
  DEFAULT_REFERRAL,
  RAFFLE_LIMITS as L,
  isNoSignupMode,
  type EntryMode,
  type Raffle,
  type RaffleGender,
  type RaffleReferral,
  type RaffleRequirement,
  type RaffleStatus,
  type RequirementKind,
} from './raffle';
import { isAutoKind } from './raffle-requirements';

/**
 * Formulário do editor de sorteio ⇄ entrada da callable `upsertRaffle`
 * (`functions/src/raffle-input.ts`). As regras daqui espelham as do servidor só para avisar
 * antes; quem decide é a callable.
 */

export interface PrizeForm {
  /** Chave local (track do `@for`); o `id` só existe depois de salvo. */
  key: string;
  id: string | null;
  name: string;
  quantity: number;
  sponsorName: string;
  imageUrl: string | null;
}

export interface RequirementForm {
  key: string;
  id: string | null;
  kind: RequirementKind;
  sports: string[];
  state: string;
  city: string;
  min: number;
  /** `YYYY-MM-DD` (account_before). */
  before: string;
  handle: string;
  url: string;
  text: string;
  /** `gender`: '' até escolher. */
  gender: RaffleGender | '';
}

export interface RaffleForm {
  /** Só muda no rascunho; depois vai sempre o gravado. */
  entryMode: EntryMode;
  title: string;
  description: string;
  coverUrl: string | null;
  /** `YYYY-MM-DDTHH:mm` (input datetime-local, horário do navegador). */
  closesAt: string;
  drawAt: string;
  prizes: PrizeForm[];
  requirements: RequirementForm[];
  referral: RaffleReferral;
  alternates: number;
  /**
   * Atletas escolhidos (`selected`). O form guarda a lista nas outras modalidades também, para voltar
   * a `selected` sem perder; o payload só leva no `selected`.
   */
  participantUids: string[];
}

export interface PrizePayload {
  id?: string;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
}

export interface RequirementPayload {
  id?: string;
  kind: RequirementKind;
  sports?: string[];
  state?: string;
  city?: string | null;
  min?: number;
  beforeMs?: number;
  handle?: string;
  url?: string;
  text?: string;
  gender?: RaffleGender;
}

export interface UpsertRafflePayload {
  raffleId?: string;
  entryMode: EntryMode;
  title: string;
  description: string;
  coverUrl: string | null;
  closesAt: number | null;
  drawAt: number | null;
  prizes: PrizePayload[];
  requirements: RequirementPayload[];
  referral: RaffleReferral;
  alternates: number;
  /** Só no `selected`: a lista inteira, a cada save (o servidor acerta as entradas). */
  participantUids?: string[];
}

export type KeyFactory = () => string;

const INSTAGRAM_PATTERN = /^[a-z0-9._]{1,30}$/;
const UF_PATTERN = /^[A-Z]{2}$/;
const HTTPS_PATTERN = /^https:\/\/\S+$/i;
const DAY_MS = 24 * 60 * 60 * 1000;
/** Prazo padrão de um sorteio novo. */
const DEFAULT_OPEN_DAYS = 14;

// ---------- datas ----------

const pad = (n: number): string => String(n).padStart(2, '0');

/** ms → `YYYY-MM-DDTHH:mm` no fuso do navegador (o do input datetime-local). */
export function toDateTimeInput(ms: number | null): string {
  if (ms === null) return '';
  const d = new Date(ms);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** `YYYY-MM-DDTHH:mm` (fuso do navegador) → ms; vazio ou inválido → `null`. */
export function fromDateTimeInput(value: string): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(value.trim());
  if (!match) return null;
  const [, y, mo, d, h, mi] = match.map(Number) as [number, number, number, number, number, number];
  const ms = new Date(y, mo - 1, d, h, mi).getTime();
  return Number.isFinite(ms) ? ms : null;
}

/** ms → `YYYY-MM-DD` no fuso do navegador. */
export function toDateInput(ms: number | null): string {
  if (ms === null) return '';
  const d = new Date(ms);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

/** `YYYY-MM-DD` → fim daquele dia (a conta pode ter sido criada até 23:59:59 dele). */
export function endOfDayMs(value: string): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value.trim());
  if (!match) return null;
  const [, y, mo, d] = match.map(Number) as [number, number, number, number];
  const ms = new Date(y, mo - 1, d, 23, 59, 59, 999).getTime();
  return Number.isFinite(ms) ? ms : null;
}

// ---------- montagem ----------

/** "@Perfil" / "perfil" → "@perfil"; vazio → "". Mesmo formato que o servidor grava. */
export function normalizeHandle(raw: string): string {
  const bare = raw.trim().replace(/^@/, '').toLowerCase();
  return bare ? `@${bare}` : '';
}

export function newPrize(key: string): PrizeForm {
  return { key, id: null, name: '', quantity: 1, sponsorName: '', imageUrl: null };
}

export function newRequirement(kind: RequirementKind, key: string): RequirementForm {
  return {
    key,
    id: null,
    kind,
    sports: [],
    state: '',
    city: '',
    min: 1,
    before: '',
    handle: '',
    url: '',
    text: '',
    gender: '',
  };
}

/** Sorteio novo: um prêmio em branco, cadastro completo ligado e inscrições por 14 dias. */
export function emptyRaffleForm(nowMs: number, key: KeyFactory): RaffleForm {
  const closes = new Date(nowMs + DEFAULT_OPEN_DAYS * DAY_MS);
  closes.setHours(23, 59, 0, 0);
  return {
    entryMode: 'signup',
    title: '',
    description: '',
    coverUrl: null,
    closesAt: toDateTimeInput(closes.getTime()),
    drawAt: '',
    prizes: [newPrize(key())],
    requirements: [newRequirement('profile_complete', key())],
    referral: { ...DEFAULT_REFERRAL },
    alternates: 2,
    participantUids: [],
  };
}

function requirementForm(r: RaffleRequirement, key: string): RequirementForm {
  return {
    key,
    id: r.id || null,
    kind: r.kind,
    sports: [...(r.sports ?? [])],
    state: r.state ?? '',
    city: r.city ?? '',
    min: r.min ?? 1,
    before: toDateInput(r.beforeMs),
    handle: r.handle ?? '',
    url: r.url ?? '',
    text: r.text ?? '',
    gender: r.gender ?? '',
  };
}

/** `participantUids`: as entradas do sorteio `selected` (o doc não guarda a lista). */
export function formFromRaffle(raffle: Raffle, key: KeyFactory, participantUids: readonly string[] = []): RaffleForm {
  return {
    entryMode: raffle.entryMode,
    title: raffle.title,
    description: raffle.description,
    coverUrl: raffle.coverUrl,
    closesAt: toDateTimeInput(raffle.closesAtMs),
    drawAt: toDateTimeInput(raffle.drawAtMs),
    prizes: raffle.prizes.map((p) => ({
      key: key(),
      id: p.id || null,
      name: p.name,
      quantity: p.quantity,
      sponsorName: p.sponsorName ?? '',
      imageUrl: p.imageUrl,
    })),
    requirements: sortRequirements(raffle.requirements.map((r) => requirementForm(r, key()))),
    referral: { ...raffle.referral },
    alternates: raffle.alternates,
    participantUids: raffle.entryMode === 'selected' ? [...participantUids] : [],
  };
}

/** Automáticos primeiro, na ordem do contrato; declarados depois, na ordem em que entraram. */
export function sortRequirements(list: readonly RequirementForm[]): RequirementForm[] {
  const rank = (r: RequirementForm): number =>
    isAutoKind(r.kind) ? (AUTO_REQUIREMENT_KINDS as readonly string[]).indexOf(r.kind) : AUTO_REQUIREMENT_KINDS.length;
  return list
    .map((r, i) => ({ r, i }))
    .sort((a, b) => rank(a.r) - rank(b.r) || a.i - b.i)
    .map(({ r }) => r);
}

/** Liga ou desliga um requisito automático (cada tipo automático aparece no máximo uma vez). */
export function toggleAutoRequirement(
  list: readonly RequirementForm[],
  kind: RequirementKind,
  on: boolean,
  key: string,
): RequirementForm[] {
  const without = list.filter((r) => r.kind !== kind);
  return on ? sortRequirements([...without, newRequirement(kind, key)]) : without;
}

// ---------- regras de edição ----------

export function isEditableStatus(status: RaffleStatus): boolean {
  return status === 'draft' || status === 'open';
}

/** Requisitos, indicação e suplentes travam no primeiro participante (o servidor recusa mudança). */
export function rulesLocked(raffle: Pick<Raffle, 'status' | 'entrantCount'> | null): boolean {
  return raffle !== null && raffle.status !== 'draft' && raffle.entrantCount > 0;
}

/** A modalidade só muda enquanto o sorteio é rascunho (o servidor recusa depois). */
export function entryModeLocked(raffle: Pick<Raffle, 'status'> | null): boolean {
  return raffle !== null && raffle.status !== 'draft';
}

/** Modalidade que vai para o servidor: a do form no rascunho; a gravada depois. */
export function effectiveEntryMode(form: Pick<RaffleForm, 'entryMode'>, saved: Pick<Raffle, 'status' | 'entryMode'> | null): EntryMode {
  return saved !== null && entryModeLocked(saved) ? saved.entryMode : form.entryMode;
}

/**
 * Sem inscrição (`everyone`, `selected`): requisitos declarados e indicação não se aplicam (o
 * servidor recusa declarados e desliga a indicação). O form guarda o que tinha, para voltar a
 * `signup` sem perder; o payload sai sem eles.
 */
export function requirementsForMode(list: readonly RequirementForm[], mode: EntryMode): RequirementForm[] {
  return isNoSignupMode(mode) ? list.filter((r) => isAutoKind(r.kind)) : [...list];
}

export interface EveryoneStripped {
  declared: number;
  referral: boolean;
}

/** O que uma modalidade sem inscrição vai deixar de fora ao salvar; `null` = nada. */
export function everyoneStripped(form: Pick<RaffleForm, 'requirements' | 'referral'>): EveryoneStripped | null {
  const declared = form.requirements.filter((r) => !isAutoKind(r.kind)).length;
  const referral = form.referral.enabled;
  return declared > 0 || referral ? { declared, referral } : null;
}

/** "Ao salvar, saem 2 requisitos declarados e a indicação de amigos: não valem para todo mundo." */
export function everyoneStrippedNote(stripped: EveryoneStripped | null): string {
  if (stripped === null) return '';
  const parts: string[] = [];
  if (stripped.declared > 0) {
    parts.push(stripped.declared === 1 ? '1 requisito declarado' : `${stripped.declared} requisitos declarados`);
  }
  if (stripped.referral) parts.push('a indicação de amigos');
  return `Ao salvar, saem ${parts.join(' e ')}: sem inscrição não há como o atleta declarar nem indicar.`;
}

/** Aberto: não entra nem sai prêmio, e a quantidade só aumenta. */
export function prizeListLocked(raffle: Pick<Raffle, 'status'> | null): boolean {
  return raffle !== null && raffle.status !== 'draft';
}

// ---------- payload ----------

function requirementPayload(r: RequirementForm): RequirementPayload {
  const base: RequirementPayload = { kind: r.kind, ...(r.id ? { id: r.id } : {}) };
  const note = r.text.trim();
  switch (r.kind) {
    case 'sport':
      return { ...base, sports: [...r.sports] };
    case 'location':
      return { ...base, state: r.state.trim().toUpperCase(), city: r.city.trim() || null };
    case 'min_tournaments':
    case 'min_bookings':
      return { ...base, min: Math.trunc(r.min) };
    case 'account_before': {
      const beforeMs = endOfDayMs(r.before);
      return beforeMs === null ? base : { ...base, beforeMs };
    }
    case 'gender':
      return r.gender ? { ...base, gender: r.gender } : base;
    case 'follow':
    case 'post_tag':
      return { ...base, handle: normalizeHandle(r.handle), ...(note ? { text: note } : {}) };
    case 'comment':
      return { ...base, url: r.url.trim(), ...(note ? { text: note } : {}) };
    case 'custom':
      return { ...base, text: note };
    default:
      return base;
  }
}

/** O requisito como está gravado, para reenviar idêntico quando as regras travaram. */
export function savedRequirementPayload(r: RaffleRequirement): RequirementPayload {
  return {
    id: r.id,
    kind: r.kind,
    ...(r.sports ? { sports: [...r.sports] } : {}),
    ...(r.state ? { state: r.state } : {}),
    ...(r.city ? { city: r.city } : {}),
    ...(r.min !== null ? { min: r.min } : {}),
    ...(r.beforeMs !== null ? { beforeMs: r.beforeMs } : {}),
    ...(r.handle ? { handle: r.handle } : {}),
    ...(r.url ? { url: r.url } : {}),
    ...(r.text ? { text: r.text } : {}),
    ...(r.gender ? { gender: r.gender } : {}),
  };
}

/**
 * Entrada de `upsertRaffle`. Com as regras travadas (`saved` aberto com participante), requisitos,
 * indicação e suplentes vão exatamente como estão gravados: a tela não consegue mudá-los e o
 * servidor compara campo a campo.
 */
export function raffleFormPayload(form: RaffleForm, raffleId: string | null, saved: Raffle | null): UpsertRafflePayload {
  const locked = rulesLocked(saved);
  const entryMode = effectiveEntryMode(form, saved);
  const noSignup = isNoSignupMode(entryMode);
  return {
    ...(raffleId ? { raffleId } : {}),
    entryMode,
    title: form.title.trim(),
    description: form.description.trim(),
    coverUrl: form.coverUrl,
    closesAt: fromDateTimeInput(form.closesAt),
    drawAt: fromDateTimeInput(form.drawAt),
    prizes: form.prizes.map((p) => ({
      ...(p.id ? { id: p.id } : {}),
      name: p.name.trim(),
      quantity: Math.trunc(p.quantity),
      sponsorName: p.sponsorName.trim() || null,
      imageUrl: p.imageUrl,
    })),
    requirements:
      locked && saved
        ? saved.requirements.map(savedRequirementPayload)
        : sortRequirements(requirementsForMode(form.requirements, entryMode)).map(requirementPayload),
    referral: locked && saved ? { ...saved.referral } : noSignup ? { ...DEFAULT_REFERRAL } : referralPayload(form.referral),
    alternates: locked && saved ? saved.alternates : Math.trunc(form.alternates),
    ...(entryMode === 'selected' ? { participantUids: [...form.participantUids] } : {}),
  };
}

function referralPayload(r: RaffleReferral): RaffleReferral {
  return r.enabled
    ? { enabled: true, ticketsPerReferral: Math.trunc(r.ticketsPerReferral), maxBonusTickets: Math.trunc(r.maxBonusTickets) }
    : { ...DEFAULT_REFERRAL };
}

/** Base do "alteração não salva": o form sem as chaves locais. */
export function formSnapshot(form: RaffleForm): string {
  return JSON.stringify({
    ...form,
    prizes: form.prizes.map(({ key: _key, ...rest }) => rest),
    requirements: form.requirements.map(({ key: _key, ...rest }) => rest),
    participantUids: [...form.participantUids].sort(),
  });
}

// ---------- validação ----------

const intIn = (n: number, min: number, max: number): boolean => Number.isInteger(n) && n >= min && n <= max;

function requirementError(r: RequirementForm): string | null {
  switch (r.kind) {
    case 'sport':
      if (r.sports.length === 0) return 'Escolha ao menos um esporte no requisito de esporte.';
      return r.sports.length > L.sportsMax ? `No máximo ${L.sportsMax} esportes.` : null;
    case 'location':
      return UF_PATTERN.test(r.state.trim().toUpperCase()) ? null : 'Escolha a UF no requisito de cidade.';
    case 'min_tournaments':
    case 'min_bookings':
      return intIn(r.min, 1, L.minCountMax) ? null : `O mínimo de torneios/reservas vai de 1 a ${L.minCountMax}.`;
    case 'account_before':
      return endOfDayMs(r.before) === null ? 'Informe a data limite de criação da conta.' : null;
    case 'gender':
      return r.gender ? null : 'Escolha o gênero no requisito de gênero.';
    case 'follow':
    case 'post_tag': {
      const bare = normalizeHandle(r.handle).slice(1);
      return INSTAGRAM_PATTERN.test(bare) ? null : 'Informe o @ do perfil do Instagram (sem link).';
    }
    case 'comment':
      return HTTPS_PATTERN.test(r.url.trim()) ? null : 'O link do post para comentar precisa começar com https://.';
    case 'custom':
      return r.text.trim() ? null : 'O requisito de texto livre precisa de texto.';
    default:
      return null;
  }
}

function prizeErrors(form: RaffleForm, saved: Raffle | null): string[] {
  const errors: string[] = [];
  if (form.prizes.length === 0) errors.push('Cadastre ao menos um prêmio.');
  if (form.prizes.length > L.prizesMax) errors.push(`No máximo ${L.prizesMax} prêmios.`);
  form.prizes.forEach((p, i) => {
    const label = `Prêmio ${i + 1}`;
    const name = p.name.trim();
    if (!name) errors.push(`${label}: informe o nome.`);
    if (name.length > L.prizeNameMax) errors.push(`${label}: nome com no máximo ${L.prizeNameMax} caracteres.`);
    if (!intIn(p.quantity, 1, L.prizeQuantityMax)) errors.push(`${label}: quantidade de 1 a ${L.prizeQuantityMax}.`);
    const before = saved?.status === 'open' ? saved.prizes.find((s) => s.id === p.id) : undefined;
    if (before && p.quantity < before.quantity) {
      errors.push(`${label}: com o sorteio aberto a quantidade só pode aumentar (era ${before.quantity}).`);
    }
  });
  return errors;
}

function dateErrors(form: RaffleForm, nowMs: number, saved: Raffle | null): string[] {
  const errors: string[] = [];
  const closes = fromDateTimeInput(form.closesAt);
  const draw = form.drawAt.trim() ? fromDateTimeInput(form.drawAt) : null;
  if (closes === null) {
    errors.push('Informe até quando vão as inscrições.');
  } else if (saved?.status === 'open' && saved.closesAtMs !== null && closes < saved.closesAtMs) {
    errors.push('Com o sorteio aberto o prazo de inscrição só pode ser estendido.');
  } else if ((saved === null || saved.status === 'draft') && closes <= nowMs) {
    errors.push('O fim das inscrições precisa ser no futuro.');
  }
  if (form.drawAt.trim() && draw === null) errors.push('Data do sorteio inválida.');
  if (closes !== null && draw !== null && draw < closes) {
    errors.push('O sorteio precisa ser depois do fim das inscrições.');
  }
  return errors;
}

/** O que impede salvar, em português; vazio = pode mandar. */
export function validateRaffleForm(form: RaffleForm, nowMs: number, saved: Raffle | null): string[] {
  const errors: string[] = [];
  const title = form.title.trim();
  if (title.length < L.titleMin) errors.push(`O título precisa ter pelo menos ${L.titleMin} caracteres.`);
  if (title.length > L.titleMax) errors.push(`O título pode ter no máximo ${L.titleMax} caracteres.`);
  if (form.description.trim().length > L.descriptionMax) {
    errors.push(`A descrição pode ter no máximo ${L.descriptionMax} caracteres.`);
  }
  errors.push(...dateErrors(form, nowMs, saved));
  errors.push(...prizeErrors(form, saved));
  const mode = effectiveEntryMode(form, saved);
  if (mode === 'selected') {
    if (form.participantUids.length > L.participantsMax) errors.push(`No máximo ${L.participantsMax} atletas escolhidos.`);
    if (saved !== null && saved.status !== 'draft' && form.participantUids.length === 0) {
      errors.push('Escolha ao menos um atleta para participar.');
    }
  }
  if (!rulesLocked(saved)) {
    // Só o que vai ser enviado: sem inscrição, declarados e indicação saem do payload.
    const noSignup = isNoSignupMode(mode);
    const requirements = requirementsForMode(form.requirements, mode);
    if (requirements.length > L.requirementsMax) errors.push(`No máximo ${L.requirementsMax} requisitos.`);
    for (const r of requirements) {
      const e = requirementError(r);
      if (e && !errors.includes(e)) errors.push(e);
    }
    if (form.referral.enabled && !noSignup) {
      if (!intIn(form.referral.ticketsPerReferral, 1, L.ticketsPerReferralMax)) {
        errors.push(`Chances por amigo: de 1 a ${L.ticketsPerReferralMax}.`);
      }
      if (!intIn(form.referral.maxBonusTickets, 1, L.maxBonusTicketsMax)) {
        errors.push(`Teto de chances extras: de 1 a ${L.maxBonusTicketsMax}.`);
      }
    }
    if (!intIn(form.alternates, 0, L.alternatesMax)) errors.push(`Suplentes: de 0 a ${L.alternatesMax}.`);
  }
  return errors;
}
