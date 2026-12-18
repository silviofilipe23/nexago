/** Espelha `arenas/{arenaId}/fiscal/config` gravado pelas functions. */

export type FiscalMode = 'always' | 'on_demand' | 'off';
export type FiscalConfigStatus = 'draft' | 'testing' | 'active' | 'error';

export const FISCAL_MODE_LABEL: Record<FiscalMode, string> = {
  always: 'Emitir sempre',
  on_demand: 'Só quando o cliente pedir',
  off: 'Desligado',
};

const FISCAL_CONFIG_STATUS_LABEL: Record<FiscalConfigStatus, string> = {
  draft: 'Rascunho',
  testing: 'Em teste',
  active: 'Ativa',
  error: 'Com erro',
};

export function fiscalConfigStatusLabel(status: FiscalConfigStatus): string {
  return FISCAL_CONFIG_STATUS_LABEL[status];
}

/**
 * Classificação de IBS/CBS do serviço (reforma tributária). Espelha `FiscalServiceIbsCbs` das
 * functions: mesmos nomes de campo, mesmas regras de formato (ver `functions/FISCAL.md`).
 */
export interface FiscalServiceIbsCbsView {
  situacaoTributaria: string;
  classificacaoTributaria: string;
  codigoNbs?: string;
  codigoIndicadorOperacao?: string;
}

export type IbsCbsField = keyof FiscalServiceIbsCbsView;

export type IbsCbsErrors = Partial<Record<IbsCbsField, string>>;

export interface FiscalServiceView {
  id: string;
  codigoMunicipal: string;
  descricao: string;
  aliquotaIss: number;
  /** Ausente (ou nulo) enquanto o contador não definiu os códigos: a nota sai sem o grupo. */
  ibsCbs?: FiscalServiceIbsCbsView | null;
}

export interface ArenaFiscalConfigView {
  cnpj: string;
  razaoSocial: string;
  inscricaoMunicipal: string;
  services: FiscalServiceView[];
  defaultServiceIdBooking: string | null;
  defaultServiceIdClub: string | null;
  mode: FiscalMode;
  status: FiscalConfigStatus;
  statusMessage: string | null;
}

function asString(value: unknown, fallback = ''): string {
  return typeof value === 'string' ? value : fallback;
}

/** Config incompleta é normal: o wizard grava em etapas. */
export function mapFiscalConfig(raw: Record<string, unknown> | undefined): ArenaFiscalConfigView | null {
  if (!raw) return null;
  const services = Array.isArray(raw['services']) ? (raw['services'] as FiscalServiceView[]) : [];
  return {
    cnpj: asString(raw['cnpj']),
    razaoSocial: asString(raw['razaoSocial']),
    inscricaoMunicipal: asString(raw['inscricaoMunicipal']),
    services,
    defaultServiceIdBooking: (raw['defaultServiceIdBooking'] as string) ?? null,
    defaultServiceIdClub: (raw['defaultServiceIdClub'] as string) ?? null,
    mode: (raw['mode'] as FiscalMode) ?? 'off',
    status: (raw['status'] as FiscalConfigStatus) ?? 'draft',
    statusMessage: (raw['statusMessage'] as string) ?? null,
  };
}

const IBS_CBS_FIELDS: IbsCbsField[] = [
  'situacaoTributaria',
  'classificacaoTributaria',
  'codigoNbs',
  'codigoIndicadorOperacao',
];

/** Os quatro campos sem espaços nas pontas; campo opcional vazio sai do objeto. */
function trimIbsCbs(value: FiscalServiceIbsCbsView): FiscalServiceIbsCbsView {
  const codigoNbs = value.codigoNbs?.trim() ?? '';
  const codigoIndicadorOperacao = value.codigoIndicadorOperacao?.trim() ?? '';
  return {
    situacaoTributaria: value.situacaoTributaria?.trim() ?? '',
    classificacaoTributaria: value.classificacaoTributaria?.trim() ?? '',
    ...(codigoNbs ? { codigoNbs } : {}),
    ...(codigoIndicadorOperacao ? { codigoIndicadorOperacao } : {}),
  };
}

/** Nenhum dos quatro campos preenchido: o serviço não tem classificação. */
export function isIbsCbsEmpty(value: FiscalServiceIbsCbsView | null | undefined): boolean {
  if (!value) return true;
  return IBS_CBS_FIELDS.every((field) => !(value[field] ?? '').trim());
}

/**
 * Mesmas regras de `validateServiceIbsCbs` nas functions, para o gestor ver o erro no campo antes
 * de enviar. Vazio é válido: classificação é opcional até o contador definir os códigos.
 */
export function ibsCbsErrors(value: FiscalServiceIbsCbsView | null | undefined): IbsCbsErrors {
  if (isIbsCbsEmpty(value)) return {};
  const v = trimIbsCbs(value!);
  const errors: IbsCbsErrors = {};
  if (!/^\d{3}$/.test(v.situacaoTributaria)) {
    errors.situacaoTributaria = 'O CST deve ter 3 dígitos.';
  }
  if (!/^\d{6}$/.test(v.classificacaoTributaria)) {
    errors.classificacaoTributaria = 'O cClassTrib deve ter 6 dígitos.';
  } else if (!errors.situacaoTributaria && !v.classificacaoTributaria.startsWith(v.situacaoTributaria)) {
    errors.classificacaoTributaria = 'O cClassTrib deve começar pelos 3 dígitos do CST.';
  }
  if (v.codigoNbs && !/^\d\.\d{4}\.\d{2}\.\d{2}$/.test(v.codigoNbs)) {
    errors.codigoNbs = 'O NBS deve estar no formato 0.0000.00.00.';
  }
  if (v.codigoIndicadorOperacao && !/^\d{6}$/.test(v.codigoIndicadorOperacao)) {
    errors.codigoIndicadorOperacao = 'O indicador de operação deve ter 6 dígitos.';
  }
  return errors;
}

/**
 * Aplica a digitação de um campo sobre os códigos atuais. Apagar o último campo devolve `null`: o
 * serviço volta a não ter classificação.
 */
export function patchIbsCbs(
  current: FiscalServiceIbsCbsView | null | undefined,
  field: IbsCbsField,
  raw: string,
): FiscalServiceIbsCbsView | null {
  const next: FiscalServiceIbsCbsView = {
    ...(current ?? { situacaoTributaria: '', classificacaoTributaria: '' }),
    [field]: raw,
  };
  return isIbsCbsEmpty(next) ? null : next;
}

export function hasIbsCbsErrors(value: FiscalServiceIbsCbsView | null | undefined): boolean {
  return Object.keys(ibsCbsErrors(value)).length > 0;
}

/**
 * Serviço no formato que `saveArenaFiscalConfig` recebe. Sem códigos, a chave `ibsCbs` nem entra:
 * o envio fica idêntico ao de antes da reforma.
 */
export function toServicePayload(service: FiscalServiceView): FiscalServiceView {
  const base: FiscalServiceView = {
    id: service.id,
    codigoMunicipal: service.codigoMunicipal,
    descricao: service.descricao,
    aliquotaIss: service.aliquotaIss,
  };
  if (isIbsCbsEmpty(service.ibsCbs)) return base;
  return { ...base, ibsCbs: trimIbsCbs(service.ibsCbs!) };
}
