import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_enrolled/album_pressable.dart';
import 'ranking_avatar.dart';
import 'ranking_palette.dart';
import 'ranking_row_parts.dart';

/// Uma linha da classificação. A altura vem de fora: quem monta a lista
/// precisa saber onde cada linha está sem medir texto.
class RankingRowTile extends StatefulWidget {
  const RankingRowTile({
    super.key,
    required this.row,
    required this.onTap,
    required this.takeFlash,
  });

  final PredictionRankingRow row;
  final VoidCallback onTap;

  /// Diz se há um clarão esperando por esta linha, e o consome.
  final bool Function() takeFlash;

  @override
  State<RankingRowTile> createState() => _RankingRowTileState();
}

class _RankingRowTileState extends State<RankingRowTile>
    with SingleTickerProviderStateMixin {
  static const Duration _flashDuration = Duration(milliseconds: 900);

  /// O clarão fica aceso nesta parte do tempo e apaga no resto.
  static const double _flashHold = 0.4;
  static const double _sideGap = 8;
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(16));

  /// Parado em 1: fundo normal da linha.
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: _flashDuration,
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _flash,
    curve: const Interval(_flashHold, 1, curve: Curves.easeOut),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _flashIfAsked();
  }

  @override
  void didUpdateWidget(RankingRowTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    _flashIfAsked();
  }

  void _flashIfAsked() {
    if (!widget.takeFlash()) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _flash.forward(from: 0);
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rest = widget.row.isViewer
        ? RankingPalette.viewerRow
        : RankingPalette.viewerRow.withValues(alpha: 0);
    return RankingRowWidth(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _sideGap),
        child: AlbumPressable(
          semanticLabel: widget.row.semanticLabel,
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _fade,
            child: _RowContent(row: widget.row),
            builder: (_, child) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _radius,
                color: Color.lerp(RankingPalette.flash, rest, _fade.value),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _RowContent extends StatelessWidget {
  const _RowContent({required this.row});

  static const double _padding = 12;
  static const double _gap = 10;
  static const double _avatarSize = 44;
  static const double _pointsSize = 20;

  final PredictionRankingRow row;

  @override
  Widget build(BuildContext context) {
    final support = row.isViewer
        ? RankingPalette.viewerSoftInk
        : RankingPalette.softInk;
    return Container(
      // Ocupa a altura toda da linha: o fundo e o toque vão até a margem.
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: _padding),
      child: Row(
        children: [
          _RankColumn(rank: row.rank, delta: row.delta),
          const SizedBox(width: _gap),
          RankingAvatar(person: row.person, size: _avatarSize),
          const SizedBox(width: _gap),
          Expanded(child: _body(support)),
        ],
      ),
    );
  }

  /// A nota de empate corre por baixo dos pontos: em tela estreita ou letra
  /// grande ela não caberia só na coluna do nome.
  Widget _body(Color support) {
    final tieNote = row.tieNote;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _identity(support)),
            const SizedBox(width: _gap),
            RankingRowPoints(
              points: row.points,
              unit: row.pointsUnit,
              size: _pointsSize,
              unitColor: support,
            ),
          ],
        ),
        if (tieNote != null)
          RankingRowSupport(
            tieNote,
            color: RankingPalette.ink,
            weight: FontWeight.w600,
          ),
      ],
    );
  }

  Widget _identity(Color support) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(
            child: RankingRowName(row.person.name, strong: row.isViewer),
          ),
          if (row.isViewer) const _ViewerTag(),
        ],
      ),
      RankingRowSupport(row.supportLine, color: support),
    ],
  );
}

/// Posição e, embaixo, quanto ela mudou. A largura é fixa para os rostos
/// ficarem alinhados: número comprido encolhe em vez de empurrar.
class _RankColumn extends StatelessWidget {
  const _RankColumn({required this.rank, required this.delta});

  static const double _width = 34;
  static const double _size = 16;
  static const double _line = 20;

  final int rank;
  final int? delta;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _width,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: '$rank',
              children: [
                TextSpan(
                  text: 'º',
                  style: rankingRowText(
                    size: _size,
                    line: _line,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            style: rankingRowMono(size: _size, line: _line),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RankingRowMove(
            delta: delta,
            label: '${delta?.abs() ?? ''}',
            mono: true,
          ),
        ),
      ],
    ),
  );
}

class _ViewerTag extends StatelessWidget {
  const _ViewerTag();

  static const double _gap = 8;
  static const double _padding = 9;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: _gap),
    child: DecoratedBox(
      decoration: const ShapeDecoration(
        color: RankingPalette.contrast,
        shape: StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _padding),
        child: Text(
          'você',
          maxLines: 1,
          style: rankingRowText(
            size: 13,
            line: 20,
            weight: FontWeight.w700,
            color: RankingPalette.onContrast,
          ),
        ),
      ),
    ),
  );
}
