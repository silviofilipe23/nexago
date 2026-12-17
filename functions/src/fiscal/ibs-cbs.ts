/**
 * Campos da reforma tributária (IBS/CBS) na NFS-e. Funções puras.
 *
 * A partir de 2027 cada nota precisa da classificação de IBS/CBS do serviço
 * (CST e cClassTrib), e a nota de serviço intermediado por plataforma leva o
 * grupo do intermediário com o CNPJ da nexaGO (Ato Conjunto RFB/CGIBS 4/2026).
 *
 * O que NÃO está aqui de propósito: alíquotas e valores de IBS/CBS. A base de
 * cálculo e a alíquota dependem do regime da arena e da redução do cClassTrib,
 * e ficam para depois da validação do contador. A classificação é o que o
 * leiaute exige; valor errado numa nota é pior do que valor ausente.
 */
import {normalizeCpfCnpj} from "../asaas-customer";
import type {FiscalInvoiceOrigin, FiscalServiceIbsCbs} from "./types";

export type ValidateIbsCbsResult =
  | {ok: true; value: FiscalServiceIbsCbs | null}
  | {ok: false; message: string};

const CST_PATTERN = /^\d{3}$/;
const CLASS_TRIB_PATTERN = /^\d{6}$/;
/** NBS no formato publicado, ex.: 1.2205.12.00. */
const NBS_PATTERN = /^\d\.\d{4}\.\d{2}\.\d{2}$/;
const INDICADOR_OPERACAO_PATTERN = /^\d{6}$/;

function trimmed(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

/**
 * Valida a classificação de IBS/CBS que o gestor cadastrou num serviço.
 * Ausente é válido: a arena que ainda não cadastrou continua emitindo como
 * antes.
 */
export function validateServiceIbsCbs(raw: unknown): ValidateIbsCbsResult {
  if (raw === undefined || raw === null) return {ok: true, value: null};
  if (typeof raw !== "object") {
    return {ok: false, message: "Classificação de IBS/CBS inválida."};
  }
  const input = raw as Record<string, unknown>;
  const situacaoTributaria = trimmed(input.situacaoTributaria);
  const classificacaoTributaria = trimmed(input.classificacaoTributaria);
  const codigoNbs = trimmed(input.codigoNbs);
  const codigoIndicadorOperacao = trimmed(input.codigoIndicadorOperacao);

  if (!CST_PATTERN.test(situacaoTributaria)) {
    return {ok: false, message: "O CST de IBS/CBS deve ter 3 dígitos."};
  }
  if (!CLASS_TRIB_PATTERN.test(classificacaoTributaria)) {
    return {ok: false, message: "O cClassTrib deve ter 6 dígitos."};
  }
  if (!classificacaoTributaria.startsWith(situacaoTributaria)) {
    return {ok: false, message: "O cClassTrib deve começar pelos 3 dígitos do CST."};
  }
  if (codigoNbs && !NBS_PATTERN.test(codigoNbs)) {
    return {ok: false, message: "O código NBS deve estar no formato 0.0000.00.00."};
  }
  if (codigoIndicadorOperacao && !INDICADOR_OPERACAO_PATTERN.test(codigoIndicadorOperacao)) {
    return {ok: false, message: "O indicador de operação deve ter 6 dígitos."};
  }

  return {
    ok: true,
    value: {
      situacaoTributaria,
      classificacaoTributaria,
      ...(codigoNbs ? {codigoNbs} : {}),
      ...(codigoIndicadorOperacao ? {codigoIndicadorOperacao} : {}),
    },
  };
}

export interface FiscalIntermediary {
  cnpj: string;
  razaoSocial: string;
}

/** Origens cujo pagamento passou pelo app: a nexaGO intermediou o serviço. */
const PLATFORM_INTERMEDIATED: ReadonlySet<FiscalInvoiceOrigin> = new Set(["booking", "club"]);

/**
 * Grupo do intermediário da nota, ou `null` quando não se aplica. A nota
 * manual e a de teste não passaram por pagamento no app; e, sem CNPJ válido
 * configurado, é melhor emitir sem o grupo do que com dado errado.
 */
export function intermediarioFor(
  origin: FiscalInvoiceOrigin,
  nexago: FiscalIntermediary,
): FiscalIntermediary | null {
  if (!PLATFORM_INTERMEDIATED.has(origin)) return null;
  const cnpj = normalizeCpfCnpj(nexago.cnpj);
  if (!isValidCnpj(cnpj)) return null;
  return {cnpj, razaoSocial: nexago.razaoSocial.trim()};
}

const CNPJ_WEIGHTS = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];

function cnpjCheckDigit(base: string): number {
  const weights = CNPJ_WEIGHTS.slice(CNPJ_WEIGHTS.length - base.length);
  // CNPJ alfanumérico (2026+): cada caractere vale o código ASCII menos 48,
  // o que mantém o cálculo antigo para os dígitos.
  const sum = [...base].reduce((acc, ch, i) => acc + (ch.charCodeAt(0) - 48) * weights[i], 0);
  const rest = sum % 11;
  return rest < 2 ? 0 : 11 - rest;
}

/** CNPJ com os dois dígitos verificadores conferidos (aceita o alfanumérico). */
export function isValidCnpj(value: string): boolean {
  const cnpj = normalizeCpfCnpj(value);
  if (!/^[0-9A-Z]{12}[0-9]{2}$/.test(cnpj)) return false;
  if (/^(\d)\1{13}$/.test(cnpj)) return false;
  const first = cnpjCheckDigit(cnpj.slice(0, 12));
  const second = cnpjCheckDigit(cnpj.slice(0, 12) + first);
  return cnpj.endsWith(`${first}${second}`);
}
