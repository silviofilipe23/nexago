import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'spotlight_filter_chips.dart';

/// "120", "89,90": número do degrau, sem o símbolo da moeda.
String spotlightPriceNumber(double price) {
  final isWhole = price == price.roundToDouble();
  return isWhole
      ? price.toStringAsFixed(0)
      : price.toStringAsFixed(2).replaceFirst('.', ',');
}

/// Controle "Preço até": pontos ligados por uma linha, com "Todos" no fim.
/// Cada degrau é um botão; arrastar por cima também escolhe.
class SpotlightFilterPriceSteps extends StatelessWidget {
  const SpotlightFilterPriceSteps({
    super.key,
    required this.stops,
    required this.selected,
    required this.onChanged,
  });

  /// Degraus crescentes, sem o "Todos".
  final List<double> stops;

  /// Teto atual; nulo = "Todos".
  final double? selected;
  final ValueChanged<double?> onChanged;

  static const double _trackHeight = 4;
  static const double _dotArea = 28;
  static const double _topPadding = 8;

  @override
  Widget build(BuildContext context) {
    final options = <double?>[...stops, null];
    final current = options.indexOf(selected);
    final colors = context.themeColors;
    final activeColor = selected == null ? colors.onSurface : AppColors.brand;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        4,
        AppSpacing.screenH,
        0,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = constraints.maxWidth / options.length;
          return GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragUpdate: (details) =>
                _pickAt(details.localPosition.dx, slot, options),
            child: Stack(
              children: [
                Positioned(
                  left: slot / 2,
                  right: slot / 2,
                  top: _topPadding + (_dotArea - _trackHeight) / 2,
                  child: _Track(
                    fill: current / (options.length - 1),
                    color: activeColor,
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < options.length; i++)
                      Expanded(
                        child: _PriceStop(
                          price: options[i],
                          isCurrent: i == current,
                          dotColor: i <= current
                              ? activeColor
                              : Color.alphaBlend(
                                  colors.onSurface.withValues(alpha: 0.42),
                                  colors.surfaceSheet,
                                ),
                          onTap: () => _pick(options[i]),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _pickAt(double dx, double slot, List<double?> options) {
    final index = (dx / slot).floor().clamp(0, options.length - 1);
    _pick(options[index]);
  }

  void _pick(double? price) {
    if (price == selected) return;
    HapticFeedback.selectionClick();
    onChanged(price);
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.fill, required this.color});

  final double fill;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: SpotlightFilterPriceSteps._trackHeight,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        color: context.themeColors.onSurface.withValues(alpha: 0.14),
      ),
      child: AnimatedFractionallySizedBox(
        duration: spotlightFilterMotion(context),
        curve: Curves.easeOut,
        alignment: Alignment.centerLeft,
        widthFactor: fill.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadii.pillAll,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _PriceStop extends StatelessWidget {
  const _PriceStop({
    required this.price,
    required this.isCurrent,
    required this.dotColor,
    required this.onTap,
  });

  static const double _currentSize = 24;
  static const double _restSize = 10;
  static const double _ring = 4;

  final double? price;
  final bool isCurrent;
  final Color dotColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final value = price;
    final number = value == null ? null : spotlightPriceNumber(value);
    final size = (isCurrent ? _currentSize : _restSize) + _ring * 2;

    return Semantics(
      button: true,
      selected: isCurrent,
      inMutuallyExclusiveGroup: true,
      label: number == null ? 'Qualquer preço' : 'Até R\$ $number',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(
            top: SpotlightFilterPriceSteps._topPadding,
            bottom: 4,
          ),
          child: Column(
            children: [
              SizedBox(
                height: SpotlightFilterPriceSteps._dotArea,
                child: OverflowBox(
                  maxHeight: _currentSize + _ring * 2,
                  // O anel na cor da folha separa o ponto da linha.
                  child: AnimatedContainer(
                    duration: spotlightFilterMotion(context),
                    curve: Curves.easeOut,
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dotColor,
                      border: Border.all(
                        color: colors.surfaceSheet,
                        width: _ring,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  number ?? 'Todos',
                  maxLines: 1,
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 16 / 12,
                    color: isCurrent
                        ? colors.onSurface
                        : spotlightFilterMuted(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
