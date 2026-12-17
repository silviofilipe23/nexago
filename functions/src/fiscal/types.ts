/** Tipos do módulo fiscal. Nenhum deles conhece o emissor ou o gateway. */
import type {Timestamp} from "firebase-admin/firestore";

export type FiscalMode = "always" | "on_demand" | "off";
export type FiscalConfigStatus = "draft" | "testing" | "active" | "error";

export type FiscalInvoiceOrigin = "booking" | "club" | "manual" | "activation_test";
export type FiscalInvoiceStatus =
  | "requested"
  | "processing"
  | "authorized"
  | "rejected"
  | "cancelled"
  | "cancellation_failed";

/**
 * Classificação de IBS/CBS do serviço, exigida na NFS-e a partir de 2027.
 * Quem define os códigos é o contador da arena; o sistema só valida o formato.
 */
export interface FiscalServiceIbsCbs {
  /** CST de IBS/CBS, 3 dígitos. Ex.: "000" tributação integral, "200" redução. */
  situacaoTributaria: string;
  /**
   * cClassTrib, 6 dígitos, começando pelo CST. Ex.: "200027" (locação de
   * imóvel) para a quadra, "200041" (educação desportiva) para a aula.
   */
  classificacaoTributaria: string;
  /** Código NBS, ex.: "1.2205.12.00" (educação desportiva e recreacional). */
  codigoNbs?: string;
  /** Indicador da operação (cIndOp), 6 dígitos. */
  codigoIndicadorOperacao?: string;
}

export interface FiscalService {
  id: string;
  /** Código do serviço na tabela do município. */
  codigoMunicipal: string;
  descricao: string;
  /** Alíquota de ISS em percentual, ex.: 2 para 2%. */
  aliquotaIss: number;
  /** Ausente nos serviços cadastrados antes da reforma: a nota sai sem o grupo. */
  ibsCbs?: FiscalServiceIbsCbs | null;
}

export interface FiscalAddress {
  logradouro: string;
  numero: string;
  complemento?: string;
  bairro: string;
  municipio: string;
  uf: string;
  cep: string;
  /** Código IBGE de 7 dígitos. */
  codigoIbge: string;
}

export interface ArenaFiscalConfig {
  cnpj: string;
  razaoSocial: string;
  nomeFantasia?: string;
  enderecoFiscal: FiscalAddress;
  inscricaoMunicipal: string;
  regimeTributario: "simples_nacional" | "lucro_presumido" | "lucro_real" | "mei";
  /** Id da arena dentro do emissor. */
  issuerId?: string;
  /** Nome do secret no Secret Manager. NUNCA o valor. */
  credentialSecretName?: string;
  certificateExpiresAt?: Timestamp;
  services: FiscalService[];
  defaultServiceIdBooking?: string;
  defaultServiceIdClub?: string;
  mode: FiscalMode;
  status: FiscalConfigStatus;
  statusMessage?: string;
  /** Aceite do termo que autoriza a nexaGO a emitir em nome da arena. */
  authorizationAcceptedAt?: Timestamp;
  authorizationAcceptedByUid?: string;
  authorizationTermVersion?: string;
  updatedAt?: Timestamp;
}

export interface FiscalTomador {
  nome: string;
  cpfCnpj: string;
  email?: string;
  endereco?: FiscalAddress;
}

export interface FiscalInvoice {
  arenaId: string;
  origin: FiscalInvoiceOrigin;
  originId: string | null;
  /**
   * Id da fatia em `arenaBookings/{originId}/paymentShares/{shareId}` quando o
   * pedido nasceu de um pagamento dividido. Nulo/ausente no pagamento único da
   * reserva — é ele que diz onde procurar a confirmação do pagamento.
   */
  shareId?: string | null;
  idempotencyKey: string;
  serviceId: string;
  codigoMunicipal: string;
  aliquotaIss: number;
  /** Cópia da classificação do serviço no momento do pedido. */
  ibsCbs?: FiscalServiceIbsCbs | null;
  descricao: string;
  tomador: FiscalTomador;
  /** Uid do atleta quando conhecido. As rules dependem dele. */
  tomadorUid: string | null;
  valorBrutoReais: number;
  status: FiscalInvoiceStatus;
  numero?: string;
  serie?: string;
  codigoVerificacao?: string;
  pdfUrl?: string;
  xmlUrl?: string;
  errorMessage?: string;
  requestedByUid?: string;
  issuedByUid?: string;
  createdAt?: Timestamp;
  processedAt?: Timestamp;
  authorizedAt?: Timestamp;
  cancelledAt?: Timestamp;
}
