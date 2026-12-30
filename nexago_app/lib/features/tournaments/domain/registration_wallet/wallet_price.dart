import '../../../../core/formatting/app_currency_format.dart';
import '../../../cashback/domain/cashback_rules.dart' show reaisToCents;
import '../registration_payment_method.dart';

/// De que é uma linha embaixo do valor.
enum WalletLineKind { code, perk, cashback, serviceFee, cardFee, note }

/// Uma linha embaixo do valor. Pode somar duas parcelas da conta.
class WalletLine {
  const WalletLine(this.kinds, this.text);

  final Set<WalletLineKind> kinds;
  final String text;
}

/// A conta de um meio, em centavos.
///
/// Antes da cobrança é prévia, montada com as funções de sempre; depois, é o
/// que o servidor devolveu ([WalletPrice.charged]).
class WalletPrice {
  const WalletPrice({
    required this.priceCents,
    required this.totalCents,
    this.serviceFeeCents = 0,
    this.codeDiscountCents = 0,
    this.perkDiscountCents = 0,
    this.cashbackCents = 0,
    this.cardFeeCents = 0,
  });

  /// Tudo aqui é do servidor: nada é recalculado depois da cobrança.
  factory WalletPrice.charged({
    required double priceReais,
    required double chargedReais,
    double serviceFeeReais = 0,
    double codeDiscountReais = 0,
    double perkDiscountReais = 0,
    double cashbackReais = 0,
    double cardFeeReais = 0,
  }) => WalletPrice(
    priceCents: reaisToCents(priceReais),
    totalCents: reaisToCents(chargedReais),
    serviceFeeCents: reaisToCents(serviceFeeReais),
    codeDiscountCents: reaisToCents(codeDiscountReais),
    perkDiscountCents: reaisToCents(perkDiscountReais),
    cashbackCents: reaisToCents(cashbackReais),
    cardFeeCents: reaisToCents(cardFeeReais),
  );

  final int priceCents;
  final int serviceFeeCents;
  final int codeDiscountCents;
  final int perkDiscountCents;
  final int cashbackCents;
  final int cardFeeCents;

  /// O que sai da conta de quem paga.
  final int totalCents;

  /// O que o Pix cobra.
  int get baseCents => totalCents - cardFeeCents;

  String get total => formatBRLFromCents(totalCents);
}

/// A conta por extenso, do jeito mais curto que ainda fecha.
List<WalletLine> walletPriceLines(
  WalletPrice price, {
  required RegistrationPaymentMethod method,
}) {
  final cuts = <(WalletLineKind, String)>[
    if (price.codeDiscountCents > 0)
      (
        WalletLineKind.code,
        '− ${formatBRLFromCents(price.codeDiscountCents)} do código',
      ),
    if (price.perkDiscountCents > 0)
      (
        WalletLineKind.perk,
        '− ${formatBRLFromCents(price.perkDiscountCents)} de embaixador',
      ),
    if (price.cashbackCents > 0)
      (
        WalletLineKind.cashback,
        '− ${formatBRLFromCents(price.cashbackCents)} de cashback',
      ),
  ];
  final hasCardFee =
      method == RegistrationPaymentMethod.card && price.cardFeeCents > 0;
  final fee = formatBRLFromCents(price.cardFeeCents);

  // Com dois descontos a taxa entra na última linha deles, para a conta caber.
  final isFeeInline = hasCardFee && cuts.length > 1;
  final lines = <WalletLine>[
    for (final (i, (kind, text)) in cuts.indexed)
      WalletLine(
        {kind, if (isFeeInline && i == cuts.length - 1) WalletLineKind.cardFee},
        [
          if (i == 0) formatBRLFromCents(price.priceCents),
          text,
          if (isFeeInline && i == cuts.length - 1) '+ $fee de taxas',
        ].join(' '),
      ),
    if (price.serviceFeeCents > 0)
      WalletLine(
        const {WalletLineKind.serviceFee},
        'Inclui ${formatBRLFromCents(price.serviceFeeCents)} de taxa de '
        'serviço',
      ),
  ];
  if (!hasCardFee || isFeeInline) return List.unmodifiable(lines);
  return List.unmodifiable([
    ...lines,
    WalletLine(
      const {WalletLineKind.cardFee},
      lines.isEmpty
          ? '${formatBRLFromCents(price.baseCents)} + $fee de taxas do cartão'
          : '+ $fee de taxas do cartão',
    ),
  ]);
}

/// Embaixo do valor do cartão que está atrás: a diferença entre os dois meios.
String? walletBackSummary(
  RegistrationPaymentMethod method, {
  required int cardFeeCents,
}) {
  if (cardFeeCents <= 0) return null;
  final fee = formatBRLFromCents(cardFeeCents);
  return switch (method) {
    RegistrationPaymentMethod.pix => '$fee a menos',
    RegistrationPaymentMethod.card => '$fee de taxas',
  };
}
