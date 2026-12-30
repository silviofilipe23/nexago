import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';

/// O valor grande do cartão: "R$" pequeno no alto e o número.
///
/// Não acompanha a fonte do aparelho: já é o maior texto da tela, e o espaço
/// dele cede para o que está em volta crescer.
class WalletValue extends StatelessWidget {
  const WalletValue(
    this.amount, {
    super.key,
    required this.size,
    required this.color,
    this.symbolSize = 26,
  });

  /// "R$ 90,00" ou "Grátis".
  final String amount;
  final double size;
  final double symbolSize;
  final Color color;

  static const String _symbol = r'R$';
  static const double lineRatio = 1.12;
  static const double _probe = 100;

  static double heightFor(double size) => (size * lineRatio).roundToDouble();

  @override
  Widget build(BuildContext context) {
    final number = amount.startsWith(_symbol)
        ? amount.substring(_symbol.length).trim()
        : null;
    final scaler = TextScaler.linear(_probe / ClassTicketText.size(_probe));
    return Semantics(
      label: amount,
      excludeSemantics: true,
      child: SizedBox(
        height: heightFor(size),
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (number != null)
                Padding(
                  padding: EdgeInsets.only(top: size * 0.17, right: 7),
                  child: Text(
                    _symbol,
                    textScaler: scaler,
                    style: SpotText.sora(
                      symbolSize,
                      weight: FontWeight.w800,
                      color: color,
                      spacing: -1,
                      line: symbolSize * 1.2,
                    ),
                  ),
                ),
              Text(
                number ?? amount,
                maxLines: 1,
                textScaler: scaler,
                style: SpotText.sora(
                  size,
                  weight: FontWeight.w800,
                  color: color,
                  spacing: -0.062 * size,
                  line: heightFor(size),
                ).copyWith(fontFeatures: WalletLook.figures),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
