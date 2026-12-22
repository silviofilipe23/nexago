import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';

const double _minHeight = 64;
const double _ringSize = 40;
const double _ringStroke = 4;

/// Linha "Complete seu perfil": progresso, o que falta e o XP a ganhar.
class AthleteProfileCompleteRow extends StatelessWidget {
  const AthleteProfileCompleteRow({
    super.key,
    required this.stepsDone,
    required this.stepsTotal,
    required this.xpBonus,
    required this.onTap,
  });

  final int stepsDone;
  final int stepsTotal;
  final int xpBonus;
  final VoidCallback onTap;

  /// Nulo quando não falta nada: "Faltam 0 passos" não diz nada.
  String? get _subtitle {
    final missing = math.max(0, stepsTotal - stepsDone);
    if (missing == 0) return null;
    final steps = missing == 1 ? 'Falta 1 passo' : 'Faltam $missing passos';
    return xpBonus > 0 ? '$steps · ganhe +$xpBonus XP' : steps;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    return Semantics(
      button: true,
      child: NexaCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        // Opaca, para o contraste do texto não depender do que está atrás.
        color: Color.alphaBlend(
          AppColors.brand.withValues(alpha: 0.10),
          colors.surfaceCard,
        ),
        side: BorderSide(
          color: AppColors.brand.withValues(alpha: colors.isDark ? 0.30 : 0.45),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minHeight - 24),
          child: Row(
            children: [
              _ProgressRing(done: stepsDone, total: stepsTotal),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _texts(colors)),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: colors.brandText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(AppThemeColors colors) {
    final subtitle = _subtitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Complete seu perfil',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              height: 16 / 12,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final progress = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);

    return Semantics(
      label: '$done de $total passos',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: _ringSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // O traço é centrado na borda da caixa: raio 16 dentro dos 40.
            SizedBox.square(
              dimension: _ringSize - _ringStroke * 2,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: _ringStroke,
                strokeCap: StrokeCap.round,
                color: AppColors.brand,
                backgroundColor: colors.onSurfaceMuted.withValues(alpha: 0.20),
              ),
            ),
            SizedBox(
              width: _ringSize - _ringStroke * 4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$done/$total',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
