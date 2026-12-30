import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_look.dart';
import 'wallet_shape.dart';

/// O carimbo chega grande, afunda e assenta.
class WalletStampIn extends StatelessWidget {
  const WalletStampIn({super.key, required this.child});

  final Widget child;

  static final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.7, end: 0.94), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 0.94, end: 1), weight: 40),
  ]);
  static const double _opaqueAt = 0.6;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: ClassTicketLook.motion(context, WalletLook.move),
    curve: WalletLook.curve,
    builder: (_, t, child) => Opacity(
      opacity: math.min(1, t / _opaqueAt),
      child: Transform.scale(scale: _scale.transform(t), child: child),
    ),
    child: child,
  );
}

/// "VOU", com a data, batido torto no canhoto.
class WalletGoingStamp extends StatelessWidget {
  const WalletGoingStamp({super.key, required this.date});

  /// "28 dez".
  final String date;

  static const double size = 94;
  static const double _tilt = -13 * math.pi / 180;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: _tilt,
      child: WalletStampIn(
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: WalletLook.stamp, width: 3),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: WalletLook.stamp, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'VOU',
                      style: ClassTicketText.sora(
                        24,
                        weight: FontWeight.w800,
                        color: WalletLook.stamp,
                        spacing: -0.5,
                        line: 26,
                      ),
                    ),
                    Text(
                      date.toUpperCase(),
                      style: ClassTicketText.mono(
                        11,
                        color: WalletLook.stamp,
                        line: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// O carimbo de uma aula do histórico: a forma muda, não só a cor.
class WalletMarkIcon extends StatelessWidget {
  const WalletMarkIcon(
    this.mark, {
    super.key,
    required this.size,
    this.onStreak = false,
  });

  final WalletMark mark;
  final double size;

  /// Sobre a faixa laranja da sequência.
  final bool onStreak;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MarkPainter(mark, onStreak: onStreak),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.mark, {required this.onStreak});

  final WalletMark mark;
  final bool onStreak;

  static const double _grid = 44;
  static const Offset _center = Offset(22, 22);
  static const double _radius = 19;

  /// Abaixo disto (a legenda), o traço engrossa.
  static const double _small = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final isSmall = size.width < _small;
    final stamp = onStreak ? WalletLook.ink : WalletLook.stamp;
    canvas
      ..save()
      ..scale(size.width / _grid);
    switch (mark) {
      case WalletMark.present:
        canvas.drawCircle(_center, _radius + 1, Paint()..color = stamp);
        _draw(
          canvas,
          _check,
          onStreak ? WalletLook.streak : const Color(0xFFFCF6EC),
          isSmall ? 6 : 4,
        );
      case WalletMark.done:
        _draw(canvas, _ring, stamp, isSmall ? 5 : 3);
        _draw(canvas, _check, stamp, isSmall ? 6 : 4);
      case WalletMark.excused:
        _draw(
          canvas,
          walletDashed(_ring, isSmall ? 11 : 6, isSmall ? 9 : 6),
          WalletLook.excused,
          isSmall ? 5 : 3,
        );
        _draw(canvas, _dashLine, WalletLook.excused, isSmall ? 6 : 4);
      case WalletMark.absent:
        _draw(canvas, _cross, WalletLook.absent, isSmall ? 6 : 5);
      case WalletMark.canceled:
        canvas.drawCircle(
          _center,
          _radius + 1,
          Paint()..color = WalletLook.canceled.withValues(alpha: 0.16),
        );
        _draw(canvas, _slash, WalletLook.canceled, isSmall ? 6 : 3.5);
    }
    canvas.restore();
  }

  static final _ring = Path()
    ..addOval(Rect.fromCircle(center: _center, radius: _radius));
  static final _check = Path()
    ..moveTo(14, 22.5)
    ..lineTo(19.5, 28)
    ..lineTo(30.5, 16.5);
  static final _dashLine = Path()
    ..moveTo(14, 22)
    ..lineTo(30, 22);
  static final _cross = Path()
    ..moveTo(12, 12)
    ..lineTo(32, 32)
    ..moveTo(32, 12)
    ..lineTo(12, 32);
  static final _slash = Path()
    ..moveTo(10, 34)
    ..lineTo(34, 10);

  static void _draw(Canvas canvas, Path path, Color color, double width) =>
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.onStreak != onStreak;
}
