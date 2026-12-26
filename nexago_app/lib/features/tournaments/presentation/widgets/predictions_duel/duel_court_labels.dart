import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_court_motion.dart';
import 'duel_palette.dart';

/// "Ao vivo", presa no meio da rede.
class DuelLiveTag extends StatelessWidget {
  const DuelLiveTag({super.key, required this.scale, this.isCompact = false});

  static const double _smallestText = 10;

  /// Maior que isto, a etiqueta cobriria os nomes acima da rede.
  static const double _maxTextScale = 1.15;
  static const double _maxCompactTextScale = 1;

  final double scale;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final textSize = 13 * scale;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: RankingPalette.ground,
        borderRadius: AppRadii.pillAll,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 14 * scale,
          vertical: 5 * scale,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8 * scale,
              height: 8 * scale,
              decoration: const BoxDecoration(
                color: DuelPalette.live,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: 7 * scale),
            Text(
              'Ao vivo',
              maxLines: 1,
              textScaler: MediaQuery.textScalerOf(context).clamp(
                maxScaleFactor: isCompact
                    ? _maxCompactTextScale
                    : _maxTextScale,
              ),
              style: AppTypography.soraRegular(
                fontSize: textSize < _smallestText ? _smallestText : textSize,
                color: RankingPalette.ink,
                height: 20 / 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Seu palpite", sob a bola pousada: entra subindo. Decorativa, o lado da
/// quadra já diz isso na leitura de tela.
class DuelPickLabel extends StatelessWidget {
  const DuelPickLabel({
    super.key,
    required this.scale,
    required this.widthScale,
    required this.duration,
  });

  static const double _smallestText = 10;
  static const double _rise = 10;

  /// O vão entre os dois parceiros, no desenho de 390 de largura.
  static const double _width = 54;

  final double scale;
  final double widthScale;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final textSize = 13 * scale;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: duration,
          curve: DuelCourtMotion.netCurve,
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, _rise * (1 - t)),
              child: child,
            ),
          ),
          child: SizedBox(
            width: _width * widthScale,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Seu\npalpite',
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: textSize < _smallestText ? _smallestText : textSize,
                  color: DuelPalette.onPick,
                  height: 16 / 13,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O rodapé dourado da final: quanto vale acertar.
class DuelFinalFooter extends StatelessWidget {
  const DuelFinalFooter({
    super.key,
    required this.points,
    required this.isShort,
  });

  static const int _gamePoints = 1;
  static const double _number = 52;
  static const double _shortNumber = 20;
  static const EdgeInsets _padding = EdgeInsets.symmetric(horizontal: 12);

  final int points;

  /// Quadra baixa: uma linha só, sem a conta do bônus.
  final bool isShort;

  @override
  Widget build(BuildContext context) {
    final bonus = points - _gamePoints;
    return MergeSemantics(
      child: Padding(
        padding: _padding,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$points',
                textScaler: TextScaler.noScaling,
                style: AppTypography.mono(
                  fontSize: isShort ? _shortNumber : _number,
                  color: DuelPalette.onPick,
                  height: isShort ? 1 : 56 / 52,
                  letterSpacing: isShort ? 0 : -2,
                ),
              ),
              SizedBox(width: isShort ? 6 : 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'pontos para quem acertar',
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: DuelPalette.onPick,
                      height: 20 / 16,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (bonus > 0 && !isShort)
                    Text(
                      '$_gamePoints do jogo e $bonus de campeão',
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DuelPalette.onPick,
                        height: 18 / 13,
                        letterSpacing: -0.2,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
