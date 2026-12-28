import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart'
    show arenaClassInitials;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/class_directory_logic.dart' show directorySpotsLabel;
import '../../../domain/class_trial_sheet.dart' show kTrialMaxSpotDots;
import '../palco/palco_look.dart';
import '../palco/palco_text.dart';
import 'trial_card_type.dart';
import 'trial_sheet_look.dart';

/// A luz de um cartão: a cor do fio e quanto ela tinge o fundo, do canto de
/// cima ao de baixo. No claro a tinta é a metade.
@immutable
class TrialCardLight {
  const TrialCardLight(this.color, {required this.from, required this.to});

  /// Aula escolhida, na cor da origem.
  const TrialCardLight.chosen(Color tone) : this(tone, from: 0.30, to: 0.11);

  static const confirmed = TrialCardLight(AppColors.win, from: 0.30, to: 0.09);
  static const pending =
      TrialCardLight(AppColors.pending, from: 0.16, to: 0.05);

  final Color color;
  final double from;
  final double to;
}

/// Fundo do cartão: neutro e, por cima, a luz de [light] quando houver.
class TrialCardGround extends StatelessWidget {
  const TrialCardGround({
    super.key,
    required this.light,
    required this.child,
    this.radius = TrialSheetLook.cardRadius,
  });

  /// `null` = cartão neutro.
  final TrialCardLight? light;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final duration = PalcoLook.motion(context, PalcoLook.fade);
    final light = this.light;
    return Stack(
      // O tamanho é o do conteúdo ou o que o pai impuser.
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: TrialSheetLook.card(colors),
              ),
            ),
            child: CustomPaint(
              painter: PalcoLook.edge(
                colors,
                radius: radius,
                top: 0.18,
                bottom: 0.08,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: duration,
            child: light == null
                ? const SizedBox.expand(key: ValueKey('neutro'))
                : CustomPaint(
                    key: ValueKey(light.color),
                    size: Size.infinite,
                    painter: _LightPainter(light, colors, radius),
                  ),
          ),
        ),
        child,
      ],
    );
  }
}

class _LightPainter extends CustomPainter {
  const _LightPainter(this.light, this.colors, this.radius);

  final TrialCardLight light;
  final AppThemeColors colors;
  final double radius;

  /// Direção da luz: 150°, do canto de cima à esquerda para baixo.
  static const double _angle = 150 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final shape =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final way = Offset(math.sin(_angle), -math.cos(_angle));
    final half = way * ((size.width * way.dx + size.height * way.dy) / 2);
    final center = size.center(Offset.zero);
    final strength = colors.isDark ? 1.0 : 0.5;
    canvas
      ..drawRRect(shape, Paint()..color = TrialSheetLook.tinted(colors))
      ..drawRRect(
        shape,
        Paint()
          ..shader = ui.Gradient.linear(center - half, center + half, [
            light.color.withValues(alpha: light.from * strength),
            light.color.withValues(alpha: light.to * strength),
          ]),
      )
      ..drawRRect(
        shape.deflate(TrialSheetLook.chosenStroke / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = TrialSheetLook.chosenStroke
          ..color = light.color,
      );
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.light.color != light.color ||
      old.radius != radius ||
      old.colors.isDark != colors.isDark;
}

/// Etiqueta em caixa-alta: cheia na cor [fill], ou solta na cor [ink].
class TrialTag extends StatelessWidget {
  const TrialTag(this.text, {super.key, this.fill, required this.ink});

  final String text;
  final Color? fill;
  final Color ink;

  static const double _inset = 8;
  static const double _radius = 6;

  /// Largura com a letra em [scaler], para saber se cabe ao lado do horário.
  static double widthOf(String text, TextScaler scaler, {required bool full}) =>
      palcoTextWidth(
        TextSpan(text: text.toUpperCase(), style: TrialCardType.tag(ink0)),
        scaler,
      ) +
      (full ? 2 * _inset : 0);

  static const Color ink0 = PalcoLook.onTone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: fill == null ? 0 : _inset),
          child: PalcoFitText(
            text.toUpperCase(),
            style: TrialCardType.tag(ink),
          ),
        ),
      );
}

/// "19:00 às 20:30" na mesma linha de base; sem espaço, encolhe inteiro.
class TrialHour extends StatelessWidget {
  const TrialHour({
    super.key,
    required this.start,
    required this.end,
    required this.size,
    required this.endSize,
    required this.gap,
  });

  final String start;
  final String end;
  final double size;
  final double endSize;
  final double gap;

  static const String _noTime = 'Sem horário';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final big = TrialCardType.of(context).big;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            start.isEmpty ? _noTime : start,
            maxLines: 1,
            textScaler: big,
            style: TrialCardType.hour(size, colors.onSurface),
          ),
          if (end.isNotEmpty) ...[
            SizedBox(width: gap),
            Text(
              'às $end',
              maxLines: 1,
              textScaler: big,
              style: TrialCardType.end(endSize, PalcoLook.support(colors)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Um ponto verde por vaga, até [kTrialMaxSpotDots].
class TrialSpotDots extends StatelessWidget {
  const TrialSpotDots(this.spots, {super.key});

  final int spots;

  static const double _size = 8;
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < math.min(spots, kTrialMaxSpotDots); i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : _gap),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.themeColors.win,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: _size),
              ),
            ),
        ],
      );
}

/// Vagas ao lado do horário: o número grande, "vagas" e os pontos.
class TrialSpotsColumn extends StatelessWidget {
  const TrialSpotsColumn(this.spots, {super.key});

  final int spots;

  static const double width = 72;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final words = directorySpotsLabel(spots).split(' ');
    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TrialSheetLook.fixedScaler(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (words.length > 1)
            Text(
              words.first,
              style: SumulaType.sora(
                40,
                line: 44,
                weight: FontWeight.w800,
                spacing: -1.6,
                color: colors.onSurface,
              ),
            ),
          Text(
            words.last,
            maxLines: 1,
            style: SumulaType.sora(
              13,
              line: 18,
              weight: FontWeight.w700,
              spacing: -0.2,
              color: spots > 0 ? colors.win : colors.pending,
            ),
          ),
          const SizedBox(height: 8),
          TrialSpotDots(spots),
        ],
      ),
    );
  }
}

/// "3 vagas ●●●" numa linha, na fonte grande.
class TrialSpotsLine extends StatelessWidget {
  const TrialSpotsLine(this.spots, {super.key});

  final int spots;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Flexible(
          child: PalcoFitText(
            directorySpotsLabel(spots),
            style: TrialCardType.spots(
              spots > 0 ? colors.win : colors.pending,
            ),
          ),
        ),
        const SizedBox(width: TrialCardType.spotsGap),
        TrialSpotDots(spots),
      ],
    );
  }
}

/// Disco com as iniciais do professor.
class TrialInitials extends StatelessWidget {
  const TrialInitials(this.name, {super.key, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final large = size >= TrialCardType.personDisc;
    return CustomPaint(
      foregroundPainter: PalcoLook.edge(
        colors,
        radius: size / 2,
        top: 0.24,
        bottom: 0,
      ),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: const Alignment(-0.34, -1),
            end: const Alignment(0.34, 1),
            colors: PalcoLook.portrait(colors),
          ),
        ),
        child: Text(
          arenaClassInitials(name),
          // O disco tem tamanho fixo.
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            large ? 13 : 10,
            line: large ? 18 : 14,
            weight: FontWeight.w700,
            spacing: large ? -0.2 : 0,
            color: colors.onSurface,
          ),
        ),
      ),
    );
  }
}
