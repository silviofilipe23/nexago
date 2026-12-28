import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import 'palco_look.dart';
import 'palco_text.dart';

/// Planos num carrossel que sangra até a borda, com o destacado maior, e a
/// nota de cobrança embaixo. A nota entra 4 além de [padding].
class PalcoPlans extends StatelessWidget {
  const PalcoPlans({
    super.key,
    required this.plans,
    required this.note,
    required this.tone,
    this.padding = EdgeInsets.zero,
  });

  final List<DirectoryPlan> plans;
  final String note;
  final ClassOriginTone tone;
  final EdgeInsets padding;

  static const double _noteInset = PalcoLook.textInset - PalcoLook.gutter;

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Planos',
          child: _Carousel(plans: plans, tone: tone, padding: padding),
        ),
        if (note.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left + _noteInset,
              8,
              padding.right + _noteInset,
              0,
            ),
            child: Text(
              note,
              style: SumulaType.sora(
                12,
                line: 18,
                color: PalcoLook.soft(context.themeColors),
              ),
            ),
          ),
      ],
    );
  }
}

class _Carousel extends StatelessWidget {
  const _Carousel({
    required this.plans,
    required this.tone,
    required this.padding,
  });

  final List<DirectoryPlan> plans;
  final ClassOriginTone tone;
  final EdgeInsets padding;

  static const double _gap = 8;

  /// Quanto o destacado passa dos outros em cima e embaixo.
  static const double _lift = 8;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final view = constraints.maxWidth;
          final room = view - padding.horizontal;
          final scaler = MediaQuery.textScalerOf(context);
          final faces = [
            for (final p in plans) _PlanFace(p, context.themeColors, tone),
          ];
          // Um plano só ocupa a linha.
          final widths = [
            for (final f in faces)
              faces.length == 1 ? room : f.widthIn(room, scaler),
          ];

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.only(left: padding.left, right: padding.right),
            physics: _SnapPhysics(_stops(widths, view)),
            // Todos com a altura do mais alto, menos a sobra do destacado.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, face) in faces.indexed) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: face.plan.featured ? 0 : _lift,
                      ),
                      child: SizedBox(
                        width: widths[i],
                        child: _PlanCard(face: face, tone: tone),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );

  /// Onde a rolagem para: o primeiro na margem, o destacado no meio e os
  /// outros encostados na direita.
  List<double> _stops(List<double> widths, double view) {
    final stops = <double>[0];
    var left = padding.left;
    for (final (i, width) in widths.indexed) {
      if (i > 0) {
        stops.add(
          plans[i].featured
              ? left + width / 2 - view / 2
              : left + width + padding.right - view,
        );
      }
      left += width + _gap;
    }
    return stops;
  }
}

/// Leva o fim do arrasto até uma das [stops].
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics(this.stops, {super.parent});

  final List<double> stops;

  /// Quanto do impulso conta para escolher a parada, em segundos.
  static const double _throw = 0.18;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(stops, parent: buildParent(ancestor));

  /// Sem isto a rolagem guarda as paradas do primeiro layout quando a largura,
  /// a fonte ou a lista de planos muda.
  @override
  bool shouldUpdate(_SnapPhysics old) =>
      super.shouldUpdate(old) || !listEquals(stops, old.stops);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange || position.maxScrollExtent <= 0) {
      return super.createBallisticSimulation(position, velocity);
    }
    final aim = position.pixels + velocity * _throw;
    final target = stops
        .map((s) => s.clamp(0.0, position.maxScrollExtent))
        .reduce((a, b) => (a - aim).abs() <= (b - aim).abs() ? a : b);
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

/// Textos e tamanhos de um plano, para medir antes de desenhar.
class _PlanFace {
  _PlanFace(this.plan, AppThemeColors colors, ClassOriginTone tone)
      : detail = palcoPlanDetail(plan),
        nameStyle = SumulaType.sora(
          13.5,
          line: 20,
          weight: FontWeight.w700,
          spacing: -0.3,
          color: plan.featured ? _featuredInk(colors, tone) : colors.onSurface,
        ),
        detailStyle = SumulaType.sora(
          12,
          line: 18,
          // Sobre a cor da origem o tom mais fraco não chega a 4,5:1.
          color: plan.featured
              ? PalcoLook.support(colors)
              : PalcoLook.quiet(colors),
        ),
        price = TextSpan(
          children: [
            TextSpan(
              text: directoryPrice(plan.priceReais),
              style: SumulaType.sora(
                plan.featured ? 28 : 23,
                line: 32,
                weight: FontWeight.w800,
                spacing: -1,
                color: colors.onSurface,
              ),
            ),
            TextSpan(
              text: plan.unit,
              style: SumulaType.sora(
                12.5,
                line: 32,
                spacing: -0.2,
                color: PalcoLook.support(colors),
              ),
            ),
          ],
        );

  final DirectoryPlan plan;
  final String detail;
  final TextStyle nameStyle;
  final TextStyle detailStyle;
  final TextSpan price;

  static const double side = 16;
  static const double _width = 138;
  static const double _featuredWidth = 164;

  /// Nome ou detalhe mais comprido que isto quebra em duas linhas.
  static const double _maxText = 176;

  static Color _featuredInk(AppThemeColors colors, ClassOriginTone tone) =>
      colors.isDark ? Color.lerp(tone.ink, AppColors.white, 0.45)! : tone.ink;

  static TextScaler priceScaler(TextScaler scaler) =>
      scaler.clamp(maxScaleFactor: PalcoLook.maxFixedTextScale);

  double widthIn(double room, TextScaler scaler) {
    double text(String s, TextStyle style) => math.min(
          palcoTextWidth(TextSpan(text: s, style: style), scaler),
          _maxText,
        );
    final needed = [
      palcoTextWidth(price, priceScaler(scaler)),
      text(plan.name, nameStyle),
      text(detail, detailStyle),
    ].reduce(math.max);
    final least = plan.featured ? _featuredWidth : _width;
    return math.min(math.max(least, needed + 2 * side), room);
  }

  String get semanticLabel => [
        '${plan.name}${plan.featured ? ', em destaque' : ''}',
        '${directoryPrice(plan.priceReais)}${plan.unit}',
        if (detail.isNotEmpty) detail,
      ].join('. ');
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.face, required this.tone});

  final _PlanFace face;
  final ClassOriginTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final featured = face.plan.featured;
    final top = featured ? 25.0 : 17.0;
    return Semantics(
      container: true,
      label: face.semanticLabel,
      excludeSemantics: true,
      child: CustomPaint(
        foregroundPainter:
            featured ? _featuredEdge(colors) : PalcoLook.edge(colors),
        child: Container(
          padding: EdgeInsets.fromLTRB(_PlanFace.side, top, _PlanFace.side, 13),
          decoration: featured ? _featuredGround(colors) : _ground(colors),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                face.plan.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: face.nameStyle,
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  face.price,
                  maxLines: 1,
                  textScaler:
                      _PlanFace.priceScaler(MediaQuery.textScalerOf(context)),
                ),
              ),
              const SizedBox(height: 2),
              // Sem detalhe a linha fica vazia: os cartões não mudam de altura.
              Text(
                face.detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: face.detailStyle,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static BoxDecoration _ground(AppThemeColors colors) => BoxDecoration(
        borderRadius: BorderRadius.circular(PalcoLook.cardRadius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: PalcoLook.card(colors),
        ),
      );

  BoxDecoration _featuredGround(AppThemeColors colors) {
    final dark = colors.isDark;
    // A luz da origem sobre um fundo já puxado para ela.
    final under = Color.alphaBlend(
      tone.base.withValues(alpha: 0.04),
      dark ? const Color(0xFF111114) : colors.surfaceCard,
    );
    Color lit(double alpha) =>
        Color.alphaBlend(tone.base.withValues(alpha: alpha), under);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(PalcoLook.cardRadius),
      gradient: LinearGradient(
        begin: const Alignment(-0.48, -1.31),
        end: const Alignment(0.48, 1.31),
        colors: [lit(dark ? 0.38 : 0.16), lit(dark ? 0.13 : 0.06)],
      ),
    );
  }

  JogarEdgeLight _featuredEdge(AppThemeColors colors) => JogarEdgeLight(
        radius: BorderRadius.circular(PalcoLook.cardRadius),
        top: colors.isDark
            ? Color.lerp(tone.base, AppColors.white, 0.45)!
                .withValues(alpha: 0.75)
            : tone.base.withValues(alpha: 0.60),
        bottom: tone.base.withValues(alpha: colors.isDark ? 0.42 : 0.55),
        reach: PalcoLook.cardRadius,
      );
}
