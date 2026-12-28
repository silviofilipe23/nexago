import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import 'home_pile_body_style.dart';

/// Um lado da dupla: quem é e se já confirmou.
@immutable
class HomePilePairSide {
  const HomePilePairSide(this.initials, {this.isPending = false});

  HomePilePairSide.named(String name)
    : initials = name.trim().isEmpty ? '' : initialsFromDisplayName(name),
      isPending = false;

  /// Vazio desenha uma pessoa.
  final String initials;
  final bool isPending;

  HomePilePairSide pending() => HomePilePairSide(initials, isPending: true);
}

/// Os dois da dupla, encostados: cheio quem está dentro, tracejado quem falta.
class HomePilePair extends StatelessWidget {
  const HomePilePair({
    super.key,
    required this.first,
    required this.second,
    required this.color,
    required this.ink,
  });

  final HomePilePairSide first;
  final HomePilePairSide second;
  final Color color;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(
          constraints.maxHeight,
          constraints.maxWidth / 1.85,
        );
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: size * 1.82,
            height: size,
            child: Stack(
              children: [
                Positioned(left: 0, child: _face(first, size)),
                Positioned(right: 0, child: _face(second, size)),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _face(HomePilePairSide side, double size) {
    final foreground = side.isPending ? ink.text : homePileOn(color);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _FacePainter(
          fill: side.isPending ? ink.faint(0.1) : color,
          dashes: side.isPending ? ink.faint(0.7) : null,
        ),
        child: Center(
          child: side.initials.isEmpty
              ? Icon(Icons.person_rounded, size: size * 0.5, color: foreground)
              : Text(
                  side.initials,
                  textScaler: TextScaler.noScaling,
                  style: homePileText(
                    size * 0.35,
                    foreground,
                    weight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter({required this.fill, required this.dashes});

  final Color fill;
  final Color? dashes;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    canvas.drawCircle(center, radius, Paint()..color = fill);
    final dashes = this.dashes;
    if (dashes == null) return;
    const count = 22;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = dashes;
    for (var i = 0; i < count; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * 2 * math.pi / count,
        math.pi / count,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.fill != fill || old.dashes != dashes;
}
