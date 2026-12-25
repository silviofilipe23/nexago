import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_capsule.dart';
import 'ranking_dock_parts.dart';
import 'ranking_metrics.dart';
import 'ranking_row_parts.dart';

/// O pé da tela: a cápsula de quem olha e, embaixo, a ação laranja, sobre um
/// véu que apaga a lista. Fica ancorado na base; quem posiciona é o corpo.
///
/// A altura não muda quando a cápsula some: o que sobra em cima é transparente
/// e deixa o toque passar para a lista.
class RankingDock extends StatelessWidget {
  const RankingDock({
    super.key,
    required this.viewer,
    required this.action,
    required this.capsuleVisible,
    required this.bottomInset,
    required this.onAction,
    this.onCapsuleTap,
    this.busy = false,
  });

  static const double _bottomGap = 20;
  static const double _capsuleGap = 12;
  static const double _capsuleGutter = 12;

  /// Quanto o véu passa do alto da cápsula, com ela à vista.
  static const double _veilAboveCapsule = 28;

  /// Quanto o véu passa do alto do botão, com a cápsula escondida.
  static const double _veilAboveAction = 72;
  static const double _capsuleVeilRamp = 20;
  static const double _actionVeilRamp = 48;

  /// Folga entre a última linha e o alto da cápsula, no fim da rolagem.
  static const double _listGap = 36;

  static const double _hiddenDrop = 10;
  static const double _hiddenScale = 0.98;
  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = Cubic(0.2, 0.8, 0.2, 1);

  final PredictionViewerCapsule viewer;
  final PredictionRankingAction action;

  /// Falso enquanto a linha de quem olha está à vista na lista.
  final bool capsuleVisible;

  /// Área segura de baixo (ou a folga da navegação do Focus).
  final double bottomInset;
  final VoidCallback onAction;

  /// Nulo quando a cápsula não leva a lugar nenhum.
  final VoidCallback? onCapsuleTap;

  /// A ação está em curso (gerando a imagem para compartilhar).
  final bool busy;

  /// Altura que a ação ocupa a partir da base: o que a lista sempre perde.
  static double actionHeight(double bottomInset) =>
      bottomInset + _bottomGap + RankingDockAction.height + _capsuleGap;

  /// Respiro que a lista deixa no fim para a última linha passar da cápsula.
  static double clearance(double bottomInset) =>
      actionHeight(bottomInset) + RankingCapsule.height + _listGap;

  @override
  Widget build(BuildContext context) {
    final capsuleBottom = actionHeight(bottomInset);
    return SizedBox(
      height: capsuleBottom + RankingCapsule.height + _veilAboveCapsule,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: capsuleVisible ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _duration,
        curve: _curve,
        builder: (_, shown, __) => Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: shown,
                child: const RankingDockVeil(ramp: _capsuleVeilRamp),
              ),
            ),
            _fromBase(
              height: capsuleBottom - _capsuleGap + _veilAboveAction,
              child: const RankingDockVeil(ramp: _actionVeilRamp),
            ),
            _fromBase(
              bottom: bottomInset + _bottomGap,
              child: _inset(RankingMetrics.gutter, _action()),
            ),
            _fromBase(
              bottom: capsuleBottom,
              child: _inset(_capsuleGutter, _capsule(shown)),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _fromBase({
    required Widget child,
    double bottom = 0,
    double? height,
  }) => Positioned(
    left: 0,
    right: 0,
    bottom: bottom,
    height: height,
    child: child,
  );

  static Widget _inset(double gutter, Widget child) => RankingRowWidth(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    ),
  );

  Widget _action() =>
      RankingDockAction(label: action.label, busy: busy, onTap: onAction);

  Widget _capsule(double shown) => IgnorePointer(
    ignoring: !capsuleVisible,
    child: ExcludeSemantics(
      excluding: !capsuleVisible,
      child: Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, _hiddenDrop * (1 - shown)),
          child: Transform.scale(
            scale: _hiddenScale + (1 - _hiddenScale) * shown,
            child: RankingCapsule(viewer: viewer, onTap: onCapsuleTap),
          ),
        ),
      ),
    ),
  );
}
