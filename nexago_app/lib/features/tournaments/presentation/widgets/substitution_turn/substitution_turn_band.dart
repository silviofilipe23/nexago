import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import 'substitution_turn_look.dart';

enum SubstitutionTurnBandKind { now, preview, done }

/// A fita que junta a dupla.
class SubstitutionTurnBand extends StatelessWidget {
  const SubstitutionTurnBand({super.key, required this.kind});

  final SubstitutionTurnBandKind kind;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _BandPainter(SpotPalette.of(context), kind)),
  );
}

/// O nome da dupla, no alto da fita.
class SubstitutionTurnBandLabel extends StatelessWidget {
  const SubstitutionTurnBandLabel({
    super.key,
    required this.kind,
    required this.name,
    required this.tail,
  });

  final SubstitutionTurnBandKind kind;
  final String name;

  /// "AGORA", "NOVA": nunca é cortado.
  final String tail;

  static const Size size = Size(236, 20);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final color = switch (kind) {
      SubstitutionTurnBandKind.now => palette.text,
      SubstitutionTurnBandKind.preview => palette.pending,
      SubstitutionTurnBandKind.done => SubstitutionTurnLook.doneLabel(palette),
    };
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Center(
          child: Container(
            height: size.height,
            padding: EdgeInsets.symmetric(
              // Na prévia, cobre inteiro o traço que ficaria pela metade.
              horizontal: kind == SubstitutionTurnBandKind.preview ? 14 : 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size.height),
              color: palette.recess,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: kind == SubstitutionTurnBandKind.preview
                  ? [_label('PRÉVIA', color)]
                  : [
                      Flexible(child: _label(name, color)),
                      _label(' $tail', color),
                    ],
            ),
          ),
        ),
      ),
    );
  }

  /// A fita não cresce com a fonte do sistema, e o nome fica dentro dela.
  Widget _label(String text, Color color) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textScaler: TextScaler.noScaling,
    style: ClassTicketText.mono(11, color: color, line: 16),
  );
}

class _BandPainter extends CustomPainter {
  const _BandPainter(this.palette, this.kind);

  final SpotPalette palette;
  final SubstitutionTurnBandKind kind;

  static const double _dash = 15;
  static const double _gap = 9;

  @override
  void paint(Canvas canvas, Size size) {
    const width = SubstitutionTurnPlan.bandWidth;
    final rect = (Offset.zero & size).deflate(width / 2);
    final loop = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    final isDone = kind == SubstitutionTurnBandKind.done;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = isDone
          ? SubstitutionTurnLook.green
          : SubstitutionTurnLook.band(palette);
    if (isDone) {
      canvas.drawRRect(
        loop,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 2
          ..color = SubstitutionTurnLook.green.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
    if (kind != SubstitutionTurnBandKind.preview) {
      canvas.drawRRect(loop, paint);
      return;
    }
    paint.color = paint.color.withValues(alpha: 0.75);
    for (final metric in (Path()..addRRect(loop)).computeMetrics()) {
      final count = (metric.length / (_dash + _gap)).round();
      final step = metric.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(metric.extractPath(i * step, i * step + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.kind != kind || old.palette.isDark != palette.isDark;
}

/// Uma onda que se abre e some, uma vez.
class SubstitutionTurnWave extends StatelessWidget {
  const SubstitutionTurnWave({
    super.key,
    required this.duration,
    required this.color,
    required this.width,
  });

  final Duration duration;
  final Color color;
  final double width;

  static const double _from = 0.86;
  static const double _to = 1.22;
  static const double _rise = 0.25;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SpotEntrance(
      duration: duration,
      builder: (_, t, child) => Opacity(
        opacity: t < _rise ? t / _rise : (1 - t) / (1 - _rise),
        child: Transform.scale(scale: _from + (_to - _from) * t, child: child),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(SubstitutionTurnPlan.width),
          border: Border.all(color: color, width: width),
        ),
      ),
    ),
  );
}

/// A marca verde da dupla nova.
class SubstitutionTurnSeal extends StatelessWidget {
  const SubstitutionTurnSeal({super.key, required this.isFresh});

  /// A tela viu o aceite: a marca estala ao chegar.
  final bool isFresh;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final seal = Container(
      width: SubstitutionTurnPlan.sealSize,
      height: SubstitutionTurnPlan.sealSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: SubstitutionTurnLook.green,
        boxShadow: [BoxShadow(color: palette.recess, spreadRadius: 5)],
      ),
      child: const SpotIcon(
        SpotGlyph.check,
        size: 26,
        color: SubstitutionTurnLook.onGreen,
        stroke: 3,
      ),
    );
    return ExcludeSemantics(
      child: isFresh
          ? SpotEntrance(
              duration: SubstitutionTurnLook.arrive,
              builder: (_, t, child) => Opacity(
                opacity: t,
                child: Transform.scale(scale: 0.3 + 0.7 * t, child: child),
              ),
              child: seal,
            )
          : seal,
    );
  }
}

/// O eixo da peça: toca para ver como fica. Acabada a espera, trava.
class SubstitutionTurnAxis extends StatelessWidget {
  const SubstitutionTurnAxis({
    super.key,
    required this.isLocked,
    required this.label,
    required this.turn,
    required this.isLabelShown,
    required this.onTap,
  });

  final bool isLocked;

  /// "Prévia: ver a dupla com Mari".
  final String label;

  /// Voltas do desenho, junto com a peça.
  final double turn;
  final bool isLabelShown;
  final VoidCallback onTap;

  /// Do rótulo até a borda direita do eixo.
  static const Size size = Size(134, SubstitutionTurnLook.stageTarget);
  static const double _disc = 44;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final button = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (!isLocked)
          Expanded(
            child: AnimatedOpacity(
              opacity: isLabelShown ? 1 : 0,
              duration: SpotLook.motion(context, SubstitutionTurnLook.fade),
              child: Align(
                alignment: Alignment.centerRight,
                child: PartnerSeatFitText(
                  'Prévia',
                  alignment: Alignment.centerRight,
                  style: ClassTicketText.sora(
                    13.5,
                    weight: FontWeight.w700,
                    color: palette.text,
                    spacing: -0.3,
                    line: 20,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(width: 18),
        _knob(palette),
        const SizedBox(width: (SubstitutionTurnLook.stageTarget - _disc) / 2),
      ],
    );
    if (isLocked) return ExcludeSemantics(child: button);
    return SpotPressable(
      key: const Key('turn-axis'),
      label: label,
      onTap: onTap,
      radius: 24,
      child: button,
    );
  }

  Widget _knob(SpotPalette palette) => Container(
    width: _disc,
    height: _disc,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: const Alignment(-0.42, -0.91),
        end: const Alignment(0.42, 0.91),
        stops: const [0, 0.7],
        colors: SubstitutionTurnLook.axis(palette),
      ),
      boxShadow: [
        BoxShadow(
          color: palette.plateShadow,
          offset: const Offset(0, 6),
          blurRadius: 10,
        ),
        BoxShadow(
          color: SubstitutionTurnLook.axisRim(palette),
          spreadRadius: 4,
        ),
      ],
    ),
    child: CustomPaint(
      foregroundPainter: palette.edge(
        _disc / 2,
        top: palette.caseEdgeTop,
        bottom: Colors.transparent,
      ),
      child: Center(
        child: Transform.rotate(
          angle: turn,
          child: SpotIcon(
            isLocked ? SpotGlyph.lock : SpotGlyph.turn,
            size: isLocked ? 20 : 24,
            color: palette.text,
            stroke: 2.2,
          ),
        ),
      ),
    ),
  );
}
