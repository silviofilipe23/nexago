import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_look.dart';

/// Quanto o texto das cartas está maior que o do desenho.
double evolutionTextRatio(BuildContext context) {
  const px = 20.0;
  return math.max(
    1,
    MediaQuery.textScalerOf(context).scale(ClassTicketText.size(px)) / px,
  );
}

/// As medidas da pilha para a tela e a quantidade de cartas.
@immutable
class EvolutionPileMetrics {
  const EvolutionPileMetrics._({
    required this.width,
    required this.edge,
    required this.card,
    required this.openCard,
    required this.height,
    required this.scrolls,
    required this.ratio,
  });

  /// [height] é o que sobra para a pilha.
  factory EvolutionPileMetrics.fit({
    required double width,
    required double height,
    required int count,
    required double ratio,
  }) {
    final behind = count - 1;
    final minEdge = (EvolutionLook.minTarget * ratio).ceilToDouble();
    final edge = behind == 0
        ? 0.0
        : ((height - _card * ratio) / behind)
              .clamp(minEdge, math.max(minEdge, _maxEdge))
              .floorToDouble();
    final scrolls = height - edge * behind < _minCard * ratio;
    final total = scrolls ? _scrollCard * ratio + edge * behind : height;
    return EvolutionPileMetrics._(
      width: width,
      edge: edge,
      card: total - edge * behind,
      openCard: total - openEdge * behind,
      height: total,
      scrolls: scrolls,
      ratio: ratio,
    );
  }

  final double width;

  /// A borda de cada carta de trás, que é um alvo de toque.
  final double edge;

  /// A altura da carta na pilha, e a da frente aberta.
  final double card;
  final double openCard;
  final double height;

  /// Não coube: a tela rola, e a carta só se joga para os lados.
  final bool scrolls;
  final double ratio;

  /// A borda das cartas de trás com a da frente aberta.
  static const double openEdge = 5;

  static const double _card = 348;
  static const double _minCard = 210;
  static const double _scrollCard = 264;
  static const double _maxEdge = 60;
}

/// Onde fica cada coisa na frente de uma carta. Pura, para a carta abrir de
/// uma medida à outra.
@immutable
class EvolutionCardLayout {
  const EvolutionCardLayout._({
    required this.titleTop,
    required this.titleHeight,
    required this.numberTop,
    required this.numberSize,
    required this.sideTop,
    required this.sideLeft,
    required this.steps,
    required this.valueSize,
  });

  factory EvolutionCardLayout.of({
    required double width,
    required double height,
    required bool isOpen,
    required double ratio,
    required List<EvolutionPoint> points,
    required bool isWide,
  }) {
    final extra = (ratio - 1) * _textGrowth;
    final spare = math.max(0.0, height - _regular * ratio);
    final isLow = !isOpen && height < _low * ratio;
    final top =
        extra +
        (isOpen
            ? 120
            : isLow
            ? 82
            : 110 + math.min(20.0, spare * 0.25));
    // A nota deixa lugar para o nome ao lado; "10,0" é mais larga.
    final widest = (width - _sideRoom) / (isWide ? _wideAspect : _aspect);
    final size = isOpen
        ? ((height - extra - 318) / EvolutionLook.posterLine)
              .clamp(70.0, 148.0)
              .toDouble()
        : math.min(widest, isLow ? 70.0 : math.min(124.0, 86 + spare * 0.45));
    final drawn = isOpen && isWide ? size * 0.82 : size;
    final line = drawn * EvolutionLook.posterLine;
    final side = _side * ratio;
    final sideTop = isOpen
        ? top + line + 28
        : isLow
        ? top + 6
        : top + line / 2 - side / 2 - 6;
    final numberEnd = top + line + (isOpen ? 8 : 0);
    final sideEnd = sideTop + side + 2;
    return EvolutionCardLayout._(
      titleTop: 22 + 16 * ratio,
      titleHeight: top - 26 - 16 * ratio,
      numberTop: top,
      numberSize: drawn,
      sideTop: sideTop,
      sideLeft: isOpen
          ? EvolutionLook.inset
          : EvolutionLook.inset + 10 + drawn * (isWide ? _wideAspect : _aspect),
      steps: _stairs(
        points,
        floor: (isOpen ? 60 : 36) * ratio,
        unit: isOpen ? 34 : 15,
        // O que está em cima de cada metade da carta.
        leftRoom: height - (isOpen ? sideEnd : numberEnd) - 28 * ratio,
        rightRoom: height - (isOpen ? numberEnd : sideEnd) - 28 * ratio,
      ),
      valueSize: isOpen ? 15 : 12,
    );
  }

  final double titleTop;
  final double titleHeight;
  final double numberTop;
  final double numberSize;

  /// O nome do fundamento e quanto mudou.
  final double sideTop;
  final double sideLeft;

  /// A altura do degrau de cada mês.
  final List<double> steps;
  final double valueSize;

  static const double _regular = 268;
  static const double _low = 240;
  static const double _textGrowth = 60;
  static const double _side = 40;
  static const double _sideRoom = 138;

  /// A largura da nota em corpos dela: "5,5" e "10,0".
  static const double _aspect = 1.6;
  static const double _wideAspect = 2.3;

  /// O menor degrau de meio ponto.
  static const double _minUnit = 2;

  /// Do menor mês, no [floor], subindo [unit] por meio ponto, sem encostar no
  /// que está em cima.
  static List<double> _stairs(
    List<EvolutionPoint> points, {
    required double floor,
    required double unit,
    required double leftRoom,
    required double rightRoom,
  }) {
    if (points.isEmpty) return const [];
    final lowest = points.map((p) => p.score).reduce(math.min);
    var fit = unit;
    for (final (i, p) in points.indexed) {
      final halves = (p.score - lowest) * 2;
      if (halves <= 0) continue;
      final isLeft = (i + 0.5) / points.length < _leftShare;
      fit = math.min(fit, ((isLeft ? leftRoom : rightRoom) - floor) / halves);
    }
    fit = math.max(_minUnit, fit);
    return [for (final p in points) floor + (p.score - lowest) * 2 * fit];
  }

  static const double _leftShare = 0.53;

  /// A frase guarda o tamanho da carta fechada: abrir não a reescreve.
  static EvolutionCardLayout lerp(
    EvolutionCardLayout a,
    EvolutionCardLayout b,
    double t,
  ) {
    if (t <= 0) return a;
    double mix(double x, double y) => lerpDouble(x, y, t)!;
    return EvolutionCardLayout._(
      titleTop: mix(a.titleTop, b.titleTop),
      titleHeight: a.titleHeight,
      numberTop: mix(a.numberTop, b.numberTop),
      numberSize: mix(a.numberSize, b.numberSize),
      sideTop: mix(a.sideTop, b.sideTop),
      sideLeft: mix(a.sideLeft, b.sideLeft),
      steps: [for (final (i, h) in a.steps.indexed) mix(h, b.steps[i])],
      valueSize: mix(a.valueSize, b.valueSize),
    );
  }
}
