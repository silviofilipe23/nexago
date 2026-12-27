import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_palette.dart';

/// A ficha de um atleta: a foto, ou a inicial sobre um tom que é sempre o mesmo
/// para ele.
class ClubSessionToken extends StatelessWidget {
  const ClubSessionToken({
    super.key,
    required this.participant,
    required this.isMine,
  });

  final ClubParticipant participant;
  final bool isMine;

  static String _initialOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final tone = isMine
        ? ClubSessionPalette.myToken
        : ClubSessionPalette.tokens[clubToneIndex(
            participant.athleteId,
            ClubSessionPalette.tokens.length,
          )];
    final photo = participant.athletePhotoUrl;
    final face = _Face(
      color: tone,
      // Tamanho preso à ficha: a inicial é desenho, o nome está embaixo.
      child: Text(
        _initialOf(participant.athleteName),
        textScaler: TextScaler.noScaling,
        style: AppTypography.soraRegular(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: ClubSessionPalette.tokenInk,
        ),
      ),
    );
    return _TokenBody(
      shadow: palette.tokenShadow,
      child: photo == null
          ? face
          : LayoutBuilder(
              builder: (context, box) => CachedNetworkImage(
                imageUrl: photo,
                fit: BoxFit.cover,
                memCacheWidth: (box.maxWidth *
                        MediaQuery.devicePixelRatioOf(context))
                    .round(),
                placeholder: (_, _) => face,
                errorWidget: (_, _, _) => face,
              ),
            ),
    );
  }
}

/// Vaga ocupada sem nome: a lista ainda não trouxe quem é.
class ClubSessionTakenToken extends StatelessWidget {
  const ClubSessionTakenToken({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return _TokenBody(
      shadow: palette.tokenShadow,
      child: _Face(
        color: palette.takenToken,
        child: Icon(Icons.person_rounded, size: 24, color: palette.takenMark),
      ),
    );
  }
}

/// Relevo comum: sombra embaixo e fio de luz em cima.
class _TokenBody extends StatelessWidget {
  const _TokenBody({required this.shadow, required this.child});

  final Color shadow;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: shadow,
              offset: const Offset(0, 6),
              blurRadius: 10,
              spreadRadius: -3,
            ),
          ],
        ),
        child: CustomPaint(
          foregroundPainter: const _TokenRimPainter(),
          child: ClipOval(child: SizedBox.expand(child: child)),
        ),
      );
}

class _Face extends StatelessWidget {
  const _Face({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: color,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.46, 1],
              colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF), Color(0x33000000)],
            ),
          ),
          child: Center(child: child),
        ),
      );
}

class _TokenRimPainter extends CustomPainter {
  const _TokenRimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.4, 1],
          colors: [Color(0x8CFFFFFF), Color(0x29FFFFFF), Color(0x14FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_TokenRimPainter old) => false;
}

/// Peça cavada na superfície (o poço da vaga, o botão sem ação): fundo, sombra
/// de dentro caindo do alto e o fio de luz no pé.
class ClubSessionSunkenPainter extends CustomPainter {
  const ClubSessionSunkenPainter({
    required this.fill,
    required this.shade,
    required this.rim,
    this.radius,
  });

  final Color fill;
  final Color shade;
  final Color rim;

  /// Nulo fecha em pílula (ou círculo).
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius ?? size.height / 2),
    );
    canvas.save();
    canvas.clipRRect(shape.shift(const Offset(0, 1)));
    // Só a meia-lua que sobra embaixo: o fundo pode ser translúcido.
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shape.outerRect.inflate(2))
        ..addRRect(shape),
    );
    canvas.drawPaint(Paint()..color = rim);
    canvas.restore();

    canvas.drawRRect(shape, Paint()..color = fill);
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shape.outerRect.inflate(20))
        ..addRRect(shape.shift(const Offset(0, 4))),
      Paint()
        ..color = shade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ClubSessionSunkenPainter old) =>
      old.fill != fill ||
      old.shade != shade ||
      old.rim != rim ||
      old.radius != radius;
}

/// Contorno tracejado da vaga que espera o PIX.
class ClubSessionDashedRingPainter extends CustomPainter {
  const ClubSessionDashedRingPainter({required this.color, this.fill});

  static const double _stroke = 2;
  static const int _dashes = 16;

  /// Parte de cada passo que é traço; o resto é vão.
  static const double _dashShare = 0.41;

  final Color color;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    if (fill case final fill?) canvas.drawOval(rect, Paint()..color = fill);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(rect, i * step, step * _dashShare, false, paint);
    }
  }

  @override
  bool shouldRepaint(ClubSessionDashedRingPainter old) =>
      old.color != color || old.fill != fill;
}
