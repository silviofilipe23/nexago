/**
 * Dados da nexaGO para o grupo do intermediário da NFS-e. Não são segredo:
 * ficam no `.env` do projeto. Vazios, as notas saem sem o grupo, como antes.
 */
import {defineString} from "firebase-functions/params";
import type {FiscalIntermediary} from "./ibs-cbs";

export const NEXAGO_FISCAL_CNPJ = defineString("NEXAGO_FISCAL_CNPJ", {default: ""});
export const NEXAGO_FISCAL_RAZAO_SOCIAL = defineString("NEXAGO_FISCAL_RAZAO_SOCIAL", {
  default: "",
});

export type ReadNexagoIntermediary = () => FiscalIntermediary;

export const readNexagoIntermediaryFromParams: ReadNexagoIntermediary = () => ({
  cnpj: NEXAGO_FISCAL_CNPJ.value(),
  razaoSocial: NEXAGO_FISCAL_RAZAO_SOCIAL.value(),
});
