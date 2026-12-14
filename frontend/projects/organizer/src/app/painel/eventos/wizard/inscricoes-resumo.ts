import { onlinePaymentLabel, registrationHoldLabel, type TournamentCreateDraft } from '../../data/tournament-create.model';

/** Coluna fixa do passo "Inscrições": a política de vagas em texto pronto. */
export interface RegistrationSummary {
  opensAt: string;
  closesAt: string;
  payment: string;
  /** Pelo app (Pix/cartão) — a linha "Recebimento" ganha o verde de dinheiro garantido. */
  paymentInApp: boolean;
  hold: string;
  holdEnabled: boolean;
  /** Regras de vaga ligadas, na ordem dos toggles. */
  rules: readonly string[];
}

const FULL_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric' });
const TIME = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit' });

/** Repasse das inscrições pagas pelo app (mesmo prazo citado na opção de pagamento). */
export const APP_PAYOUT_DELAY_LABEL = 'D+2';

/** "13/12/2026, 20:13"; sem data, "A definir". */
export function registrationDateLabel(at: Date | null): string {
  return at ? `${FULL_DATE.format(at)}, ${TIME.format(at)}` : 'A definir';
}

export function registrationSummary(d: TournamentCreateDraft): RegistrationSummary {
  const paymentInApp = d.paymentMode === 'appPixCard';
  const rules = [
    d.waitlistEnabled ? 'Lista de espera' : null,
    d.requireFormedPair ? 'Dupla formada' : null,
    d.registrationHoldEnabled ? 'Prazo p/ pagar' : null,
  ].filter((r): r is string => r !== null);
  return {
    opensAt: registrationDateLabel(d.registrationOpensAt),
    closesAt: registrationDateLabel(d.registrationClosesAt),
    payment: paymentInApp
      ? `${onlinePaymentLabel(d.onlinePaymentMethods)} (${APP_PAYOUT_DELAY_LABEL})`
      : 'Direto com o organizador',
    paymentInApp,
    hold: d.registrationHoldEnabled ? registrationHoldLabel(d.registrationHoldMinutes) : 'Sem prazo',
    holdEnabled: d.registrationHoldEnabled,
    rules,
  };
}
