/**
 * Salva só o catálogo de serviços da configuração fiscal (códigos municipais,
 * ISS, classificação de IBS/CBS e serviços padrão).
 *
 * O assistente (`saveArenaFiscalConfig`) reenvia o cadastro inteiro: registra
 * de novo no emissor, pede o certificado e volta a config para `testing` com a
 * emissão desligada. Para trocar um código de serviço numa arena que já emite,
 * isso derrubaria a emissão até uma nova nota de teste. Aqui nada disso muda:
 * status, modo, emissor, certificado e aceite do termo ficam como estão.
 *
 * Os pedidos de nota já criados guardam uma cópia do serviço, então a troca
 * vale só para as notas pedidas daqui em diante.
 */
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {FieldValue, getFirestore, type Firestore} from "firebase-admin/firestore";
import {CLIENT_FACING_REGIONS} from "../function-regions";
import {assertManagesArena, normalizeServices} from "./arena-fiscal-config";
import type {FiscalService} from "./types";

export interface SaveFiscalServicesInput {
  arenaId: string;
  callerUid: string;
  services: unknown;
  /** Ausente mantém o padrão atual; `null` tira o padrão. */
  defaultServiceIdBooking?: string | null;
  defaultServiceIdClub?: string | null;
}

export interface SaveFiscalServicesResult {
  services: FiscalService[];
  defaultServiceIdBooking: string | null;
  defaultServiceIdClub: string | null;
}

/** Limite folgado: uma arena tem poucos serviços, e o doc tem teto de 1 MiB. */
const MAX_SERVICES = 50;

function invalid(message: string): HttpsError {
  return new HttpsError("invalid-argument", `INVALID_SERVICES: ${message}`);
}

/** Confere que há texto, mas grava como veio, igual ao assistente. */
function requiredText(value: unknown, label: string, position: number): string {
  if (typeof value !== "string" || !value.trim()) {
    throw invalid(`informe ${label} do serviço ${position}.`);
  }
  return value;
}

/**
 * O que chega do cliente é `unknown`. Monta cada serviço só com os campos que
 * o módulo fiscal lê, para o catálogo gravado ter a mesma forma do assistente.
 */
function parseService(raw: unknown, position: number): FiscalService {
  if (!raw || typeof raw !== "object") throw invalid(`serviço ${position} inválido.`);
  const item = raw as Record<string, unknown>;
  const aliquotaIss = item.aliquotaIss;
  if (typeof aliquotaIss !== "number" || !Number.isFinite(aliquotaIss) || aliquotaIss < 0) {
    throw invalid(`a alíquota de ISS do serviço ${position} deve ser um número a partir de 0.`);
  }
  const service: FiscalService = {
    id: requiredText(item.id, "o identificador", position),
    codigoMunicipal: requiredText(item.codigoMunicipal, "o código municipal", position),
    descricao: requiredText(item.descricao, "a descrição", position),
    aliquotaIss,
  };
  if (item.ibsCbs === undefined) return service;
  return {...service, ibsCbs: item.ibsCbs as FiscalService["ibsCbs"]};
}

export function parseServiceCatalog(raw: unknown): FiscalService[] {
  if (!Array.isArray(raw) || raw.length === 0) {
    throw new HttpsError("invalid-argument", "Cadastre ao menos um serviço.");
  }
  if (raw.length > MAX_SERVICES) throw invalid(`no máximo ${MAX_SERVICES} serviços.`);
  const services = raw.map((item, index) => parseService(item, index + 1));
  const ids = new Set(services.map((s) => s.id));
  if (ids.size !== services.length) throw invalid("há serviços com o mesmo identificador.");
  return normalizeServices(services);
}

/**
 * Resolve o padrão que fica gravado. Ausente no pedido mantém o atual, e ele
 * precisa continuar no catálogo: tirar o serviço padrão sem escolher outro
 * faria as notas de reserva ou clubinho pararem sem aviso.
 */
function resolveDefault(
  requested: string | null | undefined,
  current: unknown,
  ids: Set<string>,
  label: string,
): string | null {
  const value = requested === undefined ? (typeof current === "string" ? current : null) : requested;
  if (value === null || value === "") return null;
  if (typeof value !== "string" || !ids.has(value)) {
    throw new HttpsError(
      "invalid-argument",
      `INVALID_DEFAULT_SERVICE: o serviço padrão de ${label} não está no catálogo.`,
    );
  }
  return value;
}

/**
 * Com a emissão ligada, a nota de cada reserva paga usa o serviço padrão de
 * reserva: gravar o catálogo sem ele faria essas notas pararem sem aviso. É a
 * mesma regra do botão "Salvar serviços" no passo 2 do assistente; aqui ela
 * vale também para quem chama o callable por fora da tela. Config sem `mode`
 * conta como desligada, igual ao portal.
 */
function assertBookingDefaultWhileIssuing(mode: unknown, defaultServiceIdBooking: string | null): void {
  const issuing = typeof mode === "string" && mode !== "off";
  if (issuing && !defaultServiceIdBooking) {
    throw new HttpsError(
      "failed-precondition",
      "BOOKING_DEFAULT_REQUIRED: a emissão está ligada: marque um serviço como \"Padrão reserva\" " +
        "antes de salvar. Sem ele, as notas das reservas pagas deixam de ser emitidas.",
    );
  }
}

export async function saveArenaFiscalServicesCore(
  db: Firestore,
  input: SaveFiscalServicesInput,
): Promise<SaveFiscalServicesResult> {
  if (typeof input.arenaId !== "string" || !input.arenaId) {
    throw new HttpsError("invalid-argument", "Arena não informada.");
  }
  await assertManagesArena(db, input.arenaId, input.callerUid);
  const services = parseServiceCatalog(input.services);
  const ids = new Set(services.map((s) => s.id));
  const ref = db.doc(`arenas/${input.arenaId}/fiscal/config`);

  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "NOT_CONFIGURED: conclua o cadastro fiscal antes de editar o catálogo.",
      );
    }
    const current = snap.data() ?? {};
    const result: SaveFiscalServicesResult = {
      services,
      defaultServiceIdBooking: resolveDefault(
        input.defaultServiceIdBooking,
        current.defaultServiceIdBooking,
        ids,
        "reserva",
      ),
      defaultServiceIdClub: resolveDefault(
        input.defaultServiceIdClub,
        current.defaultServiceIdClub,
        ids,
        "clubinho",
      ),
    };
    assertBookingDefaultWhileIssuing(current.mode, result.defaultServiceIdBooking);
    // Só o catálogo. Status, modo, emissor, credencial e aceite do termo não
    // entram: a arena que já emite continua emitindo.
    tx.update(ref, {...result, updatedAt: FieldValue.serverTimestamp()});
    return result;
  });
}

export const saveArenaFiscalServices = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const callerUid = request.auth?.uid;
  if (!callerUid) {
    throw new HttpsError("unauthenticated", "Faça login para continuar.");
  }
  const data = (request.data ?? {}) as Omit<SaveFiscalServicesInput, "callerUid">;
  const result = await saveArenaFiscalServicesCore(getFirestore(), {
    arenaId: data.arenaId,
    services: data.services,
    defaultServiceIdBooking: data.defaultServiceIdBooking,
    defaultServiceIdClub: data.defaultServiceIdClub,
    callerUid,
  });
  return {ok: true, ...result};
});
