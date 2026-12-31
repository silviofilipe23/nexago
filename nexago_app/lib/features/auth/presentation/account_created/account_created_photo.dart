import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'account_created_entrance.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';
import 'account_created_photo_motion.dart';

/// A quadra ao pôr do sol, de borda a borda: a foto em dois planos, o sol que
/// respira e os véus que dão base ao texto.
class AccountCreatedPhoto extends StatelessWidget {
  const AccountCreatedPhoto({
    super.key,
    required this.metrics,
    required this.entrance,
    required this.breath,
    required this.motion,
    required this.sheet,
    required this.lift,
    required this.openness,
  });

  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;

  /// 0 em repouso, 1 no auge.
  final Animation<double> breath;
  final AccountCreatedPhotoMotion motion;

  /// Avisa quando a folha anda; [lift] é quanto ela subiu e [openness] vai de
  /// 0 a 1.
  final Listenable sheet;
  final double Function() lift;
  final double Function() openness;

  /// Parte do percurso da folha que a foto acompanha.
  static const double _follow = 0.7;

  @override
  Widget build(BuildContext context) {
    final frame = AccountCreatedPhotoFrame(metrics);
    final photo = Image.asset(
      AccountCreatedLook.photo,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
    );
    final pole = ClipRect(clipper: const _PoleClipper(), child: photo);
    final glow = CustomPaint(
      painter: _GlowPainter(entrance: entrance, breath: breath),
    );

    return ClipRect(
      child: ColoredBox(
        color: AccountCreatedLook.ground,
        child: AnimatedBuilder(
          animation: Listenable.merge([entrance.clock, motion.changes, sheet]),
          builder: (context, _) {
            final rise = lift() * _follow;
            final down = motion.y * 6 - rise;
            final shown = entrance.photo;
            final near = Offset(math.min(motion.x * 7, motion.x * 20), down);
            return Stack(
              fit: StackFit.expand,
              children: [
                Transform(
                  transform: Matrix4.translationValues(
                    0,
                    26 * (1 - shown),
                    0,
                  )..scaleByDouble(
                      1.16 - 0.16 * shown, 1.16 - 0.16 * shown, 1, 1),
                  origin: frame.sun,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fromRect(
                        rect: frame.rect.shift(Offset(motion.x * 7, down)),
                        child: photo,
                      ),
                      Positioned.fromRect(
                        rect: Rect.fromCircle(
                          center: frame.sun + Offset(motion.x * 7, down),
                          radius: 170 * frame.scale,
                        ),
                        child: glow,
                      ),
                      // O poste da frente anda mais que a quadra: é o que dá
                      // profundidade.
                      Positioned.fromRect(
                        rect: frame.rect.shift(near),
                        child: pole,
                      ),
                    ],
                  ),
                ),
                CustomPaint(
                  painter: _VeilPainter(
                    metrics: metrics,
                    fadeTop: metrics.collapsedTop + 8 * frame.scale - rise,
                    fadeHeight: 166 * frame.scale,
                    openness: openness(),
                    night: entrance.night,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Enquadramento: a arte é 3:2 com o assunto à direita, então fica presa à
/// borda direita, com o sol logo acima da folha recolhida em qualquer tela.
class AccountCreatedPhotoFrame {
  AccountCreatedPhotoFrame(AccountCreatedMetrics metrics)
      : scale = [
          metrics.size.height / 844,
          metrics.size.width / (_width - _overhang),
          metrics.collapsedTop / _sheetLine,
        ].reduce(math.max) {
    final width = _width * scale;
    rect = Rect.fromLTWH(
      metrics.size.width + _overhang * scale - width,
      metrics.collapsedTop - _sheetLine * scale,
      width,
      width / _ratio,
    );
    sun = rect.topLeft + Offset(rect.width * 0.8495, rect.height * 0.632);
  }

  // Numa tela de 390×844.
  static const double _width = 1075;
  static const double _ratio = 3 / 2;
  static const double _overhang = 33;

  /// Do alto da foto ao alto da folha.
  static const double _sheetLine = 526;

  final double scale;
  late final Rect rect;
  late final Offset sun;
}

class _PoleClipper extends CustomClipper<Rect> {
  const _PoleClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
        size.width * (1019 / 1075),
        0,
        size.width,
        size.height,
      );

  @override
  bool shouldReclip(_PoleClipper oldClipper) => false;
}

class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.entrance, required this.breath})
      : super(repaint: Listenable.merge([entrance.clock, breath]));

  final AccountCreatedEntrance entrance;
  final Animation<double> breath;

  static const double _peak = 0.45;

  @override
  void paint(Canvas canvas, Size size) {
    final t = entrance.glow;
    final arriving = t < _peak ? t / _peak : 1.0;
    final flare = t < _peak
        ? 0.3 + 1.2 * arriving
        : 1.5 - 0.5 * (t - _peak) / (1 - _peak);
    final strength = arriving * (0.62 + 0.38 * breath.value);
    if (strength <= 0) return;
    final radius = size.width / 2 * flare * (1 + 0.14 * breath.value);
    final center = size.center(Offset.zero);
    Color light(int rgb, double alpha) =>
        Color(rgb).withValues(alpha: alpha * strength);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: [
            light(0xFFFFD696, 0.60),
            light(0xFFFF963C, 0.34),
            light(0xFFFF6A1A, 0.16),
            light(0xFFFF6A1A, 0),
          ],
          stops: const [0, 0.14, 0.38, 0.68],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.entrance.clock != entrance.clock || old.breath != breath;
}

class _VeilPainter extends CustomPainter {
  const _VeilPainter({
    required this.metrics,
    required this.fadeTop,
    required this.fadeHeight,
    required this.openness,
    required this.night,
  });

  final AccountCreatedMetrics metrics;
  final double fadeTop;
  final double fadeHeight;
  final double openness;
  final double night;

  static const Color _ground = AccountCreatedLook.ground;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    void wash(Gradient gradient, [Rect? area]) => canvas.drawRect(
          area ?? all,
          Paint()..shader = gradient.createShader(area ?? all),
        );
    Color dark(double alpha) => _ground.withValues(alpha: alpha);

    // A quadra derrete no preto por baixo da folha.
    wash(
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [dark(0), dark(1)],
      ),
      Rect.fromLTWH(0, fadeTop, size.width, fadeHeight),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        0,
        fadeTop + fadeHeight - 0.5,
        size.width,
        math.max(size.height, fadeTop + fadeHeight),
      ),
      Paint()..color = _ground,
    );

    final reach = metrics.headlineBottom + 36;
    wash(
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [dark(0.62), dark(0.34), dark(0)],
        stops: const [0, 0.6, 1],
      ),
      Rect.fromLTWH(0, 0, size.width, reach),
    );
    _behindSubtitle(canvas, dark);
    final from = metrics.margins.left - 20;
    final side = math.max(size.width / 390, 1.0);
    wash(
      _slanted(size, 100, [
        (from + 60, dark(0.72)),
        (from + 190 * side, dark(0.30)),
        (from + 290 * side, dark(0)),
      ]),
    );

    // Aberta, a folha chega perto do texto: o fundo dele aquece e escurece.
    if (openness > 0) {
      Color warm(int rgb, double alpha) =>
          Color(rgb).withValues(alpha: alpha * openness);
      wash(
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            warm(0xFF060302, 0.62),
            warm(0xFF060302, 0.30),
            warm(0xFF060302, 0),
          ],
          stops: const [0, 0.62, 1],
        ),
        Rect.fromLTWH(0, 0, size.width, metrics.headlineBottom),
      );
      wash(
        _slanted(size, 94, [
          (from + 110 * side, warm(0xFF0A0402, 0.80)),
          (from + 200 * side, warm(0xFF341002, 0.62)),
          (from + 250 * side, warm(0xFF6E2400, 0.34)),
          (from + 330 * side, warm(0xFF822C00, 0)),
        ]),
      );
    }
    if (night > 0) canvas.drawRect(all, Paint()..color = dark(night));
  }

  void _behindSubtitle(Canvas canvas, Color Function(double) dark) {
    final height = metrics.headlineBottom - metrics.subtitleTop;
    final center = Offset(
      metrics.margins.left + metrics.subtitleWidth / 2,
      metrics.subtitleTop + height / 2,
    );
    final rx = metrics.subtitleWidth;
    final ry = height * 1.45;
    final circle = Rect.fromCircle(center: Offset.zero, radius: rx);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1, ry / rx)
      ..drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(
            colors: [dark(0.50), dark(0.34), dark(0)],
            stops: const [0, 0.55, 1],
          ).createShader(circle),
      )
      ..restore();
  }

  /// `linear-gradient` do CSS: ângulo em graus e paradas em pontos.
  static LinearGradient _slanted(
    Size size,
    double degrees,
    List<(double, Color)> stops,
  ) {
    final angle = degrees * math.pi / 180;
    final direction = Offset(math.sin(angle), -math.cos(angle));
    final length =
        size.width * direction.dx.abs() + size.height * direction.dy.abs();
    final half = direction * (length / 2);
    return LinearGradient(
      begin: Alignment(
        -half.dx / (size.width / 2),
        -half.dy / (size.height / 2),
      ),
      end: Alignment(half.dx / (size.width / 2), half.dy / (size.height / 2)),
      colors: [for (final (_, color) in stops) color],
      stops: [for (final (at, _) in stops) (at / length).clamp(0.0, 1.0)],
    );
  }

  @override
  bool shouldRepaint(_VeilPainter old) =>
      old.metrics != metrics ||
      old.fadeTop != fadeTop ||
      old.openness != openness ||
      old.night != night;
}
