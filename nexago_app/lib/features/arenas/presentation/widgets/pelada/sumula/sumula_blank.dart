import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../dashed_rrect_painter.dart';
import 'sumula_look.dart';
import 'sumula_pressable.dart';

/// Lista vazia: a súmula em branco, esperando a primeira pelada.
class SumulaBlank extends StatelessWidget {
  const SumulaBlank({super.key, required this.self, this.onReserve});

  /// Vazio do próprio atleta; `false` é o histórico de outro.
  final bool self;

  /// "Reservar horário"; `null` esconde.
  final VoidCallback? onReserve;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final stacked = SumulaScale.of(context).stacked;
    final title = Text(
      'Nenhuma pelada confirmada ainda',
      key: self ? null : const Key('peladas-empty'),
      style: SumulaType.sora(
        21,
        line: 26,
        weight: FontWeight.w800,
        spacing: -0.7,
        color: colors.onSurface,
      ),
    );
    final medal = _Dashed(
      radius: 42,
      child: SizedBox.square(
        dimension: 84,
        child: Icon(
          Icons.sports_volleyball_outlined,
          size: 42,
          color: colors.brandText,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          foregroundPainter: SumulaEdge.of(colors),
          child: Container(
            decoration: BoxDecoration(
              color: SumulaLook.card(colors),
              borderRadius: BorderRadius.circular(SumulaLook.cardRadius),
            ),
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            medal,
                            const SizedBox(height: 14),
                            title,
                          ],
                        )
                      : Row(
                          children: [
                            medal,
                            const SizedBox(width: 16),
                            Expanded(child: title),
                          ],
                        ),
                ),
                if (self)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                    child: Text(
                      'Seus jogos avulsos aparecem aqui depois que você lança '
                      'o placar de uma reserva',
                      key: const Key('peladas-empty'),
                      style: SumulaType.sora(
                        15,
                        line: 22,
                        color: colors.isDark
                            ? const Color(0xFFC4C4CC)
                            : SumulaLook.mid(colors),
                      ),
                    ),
                  ),
                const SizedBox(height: 26),
                ExcludeSemantics(child: _Sheet(self: self)),
              ],
            ),
          ),
        ),
        if (onReserve case final onReserve?) ...[
          const SizedBox(height: 16),
          SumulaPressable(
            key: const Key('peladas-empty-reserve'),
            label: 'Reservar horário',
            radius: 28,
            onTap: onReserve,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Text(
                'Reservar horário',
                textAlign: TextAlign.center,
                style: SumulaType.sora(
                  16,
                  line: 22,
                  weight: FontWeight.w800,
                  spacing: -0.3,
                  color: SumulaLook.onBrand,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A classificação e os jogos por preencher.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.self});

  final bool self;

  static const List<double> _names = [116, 96, 84, 104];
  static const int _games = 7;

  static Color _rowColor(AppThemeColors colors, int row) {
    final card = SumulaLook.card(colors);
    return row == 0
        ? Color.alphaBlend(SumulaLook.fill(colors, 0.07), card)
        : card;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final soft = SumulaLook.soft(colors);
    Widget header(String text) => Padding(
          padding: const EdgeInsets.only(left: 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                style: SumulaType.sora(
                  14,
                  line: 20,
                  weight: FontWeight.w700,
                  spacing: -0.2,
                  color: soft,
                ),
              ),
            ),
          ),
        );
    Widget bar(double width) => Container(
          width: width,
          height: 8,
          decoration: BoxDecoration(
            color: SumulaLook.fill(colors, 0.13),
            borderRadius: BorderRadius.circular(4),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header('Classificação'),
        const SizedBox(height: 4),
        for (final (i, width) in _names.indexed)
          Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: _rowColor(colors, i),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 30),
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.center,
                    style: SumulaType.mono(
                      15,
                      line: 20,
                      weight: FontWeight.w800,
                      color: soft,
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  height: 32,
                  child: Stack(
                    children: [
                      Positioned(
                          left: 0,
                          child: _BlankFace(fill: _rowColor(colors, i))),
                      Positioned(
                          left: 24,
                          child: _BlankFace(fill: _rowColor(colors, i))),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: i == 0 && self
                      ? Text(
                          'Você e sua dupla',
                          style: SumulaType.sora(
                            15,
                            line: 20,
                            weight: FontWeight.w700,
                            spacing: -0.3,
                            color: colors.onSurface,
                          ),
                        )
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: bar(width),
                        ),
                ),
                const SizedBox(width: 8),
                bar(52),
              ],
            ),
          ),
        const SizedBox(height: 10),
        header(self ? 'Seus jogos' : 'Jogos'),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 1; i <= _games; i++) ...[
              if (i > 1) const SizedBox(width: 4),
              Expanded(
                child: _Dashed(
                  radius: 14,
                  child: SizedBox(
                    height: 96,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 9),
                      // Num bloco de largura fixa, a etiqueta não cresce.
                      child: MediaQuery.withNoTextScaling(
                        child: Text(
                          'J$i',
                          textAlign: TextAlign.center,
                          style: SumulaType.mono(
                            11,
                            line: 14,
                            weight: FontWeight.w600,
                            color: soft,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _BlankFace extends StatelessWidget {
  const _BlankFace({required this.fill});

  /// A cor da linha, para o segundo rosto encobrir o primeiro.
  final Color fill;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
        child: const _Dashed(radius: 16, child: SizedBox.square(dimension: 32)),
      );
}

class _Dashed extends StatelessWidget {
  const _Dashed({required this.radius, required this.child});

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: DashedRRectPainter(
          color: SumulaLook.dashes(context.themeColors),
          radius: radius,
          strokeWidth: 1.5,
        ),
        child: child,
      );
}
