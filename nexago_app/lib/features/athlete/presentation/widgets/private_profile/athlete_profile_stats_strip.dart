import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';

import '../../../domain/athlete_profile_stats_logic.dart';
import '../../../domain/athlete_profile_stats_providers.dart';

const double _verticalPadding = 18;
const double _numberSize = 28;
const double _numberLineHeight = 30;
const double _labelSize = 10;
const double _labelLineHeight = 13;
const double _numberLabelGap = 6;

/// Faixa de números do perfil: JOGOS, VITÓRIAS, SEQUÊNCIA e RANKING.
class AthleteProfileStatsStrip extends ConsumerWidget {
  const AthleteProfileStatsStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(athleteProfileStatsProvider)
        .when(
          loading: () => const _Strip(stats: null),
          error: (_, __) => const _Strip(stats: AthleteProfileStats.empty),
          data: (stats) => _Strip(stats: stats),
        );
  }
}

/// [stats] nulo = carregando: só os números viram esqueleto, sem pulo.
class _Strip extends StatelessWidget {
  const _Strip({required this.stats});

  final AthleteProfileStats? stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final stats = this.stats;
    final line = AppBorders.baseSide(colors);
    final hasStreak = (stats?.streak ?? 0) > 0;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: line, bottom: line),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _verticalPadding),
        child: Row(
          children: [
            _StatColumn(
              value: stats?.games.toString(),
              label: 'JOGOS',
              semanticLabel: _count(stats?.games, 'jogo', 'jogos'),
            ),
            _StatColumn(
              value: stats?.wins.toString(),
              label: 'VITÓRIAS',
              semanticLabel: _count(stats?.wins, 'vitória', 'vitórias'),
              divider: line,
            ),
            _StatColumn(
              value: stats?.streak.toString(),
              label: 'SEQUÊNCIA',
              semanticLabel: 'Sequência de ${stats?.streak}',
              divider: line,
              color: hasStreak ? colors.brandText : null,
            ),
            _StatColumn(
              value: stats?.rankingLabel,
              label: 'RANKING',
              semanticLabel: _ranking(stats?.rankingLabel),
              divider: line,
            ),
          ],
        ),
      ),
    );
  }

  static String _count(int? value, String singular, String plural) =>
      '$value ${value == 1 ? singular : plural}';

  static String _ranking(String? label) =>
      label == AthleteProfileStats.empty.rankingLabel
      ? 'Sem posição no ranking'
      : 'Ranking $label';
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.value,
    required this.label,
    required this.semanticLabel,
    this.divider = BorderSide.none,
    this.color,
  });

  final String? value;
  final String label;
  final String semanticLabel;
  final BorderSide divider;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final scaler = MediaQuery.textScalerOf(context);
    final numberHeight = _lineHeight(scaler, _numberSize, _numberLineHeight);
    final labelHeight = _lineHeight(scaler, _labelSize, _labelLineHeight);
    final value = this.value;

    return Expanded(
      child: Semantics(
        container: true,
        label: value == null ? 'Carregando $label' : semanticLabel,
        excludeSemantics: true,
        child: Container(
          decoration: BoxDecoration(border: Border(left: divider)),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            children: [
              // Altura fixa: número encolhido pelo FittedBox não desalinha.
              SizedBox(
                height: numberHeight,
                child: Center(
                  child: value == null
                      ? const NexaSkeleton(width: 36, height: 22)
                      : _number(value, color ?? colors.onSurface),
                ),
              ),
              const SizedBox(height: _numberLabelGap),
              SizedBox(
                height: labelHeight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: _labelSize,
                      letterSpacing: 0.8,
                      height: _labelLineHeight / _labelSize,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Escala a fonte, não a altura: a escala do app não é linear (até 11 fica
  /// intacta, acima encolhe). Para cima porque o parágrafo ocupa pixel inteiro.
  static double _lineHeight(TextScaler scaler, double size, double height) =>
      (scaler.scale(size) * height / size).ceilToDouble();

  Widget _number(String value, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      value,
      maxLines: 1,
      style: AppTypography.mono(
        fontSize: _numberSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: _numberLineHeight / _numberSize,
        color: color,
      ),
    ),
  );
}
