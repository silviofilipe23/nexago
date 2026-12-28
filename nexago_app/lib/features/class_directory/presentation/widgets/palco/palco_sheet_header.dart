import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import 'palco_glyph.dart';
import 'palco_look.dart';
import 'palco_text.dart';

/// Cabeçalho da folha: as vagas abertas à esquerda e o menor preço à direita.
///
/// O título e o preço param em [PalcoLook.maxFixedTextScale], para a régua e as
/// turmas seguirem à vista com fonte grande; o subtítulo e "A PARTIR DE"
/// acompanham a fonte do sistema.
class PalcoSheetHeader extends StatelessWidget {
  const PalcoSheetHeader({
    super.key,
    required this.summary,
    required this.priceFrom,
    required this.tone,
    this.onSeePlans,
  });

  final PalcoSummary summary;

  /// `null`: sem o bloco "A PARTIR DE".
  final ({String price, String unit})? priceFrom;
  final ClassOriginTone tone;
  final VoidCallback? onSeePlans;

  static const double _height = 48;
  static const double _gap = 12;

  /// Quanto do subtítulo cabe em duas linhas, com folga para a quebra.
  static const double _twoLines = 1.7;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final title = TextSpan(
      text: summary.title,
      style: SumulaType.sora(
        19,
        line: 24,
        weight: FontWeight.w800,
        spacing: -0.6,
        color: colors.onSurface,
      ),
    );
    final subtitle = TextSpan(
      text: summary.subtitle,
      style: SumulaType.sora(12, line: 18, color: PalcoLook.quiet(colors)),
    );
    final left = _Summary(
      title: title,
      subtitle: subtitle,
      dot: summary.subtitleIsLevel ? tone.base : null,
    );
    final price = priceFrom;
    if (price == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: left,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final right = _PriceFrom(price: price, onTap: onSeePlans);
        final room = constraints.maxWidth - _gap - right.widthIn(context);
        final fits = palcoTextWidth(title, _bigScaler(context)) <= room &&
            sumulaTextWidth(context, subtitle) <=
                (room - _Summary.dotRoom) * _twoLines;
        if (fits) {
          return Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: _gap),
              right,
            ],
          );
        }
        // Fonte grande ou tela estreita: o preço desce.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            left,
            const SizedBox(height: 4),
            _PriceFrom(price: price, onTap: onSeePlans, atEnd: false),
          ],
        );
      },
    );
  }
}

/// Escala do título e do preço, já com o teto.
TextScaler _bigScaler(BuildContext context) => MediaQuery.textScalerOf(context)
    .clamp(maxScaleFactor: PalcoLook.maxFixedTextScale);

class _Summary extends StatelessWidget {
  const _Summary({
    required this.title,
    required this.subtitle,
    required this.dot,
  });

  final TextSpan title;
  final TextSpan subtitle;

  /// Ponto na cor da origem, quando o subtítulo fala do nível.
  final Color? dot;

  static const double _dotSize = 6;
  static const double _dotGap = 6;
  static const double dotRoom = _dotSize + _dotGap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
              header: true,
              child: Text.rich(title, textScaler: _bigScaler(context))),
          if (subtitle.text!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Stack(
              children: [
                Padding(
                  padding: EdgeInsets.only(left: dot == null ? 0 : dotRoom),
                  child: Text.rich(subtitle),
                ),
                if (dot != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    height: _firstLine(context),
                    child: Center(
                      child: Container(
                        width: _dotSize,
                        height: _dotSize,
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      );

  double _firstLine(BuildContext context) {
    final style = subtitle.style!;
    return MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        style.height!;
  }
}

/// "A PARTIR DE" e "R$ 180/mês ›"; tocar leva aos planos.
class _PriceFrom extends StatelessWidget {
  const _PriceFrom({required this.price, this.onTap, this.atEnd = true});

  final ({String price, String unit}) price;
  final VoidCallback? onTap;
  final bool atEnd;

  static const double _chevron = 14;
  static const double _chevronGap = 3;

  /// O vão do próprio ícone: a ponta da seta encosta na margem.
  static const double _chevronBleed = 3;

  TextSpan _cost(AppThemeColors colors) => TextSpan(
        children: [
          TextSpan(
            text: price.price,
            style: SumulaType.sora(
              18,
              line: 24,
              weight: FontWeight.w800,
              spacing: -0.6,
              color: colors.onSurface,
            ),
          ),
          TextSpan(
            text: price.unit,
            style: SumulaType.sora(
              12,
              line: 24,
              spacing: -0.2,
              color: PalcoLook.quiet(colors),
            ),
          ),
        ],
      );

  TextSpan _kicker(AppThemeColors colors) => TextSpan(
        text: 'A PARTIR DE',
        style: SumulaType.mono(
          10,
          line: 16,
          spacing: 0.3,
          color: PalcoLook.quiet(colors),
        ),
      );

  double widthIn(BuildContext context) {
    final colors = context.themeColors;
    final cost = palcoTextWidth(_cost(colors), _bigScaler(context)) +
        (onTap == null ? 0 : _chevronGap + _chevron - _chevronBleed);
    return math.max(cost, sumulaTextWidth(context, _kicker(colors)));
  }

  @override
  Widget build(BuildContext context) {
    final label = 'Planos a partir de ${price.price}${price.unit}';
    final body = _body(context);
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: body,
      );
    }
    return SumulaPressable(
      key: const Key('class-provider-plans-link'),
      label: '$label. Ver planos',
      radius: 12,
      onTap: tap,
      child: body,
    );
  }

  Widget _body(BuildContext context) {
    final colors = context.themeColors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: PalcoSheetHeader._height),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment:
            atEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text.rich(_kicker(colors)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                  child: Text.rich(_cost(colors),
                      textScaler: _bigScaler(context))),
              if (onTap != null) ...[
                const SizedBox(width: _chevronGap),
                SizedBox(
                  width: _chevron - _chevronBleed,
                  height: _chevron + 1,
                  child: OverflowBox(
                    alignment: Alignment.bottomLeft,
                    maxWidth: _chevron,
                    child: PalcoIcon(
                      PalcoGlyph.chevron,
                      size: _chevron,
                      stroke: 2.6,
                      color: PalcoLook.quiet(colors),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
