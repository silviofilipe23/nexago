import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../palco/palco_look.dart';
import 'trial_card_type.dart';
import 'trial_scroll_fade.dart';
import 'trial_sheet_look.dart';
import 'trial_week_rail.dart';

/// O corpo alto da folha: cartões e endereço em cima, controles no pé. Com
/// espaço, tem a altura do conteúdo; sem ele, os controles ficam presos e o de
/// cima rola; na tela muito baixa, só o último bloco fica preso.
class TrialSheetBody extends StatelessWidget {
  const TrialSheetBody({
    super.key,
    required this.stage,
    required this.info,
    required this.foot,
    required this.middle,
    this.pinMiddle = true,
    this.round = 0,
  });

  /// Recebe se quem rola é a folha.
  final Widget Function(BuildContext context, {required bool flowing}) stage;
  final Widget info;

  /// Régua das semanas ou, na marcada, os atalhos.
  final Widget middle;

  /// Na tela apertada, [middle] continua à vista enquanto couber um cartão.
  final bool pinMiddle;

  /// Quando muda, a folha volta ao alto: há recado novo lá.
  final int round;

  /// Doca, ou o pé da marcada.
  final Widget foot;

  /// Endereço e observação, uma linha cada, no tamanho do desenho.
  static const double _infoGuess = 40;
  static const double _footGuess = 72;

  /// O menor espaço em que ainda se lê um cartão com a régua presa.
  static const double _leastStage = 190;

  /// Do alto da régua ao fim da doca, no tamanho do desenho.
  static double controlsHeight(BuildContext context) =>
      TrialWeekRail.heightOf(context) + TrialSheetLook.dockGap + _footGuess;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      TrialSheetLook.minBottom,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final controls = controlsHeight(context) * math.max(1, scale / 1.3);
        final room = constraints.maxHeight - bottom - controls;
        final wanted = TrialCardType.of(context).stage +
            2 * TrialSheetLook.blockGap +
            _infoGuess * scale;
        final flowing = room < wanted;
        final middleScrolls = flowing && (!pinMiddle || room < _leastStage);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: TrialScrollFade(
                child: SingleChildScrollView(
                  key: ValueKey(round),
                  primary: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: TrialSheetLook.gutter,
                        ),
                        child: stage(context, flowing: flowing),
                      ),
                      const SizedBox(height: TrialSheetLook.blockGap),
                      info,
                      const SizedBox(height: TrialSheetLook.blockGap),
                      if (middleScrolls) middle,
                    ],
                  ),
                ),
              ),
            ),
            if (!middleScrolls) middle,
            const SizedBox(height: TrialSheetLook.dockGap),
            Padding(
              padding: EdgeInsets.fromLTRB(
                TrialSheetLook.gutter,
                0,
                TrialSheetLook.gutter,
                bottom,
              ),
              child: foot,
            ),
          ],
        );
      },
    );
  }
}

/// Esqueleto no lugar dos cartões, da régua e da doca, do tamanho deles.
class TrialSkeletonBody extends StatelessWidget {
  const TrialSkeletonBody({super.key, required this.info, this.notice});

  final Widget info;

  /// Faixa sob os cartões: por que se está carregando de novo.
  final Widget? notice;

  static const double _dock = 72;

  @override
  Widget build(BuildContext context) => TrialSheetBody(
        stage: (context, {required flowing}) => _stage(context, flowing),
        info: info,
        middle: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TrialSheetLook.gutter,
          ),
          child: _Block(
            height: TrialWeekRail.heightOf(context),
            radius: PalcoLook.cardRadius,
          ),
        ),
        foot: const _Block(height: _dock, radius: PalcoLook.dockRadius),
      );

  Widget _stage(BuildContext context, bool flowing) {
    final type = TrialCardType.of(context);
    final notice = this.notice;
    Widget cards(double? height) => Semantics(
          container: true,
          liveRegion: true,
          label: 'Carregando horários',
          child: _Block(height: height, radius: TrialSheetLook.cardRadius),
        );
    if (notice == null) return cards(type.stage);
    return SizedBox(
      height: flowing ? null : type.stage,
      child: Column(
        mainAxisSize: flowing ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (flowing) cards(type.medium) else Expanded(child: cards(null)),
          const SizedBox(height: TrialSheetLook.cardGap),
          notice,
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.height, required this.radius});

  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: TrialSheetLook.skeleton(context),
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      );
}
