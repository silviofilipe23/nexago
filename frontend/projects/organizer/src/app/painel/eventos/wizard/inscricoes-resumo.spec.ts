import { emptyTournamentDraft, type TournamentCreateDraft } from '../../data/tournament-create.model';
import { registrationDateLabel, registrationSummary } from './inscricoes-resumo';

function draft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), ...patch };
}

describe('registrationDateLabel', () => {
  it('formata data e hora; sem data, "A definir"', () => {
    expect(registrationDateLabel(new Date(2026, 11, 13, 20, 13))).toBe('13/12/2026, 20:13');
    expect(registrationDateLabel(null)).toBe('A definir');
  });
});

describe('registrationSummary', () => {
  it('resume janela, recebimento pelo app, garantia e regras ligadas', () => {
    const s = registrationSummary(
      draft({
        registrationOpensAt: new Date(2026, 11, 13, 20, 13),
        registrationClosesAt: new Date(2027, 0, 20, 10, 0),
        paymentMode: 'appPixCard',
        onlinePaymentMethods: ['pix', 'card'],
        waitlistEnabled: true,
        requireFormedPair: true,
        registrationHoldEnabled: true,
        registrationHoldMinutes: 1440,
      }),
    );

    expect(s).toEqual({
      opensAt: '13/12/2026, 20:13',
      closesAt: '20/01/2027, 10:00',
      payment: 'Pix e cartão (D+2)',
      paymentInApp: true,
      hold: '24 horas',
      holdEnabled: true,
      rules: ['Lista de espera', 'Dupla formada', 'Prazo p/ pagar'],
    });
  });

  it('só Pix aparece no recebimento', () => {
    expect(registrationSummary(draft({ paymentMode: 'appPixCard', onlinePaymentMethods: ['pix'] })).payment).toBe('Só Pix (D+2)');
  });

  it('pagamento direto não leva o prazo de repasse do app', () => {
    const s = registrationSummary(draft({ paymentMode: 'directWithOrganizer' }));

    expect(s.payment).toBe('Direto com o organizador');
    expect(s.paymentInApp).toBeFalse();
  });

  it('sem prazo para pagar, a garantia some das regras e vira "Sem prazo"', () => {
    const s = registrationSummary(draft({ waitlistEnabled: false, requireFormedPair: false, registrationHoldEnabled: false }));

    expect(s.hold).toBe('Sem prazo');
    expect(s.holdEnabled).toBeFalse();
    expect(s.rules).toEqual([]);
  });
});
