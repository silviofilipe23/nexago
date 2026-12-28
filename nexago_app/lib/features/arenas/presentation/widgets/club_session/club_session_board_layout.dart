import 'package:flutter/widgets.dart';

/// Onde cada vaga cai no tabuleiro. Só aritmética.
///
/// No celular são sempre 4 colunas e a célula acompanha a largura; em tela
/// larga entram colunas em vez de esticar a célula.
@immutable
class ClubBoardLayout {
  const ClubBoardLayout({
    required this.width,
    required this.count,
    required this.labelHeight,
  });

  static const double wellSize = 66;
  static const double wellTop = 2;
  static const double labelTop = 73;
  static const double columnGap = 6;
  static const double rowGap = 5;
  static const double _minWideCell = 80;

  final double width;
  final int count;

  /// Altura do nome embaixo da vaga, já na escala de texto do aparelho.
  final double labelHeight;

  int get columns {
    for (final n in const [8, 6]) {
      if (width >= n * _minWideCell + (n - 1) * columnGap) return n;
    }
    return 4;
  }

  int get rows => (count / columns).ceil();
  double get cellWidth => (width - (columns - 1) * columnGap) / columns;
  double get cellHeight => labelTop + labelHeight;
  double get height =>
      rows == 0 ? 0 : rows * cellHeight + (rows - 1) * rowGap;

  int columnOf(int index) => index % columns;
  int rowOf(int index) => index ~/ columns;

  Rect cellAt(int index) => Rect.fromLTWH(
        columnOf(index) * (cellWidth + columnGap),
        rowOf(index) * (cellHeight + rowGap),
        cellWidth,
        cellHeight,
      );

  /// Distância em células, para a onda que sai da ficha que caiu.
  double distance(int a, int b) => Offset(
        (columnOf(a) - columnOf(b)).toDouble(),
        (rowOf(a) - rowOf(b)).toDouble(),
      ).distance;
}
