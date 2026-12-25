import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_follow_button.dart';

/// Uma linha da lista: número e lugar, os dois nomes com as parciais, hora e
/// fase, e o sino nas agendadas.
class ScoreboardSheetRow extends StatelessWidget {
  const ScoreboardSheetRow({
    super.key,
    required this.row,
    required this.isFirst,
    required this.onTap,
    required this.onToggleFollow,
  });

  /// A primeira do grupo não tem fio em cima.
  final bool isFirst;
  final ScoreboardRow row;
  final VoidCallback onTap;
  final VoidCallback onToggleFollow;

  static const _sideMargin = 20.0;
  static const _numberWidth = 68.0;
  static const _followTap = 52.0;
  static const _followMargin = 8.0;

  bool get _isPending => row.state == ScoreboardMatchState.pending;
  double get _minHeight => _isPending ? 50 : 58;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final follow = row.follow;
    return Row(
      children: [
        Expanded(
          child: _RowPressable(
            semanticsLabel: row.semanticsLabel,
            pressedColor: palette.pressed,
            onTap: onTap,
            child: _content(context, palette, hasFollow: follow != null),
          ),
        ),
        if (follow != null)
          Padding(
            padding: const EdgeInsets.only(right: _followMargin),
            child: ScoreboardSheetFollowButton(
              follow: follow,
              onTap: onToggleFollow,
              tapSize: _followTap,
              diskSize: 36,
              iconSize: 18,
              offColors: (disk: Colors.transparent, icon: palette.softInk),
              onColors: (disk: palette.solid, icon: palette.onSolid),
            ),
          ),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    ScoreboardPalette palette, {
    required bool hasFollow,
  }) {
    final hasTime = row.timeLabel.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(left: _sideMargin),
      child: Row(
        children: [
          SizedBox(
            width: _numberWidth * _columnGrowth(context),
            child: _NumberColumn(row: row),
          ),
          Expanded(
            child: Container(
              constraints: BoxConstraints(minHeight: _minHeight),
              padding: EdgeInsets.only(right: hasFollow ? 0 : _sideMargin),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: isFirst ? Colors.transparent : palette.hairline,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(child: _sides()),
                  if (hasTime) _TimeColumn(row: row),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sides() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final side in [row.sideA, row.sideB])
        _SideLine(side: side, state: row.state),
    ],
  );
}

/// Colunas de largura fixa crescem com a letra do sistema, até um limite.
double _columnGrowth(BuildContext context) {
  const reference = 13.0;
  const maxGrowth = 1.5;
  final scaled = MediaQuery.textScalerOf(context).scale(reference);
  return (scaled / reference).clamp(1.0, maxGrowth);
}

Color _toneColor(ScoreboardPalette palette, ScoreboardRowTone tone) =>
    switch (tone) {
      ScoreboardRowTone.strong => palette.ink,
      ScoreboardRowTone.muted => palette.mutedInk,
      ScoreboardRowTone.live => palette.liveInk,
      ScoreboardRowTone.gold => palette.goldInk,
      ScoreboardRowTone.bronze => palette.bronzeInk,
    };

/// A jogar ou em quadra pesa; encerrada, a definir e cancelada apagam.
bool _isAhead(ScoreboardMatchState state) => switch (state) {
  ScoreboardMatchState.live || ScoreboardMatchState.scheduled => true,
  ScoreboardMatchState.pending ||
  ScoreboardMatchState.done ||
  ScoreboardMatchState.canceled => false,
};

class _NumberColumn extends StatelessWidget {
  const _NumberColumn({required this.row});

  final ScoreboardRow row;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (row.numberLabel.isNotEmpty)
          Text(
            row.numberLabel,
            maxLines: 1,
            style: ScoreboardPalette.mono(
              15,
              FontWeight.w700,
              height: 20,
              color: _isAhead(row.state) ? palette.ink : palette.mutedInk,
            ),
          ),
        Text(
          row.placeLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ScoreboardPalette.text(
            13,
            FontWeight.w600,
            height: 18,
            letterSpacing: -0.4,
            color: _toneColor(palette, row.placeTone),
          ),
        ),
      ],
    );
  }
}

class _SideLine extends StatelessWidget {
  const _SideLine({required this.side, required this.state});

  static const _cellWidth = 26.0;

  final ScoreboardRowSide side;
  final ScoreboardMatchState state;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final isPending = state == ScoreboardMatchState.pending;
    final showsCells = state != ScoreboardMatchState.canceled;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: isPending ? 20 : 22),
      child: Row(
        children: [
          Expanded(
            child: Text(
              side.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoreboardPalette.text(
                isPending ? 13 : 15,
                switch (side.weight) {
                  ScoreboardNameWeight.strong => FontWeight.w700,
                  ScoreboardNameWeight.regular => FontWeight.w600,
                  ScoreboardNameWeight.soft => FontWeight.w500,
                },
                height: 20,
                letterSpacing: -0.4,
                color: side.isMine
                    ? palette.mineInk
                    : side.isDimmed
                    ? palette.mutedInk
                    : palette.ink,
              ),
            ),
          ),
          if (showsCells)
            for (final cell in side.cells)
              SizedBox(
                width: _cellWidth * _columnGrowth(context),
                child: Text(
                  cell.text,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  style: ScoreboardPalette.mono(
                    15,
                    FontWeight.w700,
                    height: 20,
                    color: switch (cell.tone) {
                      ScoreboardCellTone.won => palette.ink,
                      ScoreboardCellTone.lost => palette.mutedInk,
                      ScoreboardCellTone.live => palette.liveInk,
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _TimeColumn extends StatelessWidget {
  const _TimeColumn({required this.row});

  final ScoreboardRow row;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final isPending = row.state == ScoreboardMatchState.pending;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            row.timeLabel,
            style: ScoreboardPalette.mono(
              isPending ? 14 : 18,
              FontWeight.w700,
              height: 22,
              letterSpacing: -0.6,
              color: _isAhead(row.state) ? palette.ink : palette.mutedInk,
            ),
          ),
          if (row.timeCaption.isNotEmpty)
            Text(
              row.timeCaption,
              style: ScoreboardPalette.text(
                13,
                FontWeight.w600,
                height: 18,
                letterSpacing: -0.3,
                color: _toneColor(palette, row.timeCaptionTone),
              ),
            ),
        ],
      ),
    );
  }
}

/// Toque de linha de lista: acende o fundo, de borda a borda.
class _RowPressable extends StatefulWidget {
  const _RowPressable({
    required this.semanticsLabel,
    required this.pressedColor,
    required this.onTap,
    required this.child,
  });

  final String semanticsLabel;
  final Color pressedColor;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_RowPressable> createState() => _RowPressableState();
}

class _RowPressableState extends State<_RowPressable> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed != value) setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: widget.semanticsLabel,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: ColoredBox(
        color: _isPressed ? widget.pressedColor : Colors.transparent,
        child: widget.child,
      ),
    ),
  );
}
