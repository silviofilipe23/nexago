import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';

/// O ranking não carregou: o que houve e tentar de novo. Desenhado aqui, e não
/// com o `AppErrorView`, porque o botão dele é laranja e nesta tela o laranja é
/// só da ação do polegar.
class RankingSectionMessage extends StatelessWidget {
  const RankingSectionMessage({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.topInset,
    required this.bottomInset,
  });

  static const double _buttonHeight = 48;
  static const double _maxTextScale = 1.3;

  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final double topInset;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Padding(
        padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
        child: Center(
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(RankingMetrics.gutter),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: RankingMetrics.maxContentWidth,
              ),
              child: Column(
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: RankingPalette.ink,
                      height: 22 / 16,
                    ),
                  ),
                  const SizedBox(height: RankingMetrics.gutter),
                  _button(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button() => FilledButton(
    onPressed: onAction,
    style: FilledButton.styleFrom(
      backgroundColor: RankingPalette.contrast,
      foregroundColor: RankingPalette.onContrast,
      minimumSize: const Size(0, _buttonHeight),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      shape: const StadiumBorder(),
    ),
    child: Text(
      actionLabel,
      style: AppTypography.soraRegular(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: RankingPalette.onContrast,
      ),
    ),
  );
}
