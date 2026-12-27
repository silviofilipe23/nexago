import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../messages/presentation/widgets/roda_composer.dart'
    show RodaMeasure;
import 'jogar_badge_pill.dart';
import 'jogar_look.dart';
import 'jogar_next_game_card.dart';
import 'jogar_pressable.dart';
import 'jogar_scroll_motion.dart';
import 'jogar_stage_photo.dart';

/// Quanto a foto continua por baixo dos cantos da superfície.
const double _photoBleed = 48;

/// Altura mínima da área de Reservar quadra. Sem próximo jogo ela ocupa o
/// lugar da faixa, e o palco fica do mesmo tamanho.
const double _doorHeightNoGame = 354;
const double _doorHeight = _doorHeightNoGame - jogarNextGameMinHeight;

/// O texto do palco cresce com a fonte do sistema até aqui; o título, que já
/// nasce grande, para antes: "Reservar" tem de caber inteiro na linha.
const double _maxTextScale = 1.5;
const double _maxTitleScale = 1.3;

/// Enquadramento da foto. Sem a faixa por cima, ela cresce e sobe.
const double _photoWidthFactor = 580 / 390;
const double _photoWidthFactorNoGame = 682 / 390;
const double _photoOffset = -34;
const double _photoOffsetNoGame = -108;

/// Palco da aba Jogar: a foto de Reservar quadra de borda a borda, por trás da
/// barra de status, com o próximo jogo e o botão em cima. Sempre escuro.
///
/// Rola mais devagar que a superfície que sobe por cima dele. Com movimento
/// reduzido, rola junto.
class JogarStage extends StatelessWidget {
  const JogarStage({
    super.key,
    required this.motion,
    required this.metrics,
    required this.photoAsset,
    required this.title,
    required this.description,
    required this.badge,
    required this.hasNextGame,
    required this.margins,
    required this.compact,
    required this.onOpenCourts,
  });

  final JogarScrollMotion motion;
  final JogarHeaderMetrics metrics;
  final String photoAsset;
  final String title;
  final String description;
  final String? badge;
  final bool hasNextGame;

  /// Laterais até a coluna de leitura (tablet, celular deitado).
  final EdgeInsets margins;

  /// Tela baixa (celular deitado): só a altura que o texto pede, sem a folga
  /// para a foto aparecer inteira.
  final bool compact;
  final VoidCallback onOpenCourts;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final photo = RepaintBoundary(
      child: JogarStagePhoto(
        asset: photoAsset,
        top: metrics.extent + (hasNextGame ? _photoOffset : _photoOffsetNoGame),
        widthFactor: hasNextGame ? _photoWidthFactor : _photoWidthFactorNoGame,
        maxHeight: hasNextGame ? 460 : 540,
      ),
    );

    return RodaMeasure(
      onHeight: motion.updateStageHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: -_photoBleed,
            child: LayoutBuilder(
              builder: (context, constraints) => AnimatedBuilder(
                animation: motion,
                child: photo,
                builder: (context, child) {
                  final height = constraints.maxHeight;
                  final pull = motion.pull;
                  final shift =
                      still ? 0.0 : motion.stageShift + motion.photoShift;
                  return Transform(
                    transform: Matrix4.translationValues(0, shift - pull, 0)
                      ..scaleByDouble(
                        pull == 0 ? 1 : (height + pull) / height,
                        pull == 0 ? 1 : (height + pull) / height,
                        1,
                        1,
                      ),
                    alignment: Alignment.topCenter,
                    child: child,
                  );
                },
              ),
            ),
          ),
          AnimatedBuilder(
            animation: motion,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, still ? 0 : motion.stageShift),
              child: child,
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: _maxTextScale,
              child: Padding(
                padding: margins.copyWith(top: metrics.extent),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasNextGame) const JogarNextGameCard(),
                    _CourtsDoor(
                      key: const Key('jogar-door-courts'),
                      title: title,
                      description: description,
                      badge: badge,
                      minHeight: compact
                          ? 0
                          : hasNextGame
                              ? _doorHeight
                              : _doorHeightNoGame,
                      onTap: onOpenCourts,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            bottom: -_photoBleed,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _StageShadePainter(
                  motion: motion,
                  capsuleTop: metrics.capsuleTop,
                  scrimHeight: metrics.scrimHeight,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A sombra que cai no palco com a rolagem e o véu atrás da cápsula. Os dois
/// ficam no palco, por baixo da superfície, para não escurecer os cards dela.
class _StageShadePainter extends CustomPainter {
  _StageShadePainter({
    required this.motion,
    required this.capsuleTop,
    required this.scrimHeight,
  }) : super(repaint: motion);

  final JogarScrollMotion motion;
  final double capsuleTop;
  final double scrimHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = motion.stageShade;
    if (shade <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = JogarLook.ground.withValues(alpha: shade),
    );

    Color veil(double alpha) =>
        JogarLook.ground.withValues(alpha: alpha * motion.condensed);
    // Preso ao alto da tela: desce no palco o tanto que ele subiu.
    final scrim = Rect.fromLTWH(0, motion.offset, size.width, scrimHeight);
    canvas.drawRect(
      scrim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Fechado até a cápsula, como o véu do cabeçalho: o próximo jogo
          // não pode aparecer de leve atrás da barra de status.
          colors: [veil(1), veil(1), veil(0)],
          stops: [0, capsuleTop / scrimHeight, 1],
        ).createShader(scrim),
    );
  }

  @override
  bool shouldRepaint(_StageShadePainter old) =>
      old.motion != motion ||
      old.capsuleTop != capsuleTop ||
      old.scrimHeight != scrimHeight;
}

/// Reservar quadra: a área da foto inteira é o toque, com o botão laranja
/// respondendo a ele.
class _CourtsDoor extends StatefulWidget {
  const _CourtsDoor({
    super.key,
    required this.title,
    required this.description,
    required this.badge,
    required this.minHeight,
    required this.onTap,
  });

  final String title;
  final String description;
  final String? badge;
  final double minHeight;
  final VoidCallback onTap;

  @override
  State<_CourtsDoor> createState() => _CourtsDoorState();
}

class _CourtsDoorState extends State<_CourtsDoor> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final badge = widget.badge;
    return Semantics(
      button: true,
      label: jogarDoorSemanticLabel(
        title: widget.title,
        description: widget.description,
        badge: badge,
      ),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: _setPressed,
          // Quem responde ao toque é o botão; uma mancha na foto toda pesaria.
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.minHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.xl,
                AppSpacing.screenH,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (badge != null)
                    JogarBadgePill(
                      label: badge,
                      color: AppColors.win,
                      dotColor: AppColors.win,
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    // Uma palavra por linha, para o título deixar o atleta da
                    // foto livre à direita.
                    widget.title.replaceFirst(' ', '\n'),
                    textScaler: MediaQuery.textScalerOf(context).clamp(
                      maxScaleFactor: _maxTitleScale,
                    ),
                    style: AppTypography.displayL.copyWith(
                      fontSize: 41,
                      height: 42 / 41,
                      letterSpacing: -1.6,
                      color: JogarLook.onPhoto,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _CourtsButton(label: widget.description, pressed: _pressed),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CourtsButton extends StatelessWidget {
  const _CourtsButton({required this.label, required this.pressed});

  final String label;
  final bool pressed;

  static const double _minHeight = 60;
  static const double _arrowSize = 44;
  static const double _pressedScale = 0.97;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: pressed && !still ? _pressedScale : 1,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      child: AnimatedContainer(
        duration: still ? Duration.zero : AppMotion.fast,
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.fromLTRB(22, 8, 8, 8),
        decoration: BoxDecoration(
          borderRadius: AppRadii.pillAll,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pressed
                ? const [AppColors.brandHover, AppColors.brandHover]
                : const [AppColors.brandHover, AppColors.brand],
            stops: const [0, 0.55],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.brand.withValues(alpha: 0.45),
              blurRadius: 34,
              spreadRadius: -8,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.titleM.copyWith(
                  fontSize: 15,
                  color: JogarLook.onBrand,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const DecoratedBox(
              decoration: BoxDecoration(
                color: JogarLook.onBrand,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: _arrowSize,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 22,
                  color: AppColors.brandHover,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
