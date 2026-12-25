import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_pressable.dart';

/// A cabeça da folha: alça, título, subtítulo, seta e a régua de jogos. É um
/// botão só, que sobe e desce a folha.
class ScoreboardSheetHead extends StatelessWidget {
  const ScoreboardSheetHead({
    super.key,
    required this.head,
    required this.isHigh,
    required this.onTap,
  });

  final ScoreboardHead head;

  /// Folha no alto: a seta aponta para baixo e a lista passa por trás dos
  /// cantos, que então são pintados com o fundo da tela.
  final bool isHigh;

  /// Nulo quando a folha não tem para onde ir: a cabeça vira só título, sem
  /// alça nem seta.
  final VoidCallback? onTap;

  static const _corner = BorderRadius.vertical(
    top: Radius.circular(ScoreboardMetrics.sheetCorner),
  );

  /// A altura é fixa (os encaixes contam com ela): o texto cresce até aqui.
  static const _maxTextScale = 1.15;

  String get _semanticsLabel {
    final subtitle = head.subtitle.isEmpty ? '' : ', ${head.subtitle}';
    final title = '${head.title}$subtitle';
    if (onTap == null) return title;
    return '$title. ${isHigh ? 'Baixar a folha' : 'Subir a folha'}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return SizedBox(
      height: ScoreboardMetrics.headHeight,
      child: ClipRect(
        // A sombra sai só para cima: embaixo sujaria o começo da lista.
        clipper: const _AboveClipper(),
        child: ColoredBox(
          color: isHigh ? palette.ground : Colors.transparent,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.sheet,
              borderRadius: _corner,
              boxShadow: palette.sheetShadow,
            ),
            child: AlbumPressable(
              semanticLabel: _semanticsLabel,
              expanded: onTap == null ? null : isHigh,
              onTap: onTap,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _maxTextScale,
                child: _content(context, palette),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ScoreboardPalette palette) => Stack(
    children: [
      if (onTap != null)
        Positioned(
          top: 7,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.grabber,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      Positioned(
        top: 18,
        left: 20,
        right: 20,
        height: 22,
        child: _titleLine(context, palette),
      ),
      Positioned(
        top: 46,
        left: 20,
        right: 20,
        height: 5,
        child: CustomPaint(
          painter: ScoreboardTickPainter(
            ticks: head.ticks,
            colors: _tickColors(palette),
          ),
        ),
      ),
    ],
  );

  Widget _titleLine(BuildContext context, ScoreboardPalette palette) => Row(
    children: [
      Expanded(
        child: Text(
          head.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ScoreboardPalette.text(
            15,
            FontWeight.w700,
            letterSpacing: -0.4,
            color: palette.ink,
          ),
        ),
      ),
      if (head.subtitle.isNotEmpty) ...[
        const SizedBox(width: 6),
        Text(
          head.subtitle,
          maxLines: 1,
          style: ScoreboardPalette.text(
            13,
            FontWeight.w600,
            color: palette.softInk,
          ),
        ),
      ],
      if (onTap != null) ...[
        const SizedBox(width: 6),
        _Arrow(isDown: isHigh, color: palette.softInk),
      ],
    ],
  );

  static Map<ScoreboardTick, Color> _tickColors(ScoreboardPalette palette) => {
    for (final tick in ScoreboardTick.values)
      tick: switch (tick) {
        ScoreboardTick.filteredOut => palette.tickFilteredOut,
        ScoreboardTick.done => palette.tickDone,
        ScoreboardTick.live => palette.tickLive,
        ScoreboardTick.mineNext => palette.tickMine,
        ScoreboardTick.upcoming => palette.tickUpcoming,
      },
  };
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.isDown, required this.color});

  static const _duration = Duration(milliseconds: 240);
  static const _quarterUp = -0.25;
  static const _quarterDown = 0.25;

  final bool isDown;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: isDown ? _quarterDown : _quarterUp,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration,
    curve: Curves.easeOut,
    child: ScoreboardStageIcon(
      ScoreboardStageGlyph.chevron,
      color: color,
      strokeWidth: 2.5,
    ),
  );
}

/// Um traço por jogo. Com muitos jogos o vão encolhe antes do traço sumir.
@visibleForTesting
class ScoreboardTickPainter extends CustomPainter {
  const ScoreboardTickPainter({required this.ticks, required this.colors});

  static const _gap = 3.0;

  /// Fatia do passo que o vão pode tomar.
  static const _maxGapShare = 0.3;

  final List<ScoreboardTick> ticks;
  final Map<ScoreboardTick, Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (ticks.isEmpty) return;
    final gap = math.min(_gap, size.width / ticks.length * _maxGapShare);
    final width = (size.width - gap * (ticks.length - 1)) / ticks.length;
    final radius = Radius.circular(math.min(size.height, width) / 2);
    final paint = Paint();
    for (final (index, tick) in ticks.indexed) {
      paint.color = colors[tick] ?? const Color(0x00000000);
      final left = index * (width + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0, width, size.height),
          radius,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ScoreboardTickPainter old) =>
      !identical(old.ticks, ticks) || old.colors != colors;
}

class _AboveClipper extends CustomClipper<Rect> {
  const _AboveClipper();

  static const _shadowRoom = 40.0;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -_shadowRoom, size.width, size.height);

  @override
  bool shouldReclip(_AboveClipper oldClipper) => false;
}
