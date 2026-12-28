import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Faixa vermelha: o que o servidor disse e, embaixo, de qual aula se trata.
class TrialErrorBand extends StatelessWidget {
  const TrialErrorBand({
    super.key,
    required this.message,
    this.detail = '',
    this.onRetry,
    this.retrying = false,
  });

  final String message;

  /// "Qui 31 · 20:00 · Vôlei Avançado".
  final String detail;

  /// "Tentar de novo", quando o que falta é a lista de horários.
  final VoidCallback? onRetry;
  final bool retrying;

  /// O que o botão soma à altura da faixa.
  static const double retryHeight = PalcoLook.minTarget + _retryGap;
  static const double _retryGap = 10;
  static const double _retryRadius = 14;

  static const double _minHeight = 64;
  static const double _maxText = 1.6;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final retry = onRetry;
    return TrialEnter(
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: TrialSheetLook.dangerFill(colors),
          borderRadius: BorderRadius.circular(TrialSheetLook.tileRadius),
          border: Border.all(color: TrialSheetLook.dangerEdge(colors)),
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxText,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _reason(colors),
              if (retry != null) ...[
                const SizedBox(height: _retryGap),
                _retry(colors, retry),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _reason(AppThemeColors colors) => Semantics(
        container: true,
        liveRegion: true,
        label: [message, detail].where((s) => s.isNotEmpty).join(' '),
        excludeSemantics: true,
        child: Row(
          children: [
            PalcoIcon(
              PalcoGlyph.alert,
              size: 24,
              stroke: 2.2,
              color: TrialSheetLook.danger(colors),
            ),
            const SizedBox(width: 12),
            Expanded(child: _texts(colors)),
          ],
        ),
      );

  Widget _retry(AppThemeColors colors, VoidCallback onTap) {
    final label = retrying ? 'Carregando' : 'Tentar de novo';
    final face = Container(
      constraints: const BoxConstraints(minHeight: PalcoLook.minTarget),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(_retryRadius),
      ),
      child: Text(
        label,
        style: SumulaType.sora(
          14,
          line: 20,
          weight: FontWeight.w700,
          spacing: -0.3,
          color: colors.onSurface,
        ),
      ),
    );
    return KeyedSubtree(
      key: const Key('class-trial-failure-retry'),
      child: retrying
          ? Semantics(
              container: true,
              button: true,
              enabled: false,
              liveRegion: true,
              label: label,
              excludeSemantics: true,
              child: Opacity(
                opacity: TrialSheetLook.lockedOpacity,
                child: face,
              ),
            )
          : SumulaPressable(
              label: label,
              radius: _retryRadius,
              onTap: onTap,
              child: face,
            ),
    );
  }

  Widget _texts(AppThemeColors colors) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: SumulaType.sora(
              14,
              line: 20,
              weight: FontWeight.w700,
              spacing: -0.3,
              color: colors.onSurface,
            ),
          ),
          if (detail.isNotEmpty)
            Text(
              detail,
              style: SumulaType.sora(
                12,
                line: 18,
                color: TrialSheetLook.dangerSoft(colors),
              ),
            ),
        ],
      );
}
