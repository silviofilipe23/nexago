import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import 'club_session_palette.dart';

/// Depois do tabuleiro: descrição, quadras e como pagar.
class ClubSessionAbout extends StatelessWidget {
  const ClubSessionAbout({super.key, required this.session});

  final ArenaClubSession session;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final small = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 19 / 13,
      color: palette.muted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session.description case final description?) ...[
          Text(
            description,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.1,
              height: 23 / 15,
              color: palette.softInk,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (session.courtNames.isEmpty)
          Text('Quadras a definir', style: small)
        else
          _Courts(names: session.courtNames),
        if (session.allowOnsitePayment) ...[
          const SizedBox(height: 18),
          Text(
            'Pague antecipado no PIX ou direto na arena no dia',
            style: small,
          ),
        ],
      ],
    );
  }
}

/// As quadras vistas de cima, três por linha.
class _Courts extends StatelessWidget {
  const _Courts({required this.names});

  static const int _perRow = 3;
  static const double _maxWidth = 150;

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(
          _maxWidth,
          (box.maxWidth - (_perRow - 1) * AppSpacing.sm) / _perRow,
        );
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.md,
          children: [
            for (final name in names)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CustomPaint(
                      painter: _CourtPainter(
                        fill: palette.court,
                        edge: palette.courtEdge,
                        line: palette.courtLine,
                      ),
                      child: const SizedBox(height: 46),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 17 / 13,
                        color: palette.softInk,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Areia, linhas e a rede laranja no meio.
class _CourtPainter extends CustomPainter {
  const _CourtPainter({
    required this.fill,
    required this.edge,
    required this.line,
  });

  static const double _stroke = 1.2;
  static const double _netStroke = 1.8;

  final Color fill;
  final Color edge;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    final outer = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(AppRadii.sm + 1),
    );
    canvas
      ..drawRRect(outer, Paint()..color = fill)
      ..drawRRect(outer, stroke..color = edge)
      ..drawRect(
        Rect.fromLTRB(12, 9, size.width - 12, size.height - 9),
        stroke..color = line,
      )
      ..drawLine(
        Offset(size.width / 2, 4),
        Offset(size.width / 2, size.height - 4),
        Paint()
          ..color = ClubSessionPalette.courtNet
          ..strokeWidth = _netStroke
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_CourtPainter old) =>
      old.fill != fill || old.edge != edge || old.line != line;
}
