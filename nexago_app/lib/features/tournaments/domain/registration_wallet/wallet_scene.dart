import '../registration_payment_method.dart';

/// O momento da carteira. A tela é uma só: muda o que está no palco.
enum WalletStage {
  /// Quanto e com que meio.
  choosing,

  /// A cobrança foi pedida e a resposta não chegou.
  generating,

  /// Código Pix vivo.
  pix,

  /// Checkout do cartão vivo.
  card,

  /// A parte de quem está na tela caiu; a inscrição ainda espera alguém.
  paid,

  /// Todo mundo pagou.
  confirmed,

  /// A vaga venceu e não dá para abrir outra cobrança.
  expired,

  /// A reserva foi cancelada aqui.
  cancelled;

  bool get isLive => this == pix || this == card;
  bool get isSettled => this == paid || this == confirmed;
  bool get isOut => this == expired || this == cancelled;

  /// A cobrança já foi pedida ou a escolha ainda está aberta.
  bool get isBeforeCharge => this == choosing || this == generating;
}

/// Decide a cena.
///
/// Só dois fatos dizem "pago": a inscrição paga e a parcela paga de quem está
/// na tela. Eles vencem tudo, inclusive um prazo que venceu com o Pix já a
/// caminho.
WalletStage walletStage({
  required bool isRegistrationPaid,
  required bool isPartnerPending,
  required bool isMySharePaid,
  required bool isCancelled,
  required bool isExpired,
  required bool isGenerating,
  required RegistrationPaymentMethod? liveMethod,
}) {
  if (isRegistrationPaid) {
    // Solo que pagou o total: a vaga é dele, mas falta escolher a dupla.
    return isPartnerPending ? WalletStage.paid : WalletStage.confirmed;
  }
  if (isMySharePaid) return WalletStage.paid;
  if (isCancelled) return WalletStage.cancelled;
  if (isExpired) return WalletStage.expired;
  if (isGenerating) return WalletStage.generating;
  return switch (liveMethod) {
    RegistrationPaymentMethod.pix => WalletStage.pix,
    RegistrationPaymentMethod.card => WalletStage.card,
    null => WalletStage.choosing,
  };
}

/// Folga de arredondamento do servidor (`canChargeTournamentFull`).
const double _paidTolerance = 0.001;

/// O servidor só cobra a inscrição inteira enquanto ninguém pagou nada.
bool walletCanPayFull({
  required double paidAmount,
  required List<String> sharePaidUids,
}) => paidAmount <= _paidTolerance && sharePaidUids.isEmpty;

/// Os cartões da carteira: a inscrição grátis de embaixador vem na frente dos
/// meios que o torneio aceita.
enum WalletCard {
  free,
  pix,
  card;

  static WalletCard of(RegistrationPaymentMethod method) => switch (method) {
    RegistrationPaymentMethod.pix => pix,
    RegistrationPaymentMethod.card => card,
  };

  /// `null` na inscrição grátis: não há cobrança.
  RegistrationPaymentMethod? get method => switch (this) {
    free => null,
    pix => RegistrationPaymentMethod.pix,
    card => RegistrationPaymentMethod.card,
  };
}

List<WalletCard> walletCards({
  required List<RegistrationPaymentMethod> methods,
  required bool hasFreeShare,
}) => List.unmodifiable([
  if (hasFreeShare) WalletCard.free,
  ...methods.map(WalletCard.of),
]);

/// O cartão que espreita atrás do da frente; `null` quando só há um.
WalletCard? walletBackCard(List<WalletCard> cards, WalletCard front) {
  if (cards.length < 2) return null;
  return cards[(cards.indexOf(front) + 1) % cards.length];
}

/// Como se sai desta inscrição.
enum WalletExit {
  /// Nada a cancelar daqui.
  none,

  /// Ninguém pagou: cancela na hora.
  cancel,

  /// Alguém pagou: quem decide é o organizador.
  request,

  /// O pedido já está com o organizador.
  pending,
}

WalletExit walletExit({
  required bool hasRegistration,
  required bool isCancellable,
  required bool hasPendingRequest,
}) {
  if (!hasRegistration) return WalletExit.none;
  if (hasPendingRequest) return WalletExit.pending;
  return isCancellable ? WalletExit.cancel : WalletExit.request;
}
