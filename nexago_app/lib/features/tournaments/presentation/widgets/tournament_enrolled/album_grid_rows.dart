import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../../../../core/layout/nexa_breakpoints.dart';
import '../../../../../core/theme/app_spacing.dart';
import 'album_tile_motion.dart';

/// Medidas comuns às grades do Álbum (inscrições, atletas e busca).
abstract final class AlbumGridLayout {
  static const double gap = 8;

  /// Em tela larga o conteúdo para aqui e fica no centro: a coluna de leitura
  /// do app menos a margem da tela, a mesma medida do cabeçalho, da barra e da
  /// base.
  static const double maxContentWidth =
      NexaBreakpoints.readableContentWidth - 2 * AppSpacing.screenH;
  static const double maxTileWidth = 200;
  static const int minTileColumns = 2;

  /// Cabe "Intermediário" sem quebrar a palavra, na fonte normal do app.
  static const double minPersonWidth = 100;
  static const double _probeFontSize = 15;
  static const double _appScale = 0.9;

  static double sideMargin(double width) =>
      math.max(AppSpacing.screenH, (width - maxContentWidth) / 2);

  static double contentWidth(double width) => width - 2 * sideMargin(width);

  /// Duas no telefone; em tela larga, quantas forem precisas para o bloco não
  /// passar de [maxTileWidth].
  static int tileColumns(double width) => math.max(
    minTileColumns,
    ((contentWidth(width) + gap) / (maxTileWidth + gap)).ceil(),
  );

  /// Quanto a pessoa aumentou a fonte nos ajustes do aparelho (1 = normal).
  static double enlargedBy(BuildContext context) => math.max(
    1,
    MediaQuery.textScalerOf(context).scale(_probeFontSize) /
        (_probeFontSize * _appScale),
  );

  /// Três no telefone; menos quando a fonte está aumentada ([enlargedBy]).
  static int personColumns(double width, double enlargedBy) => math.max(
    1,
    ((contentWidth(width) + gap) / (minPersonWidth * enlargedBy + gap)).floor(),
  );
}

/// Onde um item caiu: a posição dele na lista e a coluna.
typedef AlbumCell = ({int order, int column});

/// Distribui os itens em linhas de [columns]. Item largo toma a linha toda, e
/// o buraco que ele deixa antes é preenchido pelo próximo item estreito.
List<List<AlbumCell>> packAlbumRows({
  required int count,
  required int columns,
  bool Function(int order)? isWide,
}) {
  final rows = <List<AlbumCell>>[];
  List<AlbumCell>? hole;
  for (var order = 0; order < count; order++) {
    if (isWide?.call(order) ?? false) {
      rows.add([(order: order, column: 0)]);
      continue;
    }
    final row = hole ?? <AlbumCell>[];
    if (hole == null) rows.add(row);
    row.add((order: order, column: row.length));
    hole = row.length < columns ? row : null;
  }
  return rows;
}

/// Uma linha da grade. Com [equalHeight], todos os blocos ficam da altura do
/// mais alto.
class AlbumGridRow extends StatelessWidget {
  const AlbumGridRow({
    super.key,
    required this.columns,
    required this.children,
    this.isWide = false,
    this.equalHeight = true,
  });

  final int columns;
  final List<Widget> children;

  /// Um item só, na largura toda.
  final bool isWide;
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return SizedBox(width: double.infinity, child: children.single);
    }
    final row = Row(
      crossAxisAlignment: equalHeight
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        for (var column = 0; column < columns; column++) ...[
          if (column > 0) const SizedBox(width: AlbumGridLayout.gap),
          Expanded(
            child: column < children.length
                ? children[column]
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
    return equalHeight ? IntrinsicHeight(child: row) : row;
  }
}

/// Centraliza a grade e entrega a largura da tela a [builder], que só roda de
/// novo quando essa largura muda (e não a cada ponto de rolagem).
class AlbumGridFrame extends StatelessWidget {
  const AlbumGridFrame({super.key, required this.builder});

  final Widget Function(double width) builder;

  @override
  Widget build(BuildContext context) {
    ({double width, Widget sliver})? built;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final last = built;
        if (last != null && last.width == width) return last.sliver;
        final sliver = SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AlbumGridLayout.sideMargin(width),
          ),
          sliver: builder(width),
        );
        built = (width: width, sliver: sliver);
        return sliver;
      },
    );
  }
}

/// Lista preguiçosa das linhas. Enquanto os blocos deslizam, a linha do bloco
/// aberto é pintada por cima e nada some por estar fora do lugar final.
class SliverAlbumRows extends SliverMultiBoxAdaptorWidget {
  const SliverAlbumRows({
    super.key,
    required super.delegate,
    required this.motion,
    this.liftedRow,
  });

  final AlbumTileMotion motion;
  final int? liftedRow;

  @override
  RenderSliverAlbumRows createRenderObject(BuildContext context) =>
      RenderSliverAlbumRows(
        childManager: context as SliverMultiBoxAdaptorElement,
        motion: motion,
        liftedRow: liftedRow,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverAlbumRows renderObject,
  ) {
    renderObject
      ..motion = motion
      ..liftedRow = liftedRow;
  }
}

class RenderSliverAlbumRows extends RenderSliverList {
  RenderSliverAlbumRows({
    required super.childManager,
    required this.motion,
    required int? liftedRow,
  }) : _liftedRow = liftedRow;

  AlbumTileMotion motion;

  int? _liftedRow;
  set liftedRow(int? value) {
    if (value == _liftedRow) return;
    _liftedRow = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!motion.isRunning) {
      super.paint(context, offset);
      return;
    }
    RenderBox? lifted;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      if (indexOf(row) == _liftedRow) {
        lifted = row;
      } else {
        _paintRow(context, offset, row);
      }
    }
    if (lifted != null) _paintRow(context, offset, lifted);
  }

  void _paintRow(PaintingContext context, Offset offset, RenderBox row) =>
      context.paintChild(row, offset + Offset(0, childMainAxisPosition(row)));
}
