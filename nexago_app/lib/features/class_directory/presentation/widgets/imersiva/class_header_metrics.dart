import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/jogar/widgets/jogar_scroll_motion.dart'
    show JogarHeaderMetrics;

/// Onde ficam as peças do topo de Aulas e treinos e o que a rolagem faz com
/// elas. Tudo sai do deslocamento, nada anda por tempo.
@immutable
class ClassHeaderMetrics {
  const ClassHeaderMetrics({
    required this.safeTop,
    required this.scaler,
    required this.margins,
    required this.chipRows,
    required this.short,
  });

  final double safeTop;

  /// Já com o teto de [maxTextScale].
  final TextScaler scaler;

  /// Laterais até a coluna de leitura (tablet, celular deitado).
  final EdgeInsets margins;

  /// Linhas de chips sob o segmentado: esportes (quando há mais de um) e os
  /// filtros rápidos.
  final int chipRows;

  /// Tela baixa (celular deitado): só o segmentado fica preso, senão os
  /// filtros tomariam metade dela.
  final bool short;

  /// O topo tem altura contada: acima disto o texto dele para de crescer.
  static const double maxTextScale = JogarHeaderMetrics.maxTextScale;

  static const double backSize = 44;
  static const double titleSize = 38;
  static const double condensedTitleSize = 17.5;
  static const double subtitleSize = 11.5;
  static const double segmentsHeight = 46;
  static const double rowsGap = 4;
  static const double rowHeight = 44;

  /// O vidro passa um pouco dos filtros.
  static const double _overhang = 2;

  /// Só com o segmentado preso: para antes da primeira linha de chips.
  static const double _shortOverhang = 7;

  /// Rolagem em que a barra de vidro se forma, até o segmentado encostar.
  static const double _glassDistance = 47;

  double get backTop => math.max(safeTop, 12);
  double get _backCenter => backTop + backSize / 2;

  double get titleTop => backTop + 83;
  double get titleLine => scaler.scale(titleSize) * 46 / titleSize;
  double get subtitleTop => titleTop + titleLine + 3;
  double get _subtitleLine => scaler.scale(subtitleSize) * 16 / subtitleSize;

  /// Onde os filtros nascem e onde encostam.
  double get filtersTop => subtitleTop + _subtitleLine + 15;
  double get pinnedTop => backTop + backSize + 8;
  double get _filtersHeight => segmentsHeight + rowsGap + rowHeight * chipRows;
  double get _filtersTravel => filtersTop - pinnedTop;

  /// A foto passa um pouco do fim dos filtros, já desfeita no fundo.
  double get photoHeight => filtersTop + 168;

  double get openExtent => filtersTop + _filtersHeight + _overhang;
  double get pinnedExtent =>
      pinnedTop +
      (short ? segmentsHeight + _shortOverhang : _filtersHeight + _overhang);

  /// Quanto rola até o topo ficar do menor tamanho.
  double get collapse => openExtent - pinnedExtent;

  /// Quanto o título sobe até o meio do voltar.
  double get titleTravel => titleTop + titleLine / 2 - _backCenter;

  /// 0 = título grande sobre a foto; 1 = na barra. Sobe na velocidade do
  /// conteúdo.
  double condensed(double offset) => (offset / titleTravel).clamp(0, 1);

  /// O título sai da frente do voltar antes de subir.
  double aside(double offset) => (offset / 34).clamp(0, 1);

  /// 0 = sem barra; 1 = vidro cheio, com os filtros encostados.
  double glass(double offset) =>
      ((offset - _filtersTravel + _glassDistance) / _glassDistance).clamp(0, 1);

  /// Onde o segmentado está com o topo encolhido em [shrink].
  double filtersTopAt(double shrink) =>
      math.max(pinnedTop, filtersTop - shrink);

  @override
  bool operator ==(Object other) =>
      other is ClassHeaderMetrics &&
      other.safeTop == safeTop &&
      other.scaler == scaler &&
      other.margins == margins &&
      other.chipRows == chipRows &&
      other.short == short;

  @override
  int get hashCode => Object.hash(safeTop, scaler, margins, chipRows, short);
}

/// Deslocamento da lista, 0 antes do primeiro layout. Negativo enquanto ela é
/// puxada para baixo do topo.
double classScrollOffset(ScrollController controller) =>
    controller.hasClients && controller.position.hasPixels
        ? controller.offset
        : 0;
