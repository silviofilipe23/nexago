import 'dart:ui' show lerpDouble;

import '../../../domain/podium/tournament_podium_view.dart';

/// Medidas do palco, tiradas do protótipo em 390 de largura.
abstract final class PodiumStageMetrics {
  static const double referenceWidth = 390;

  /// Altura do conteúdo do topo da tela (voltar + título), que flutua sobre o
  /// palco: os nomes nunca sobem até ele.
  static const double topBarReserve = 60;

  static const double fullTeam = 412;
  static const double fullIndividual = 484;
  static const double fullFinalists = 492;

  /// Sem finalistas não há avatares em cima do bloco: o palco é mais baixo.
  static const double fullOpen = 330;
  static const double collapsed = 158;

  /// Espessura do tampo visto de cima.
  static const double lidHeight = 18;

  /// Quanto os avatares entram no tampo: ficam apoiados no meio dele.
  static const double feetInset = 10;

  static const double crowdCollapsedScale = 0.5;
  static const double notchWidth = 20;
  static const double notchHeight = 7;

  static double expandedHeightOf(PodiumCategoryView category) {
    if (category.steps.isNotEmpty) {
      return category.isIndividual ? fullIndividual : fullTeam;
    }
    return category.finalists.isEmpty ? fullOpen : fullFinalists;
  }

  static double mix(double a, double b, double t) => lerpDouble(a, b, t)!;

  /// Avatares e textos só encolhem em tela estreita; em tela larga crescem as
  /// larguras dos blocos, não os rostos.
  static double contentUnit(double width) =>
      (width / referenceWidth).clamp(0.0, 1.0);

  /// Os nomes somem no primeiro terço do encolhimento.
  static double nameOpacity(double collapse) =>
      (1 - collapse * 3).clamp(0.0, 1.0);

  static double crowdScale(double collapse) =>
      mix(1, crowdCollapsedScale, collapse);
}

/// Lugar de um bloco no palco (largura de referência) e o chanfro do tampo de
/// cada lado: o lado encostado no vizinho mais alto é reto.
class PodiumStepSlot {
  const PodiumStepSlot({
    required this.left,
    required this.width,
    required this.bevelLeft,
    required this.bevelRight,
  });

  final double left;
  final double width;
  final double bevelLeft;
  final double bevelRight;

  double get center => left + width / 2;

  static const _three = [
    PodiumStepSlot(left: 124, width: 142, bevelLeft: 12, bevelRight: 12),
    PodiumStepSlot(left: 0, width: 124, bevelLeft: 16, bevelRight: 0),
    PodiumStepSlot(left: 266, width: 124, bevelLeft: 0, bevelRight: 16),
  ];

  static const _two = [
    PodiumStepSlot(left: 184, width: 206, bevelLeft: 0, bevelRight: 16),
    PodiumStepSlot(left: 0, width: 184, bevelLeft: 16, bevelRight: 0),
  ];

  /// Sem 3º lugar os dois blocos dividem a largura toda.
  static PodiumStepSlot of(int place, PodiumCategoryView category) {
    final isPair =
        category.stepAt(3) == null &&
        category.stepAt(1) != null &&
        category.stepAt(2) != null;
    return (isPair ? _two : _three)[place - 1];
  }
}

/// Tamanhos de um degrau com o palco inteiro (o que encolhe tem o par
/// `collapsed*`).
class PodiumStepSizes {
  const PodiumStepSizes._({
    required this.height,
    required this.collapsedHeight,
    required this.numeral,
    required this.collapsedNumeral,
    required this.avatar,
    required this.initials,
    required this.name,
    required this.nameLine,
  });

  static const _individualNumeralFactor = 1.16;
  static const _heights = [208.0, 154.0, 108.0];
  static const _individualExtra = [72.0, 50.0, 32.0];
  static const _collapsedHeights = [66.0, 56.0, 47.0];
  static const _numerals = [124.0, 92.0, 64.0];
  static const _collapsedNumerals = [34.0, 28.0, 20.0];

  /// A partir de três atletas os rostos vão em grade.
  static const gridFrom = 3;

  final double height;
  final double collapsedHeight;
  final double numeral;
  final double collapsedNumeral;
  final double avatar;
  final double initials;
  final double name;

  /// Altura da linha do nome.
  final double nameLine;

  factory PodiumStepSizes.of(PodiumStepView step, {required bool individual}) {
    final i = step.place - 1;
    final isFirst = step.place == 1;
    final isGrid = step.athletes.length >= gridFrom;
    return PodiumStepSizes._(
      height: _heights[i] + (individual ? _individualExtra[i] : 0),
      collapsedHeight: _collapsedHeights[i],
      numeral: _numerals[i] * (individual ? _individualNumeralFactor : 1),
      collapsedNumeral: _collapsedNumerals[i],
      avatar: switch ((isGrid, individual)) {
        (true, _) => isFirst ? 40 : 36,
        (_, true) => isFirst ? 92 : 68,
        _ => isFirst ? 60 : 48,
      },
      initials: isGrid ? 12 : (isFirst ? 17 : 14),
      name: isFirst ? 16 : 13,
      nameLine: isFirst ? 20 : 18,
    );
  }

  double heightAt(double collapse) =>
      PodiumStageMetrics.mix(height, collapsedHeight, collapse);

  double numeralAt(double collapse) =>
      PodiumStageMetrics.mix(numeral, collapsedNumeral, collapse);
}
