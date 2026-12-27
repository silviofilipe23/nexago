import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import 'club_session_glass.dart';
import 'club_session_landmark.dart';
import 'club_session_metrics.dart';
import 'club_session_palette.dart';

/// Voltar, arena e nome do clubinho por cima da rolagem. O título grande sobe
/// com o dedo e encaixa numa pílula de vidro ao lado do Voltar; a contagem
/// entra nela quando a de baixo some.
class ClubSessionHeader extends StatelessWidget {
  const ClubSessionHeader({
    super.key,
    required this.metrics,
    required this.scroll,
    required this.sheet,
    required this.listHead,
    required this.arenaName,
    required this.clubName,
    required this.confirmed,
    required this.capacity,
    required this.onBack,
  });

  static const double _side = 20;
  static const double _barSide = 12;
  static const double _barTitleLeft = 70;
  static const double _countRight = 28;
  static const double _titleSize = 30;
  static const double _titleLine = 36;
  static const double _barTitleScale = 0.58;
  static const double _barEyebrowScale = 0.88;

  /// A troca começa com a contagem grande ainda abaixo da barra e termina com
  /// ela entrando por baixo.
  static const double _handoffStart = 18;
  static const double _handoffLength = 30;

  /// Quanto a contagem já passou da lista para a barra, de 0 a 1.
  static double countHandoff(ClubSessionLandmark head, double barBottom) {
    final top = head.top;
    if (top == null) return 0;
    return ((barBottom + _handoffStart - top) / _handoffLength).clamp(0.0, 1.0);
  }

  final ClubSessionMetrics metrics;
  final ScrollController scroll;
  final ClubSessionLandmark sheet;
  final ClubSessionLandmark listHead;
  final String arenaName;
  final String clubName;
  final int confirmed;
  final int capacity;
  final VoidCallback onBack;

  static final _titleStyle = AppTypography.soraRegular(
    fontSize: _titleSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.2,
    height: _titleLine / _titleSize,
    color: ClubSessionStageColors.ink,
  );

  static final _eyebrowStyle = AppTypography.mono(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    height: 15 / 12,
    color: ClubSessionStageColors.eyebrow,
  );

  static final _countStyle = AppTypography.mono(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: ClubSessionStageColors.ink,
  );

  /// Largura numa linha. O título é parte da arte da capa e se mede pela tela,
  /// sem a escala de fonte: grande ele já é.
  static double _widthOf(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.max(width, 1);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final titleWidth = _widthOf(clubName, _titleStyle);
    final countWidth = _widthOf('$confirmed/$capacity', _countStyle);

    final heroRoom = width - 2 * (_side + metrics.inset);
    final barRoom = width -
        2 * metrics.inset -
        _barTitleLeft -
        _countRight -
        countWidth -
        _barSide;
    // Nome comprido encolhe até o tamanho da barra antes de ganhar reticências.
    final heroScale =
        (heroRoom / titleWidth).clamp(_barTitleScale, 1.0).toDouble();

    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) {
        final y = scroll.hasClients ? math.max(0.0, scroll.offset) : 0.0;
        final raw = math.min(1.0, y / ClubSessionMetrics.condenseRange);
        final p = reduceMotion ? raw.floorToDouble() : raw;
        final slide = math.min(1.0, p * 3);
        final count = countHandoff(listHead, metrics.barBottom);
        final sheetTop = sheet.top ?? double.infinity;
        // Quanto da área segura a folha já cobriu.
        final overSheet = (1 - sheetTop / metrics.safeTop).clamp(0.0, 1.0);
        final titleScale = lerpDouble(heroScale, _barTitleScale, p)!;
        final eyebrowScale = lerpDouble(1, _barEyebrowScale, p)!;
        final rise = -ClubSessionMetrics.condenseRange * p;
        final left =
            metrics.inset + _side + (_barTitleLeft - _side) * slide;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: metrics.barBottom + 22,
              child: IgnorePointer(
                child: _Veil(
                  color: palette.isDark
                      ? const Color(0xFF080709)
                      : palette.sheetTop,
                  // No claro o véu é da cor da folha: só entra quando ela
                  // chega, para não lavar a foto.
                  strength: palette.isDark ? p : overSheet,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: metrics.safeTop,
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: systemUiOverlayForBrightness(
                  palette.isDark || overSheet < 0.5
                      ? Brightness.dark
                      : Brightness.light,
                ),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: metrics.inset + _barSide,
              right: metrics.inset + _barSide,
              top: metrics.barTop,
              height: ClubSessionMetrics.barHeight,
              child: IgnorePointer(
                child: ClubSessionGlass(
                  strength: p,
                  color: palette.isDark
                      ? const Color(0xA31B1617)
                      : const Color(0xE61B1718),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Positioned(
              left: left,
              top: metrics.eyebrowTop + rise,
              child: IgnorePointer(
                child: _Scaled(
                  scale: eyebrowScale,
                  maxWidth: lerpDouble(heroRoom, barRoom, p)!,
                  child: Text(
                    arenaName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: _eyebrowStyle,
                  ),
                ),
              ),
            ),
            Positioned(
              left: left,
              // O nome que encolheu desce até a linha de base do desenho.
              top: metrics.titleTop +
                  rise +
                  _titleLine * (1 - heroScale) * 0.6 * (1 - p),
              child: IgnorePointer(
                child: _Scaled(
                  scale: titleScale,
                  maxWidth: lerpDouble(heroRoom, barRoom, p)!,
                  child: Semantics(
                    header: true,
                    child: Text(
                      clubName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: _titleStyle,
                    ),
                  ),
                ),
              ),
            ),
            if (count > 0)
              Positioned(
                right: metrics.inset + _countRight,
                top: metrics.barTop,
                height: ClubSessionMetrics.barHeight,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: count,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - count)),
                        child: Center(
                          child: Text.rich(
                            TextSpan(
                              text: '$confirmed',
                              children: [
                                TextSpan(
                                  text: '/$capacity',
                                  style: const TextStyle(
                                    color: ClubSessionStageColors.mutedCount,
                                  ),
                                ),
                              ],
                            ),
                            textScaler: TextScaler.noScaling,
                            style: _countStyle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: metrics.inset + 16,
              top: metrics.backTop,
              child: _BackButton(isInBar: p > 0.5, onTap: onBack),
            ),
          ],
        );
      },
    );
  }
}

/// Texto pintado em [scale], com [maxWidth] já na escala da tela.
class _Scaled extends StatelessWidget {
  const _Scaled({
    required this.scale,
    required this.maxWidth,
    required this.child,
  });

  final double scale;
  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.scale(
        scale: scale,
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.max(0, maxWidth / scale)),
          child: child,
        ),
      );
}

/// Apaga o que rola por trás da barra e da área segura.
class _Veil extends StatelessWidget {
  const _Veil({required this.color, required this.strength});

  final Color color;
  final double strength;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.62, 1],
            colors: [
              color.withValues(alpha: 0.94 * strength),
              color.withValues(alpha: 0.72 * strength),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      );
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.isInBar, required this.onTap});

  final bool isInBar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const icon = SizedBox.square(
      dimension: ClubSessionMetrics.backSize,
      child: Center(
        child: Icon(
          Icons.chevron_left_rounded,
          size: 26,
          color: ClubSessionStageColors.ink,
        ),
      ),
    );
    return Tooltip(
      message: 'Voltar',
      excludeFromSemantics: true,
      child: ClubSessionPressable(
        semanticLabel: 'Voltar',
        onTap: onTap,
        // Dentro da pílula o vidro já é ela: o botão vira só um disco claro.
        child: isInBar
            ? const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ClubSessionStageColors.backInBar,
                ),
                child: icon,
              )
            : const ClubSessionGlass(
                color: ClubSessionStageColors.glass,
                child: icon,
              ),
      ),
    );
  }
}
