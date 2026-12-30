import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import 'home_pile_body_style.dart';

/// Um lado da dupla: quem é e se já confirmou.
@immutable
class HomePilePairSide {
  const HomePilePairSide(
    this.initials, {
    this.photoUrl,
    this.isPending = false,
  });

  HomePilePairSide.named(String name, {this.photoUrl})
    : initials = name.trim().isEmpty ? '' : initialsFromDisplayName(name),
      isPending = false;

  /// Vazio desenha uma pessoa.
  final String initials;

  /// Sem foto, ou enquanto ela não chega, ficam as iniciais.
  final String? photoUrl;
  final bool isPending;

  HomePilePairSide pending() =>
      HomePilePairSide(initials, photoUrl: photoUrl, isPending: true);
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

  /// Entre a foto e a borda, para o aro (cheio ou tracejado) aparecer.
  static const double _photoInset = 6;
  static const int _photoCacheWidth = 384;

  Widget _face(HomePilePairSide side, double size) {
    final photoUrl = side.photoUrl;
    final letters = _letters(side, size);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _FacePainter(
          fill: side.isPending ? ink.faint(0.1) : color,
          dashes: side.isPending ? ink.faint(0.7) : null,
        ),
        child: photoUrl == null
            ? letters
            : Padding(
                padding: const EdgeInsets.all(_photoInset),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: photoUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: _photoCacheWidth,
                    placeholder: (_, _) => letters,
                    errorWidget: (_, _, _) => letters,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _letters(HomePilePairSide side, double size) {
    final foreground = side.isPending ? ink.text : homePileOn(color);
    return Center(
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
