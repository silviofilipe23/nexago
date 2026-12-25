import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_motion.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_text.dart';

/// Cabeçalho da página: quadra e estado à esquerda, jogo e fase à direita.
/// Só desenha: o toque é da área inteira do placar, na página.
class ScoreboardStageHeader extends StatelessWidget {
  const ScoreboardStageHeader({
    super.key,
    required this.page,
    required this.colors,
  });

  static const height = 56.0;

  static const _titleSize = 24.0;
  static const _titleLine = 28.0;
  static const _minTitleSize = 16.0;
  static const _statusHeight = 22.0;
  static const _gap = 12.0;
  static const _chevronSize = 20.0;
  static const _chevronBleed = 6.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      ScoreboardStageGeometry.sideMargin,
      4,
      ScoreboardStageGeometry.sideMargin,
      0,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: _titleLine, child: _titleRow()),
        const SizedBox(height: 2),
        SizedBox(height: _statusHeight, child: _statusRow()),
      ],
    ),
  );

  TextStyle get _titleStyle => ScoreboardPalette.text(
    _titleSize,
    FontWeight.w800,
    height: _titleLine,
    letterSpacing: -0.8,
    color: colors.ink,
  );

  Widget _titleRow() => Row(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (_, constraints) => ScoreboardStageText(
            page.courtLabel,
            style: _titleStyle,
            maxWidth: constraints.maxWidth,
            fitFontSize: _titleSize,
            minFontSize: _minTitleSize,
            textAlign: TextAlign.start,
          ),
        ),
      ),
      const SizedBox(width: _gap),
      Text(
        page.gameLabel,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: _titleStyle,
      ),
      const SizedBox(width: 2),
      // O traço da seta encosta na margem, e não a caixa dela.
      SizedBox(
        width: _chevronSize - _chevronBleed,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: _chevronSize,
          maxWidth: _chevronSize,
          child: ScoreboardStageIcon(
            ScoreboardStageGlyph.chevron,
            color: colors.ink,
            size: _chevronSize,
            strokeWidth: 2.5,
          ),
        ),
      ),
    ],
  );

  Widget _statusRow() => Row(
    children: [
      _StatusLabel(page: page, colors: colors),
      const SizedBox(width: _gap),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            page.phaseLabel,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: ScoreboardPalette.text(
              13,
              FontWeight.w600,
              height: 18,
              color: colors.softInk,
            ),
          ),
        ),
      ),
    ],
  );
}

/// "Ao vivo desde 14:52" com o ponto; sobre o ouro, numa pílula escura.
class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.page, required this.colors});

  static const _pillPadding = 10.0;

  /// A pílula avança sobre a margem para o texto quase não sair do lugar.
  static const _pillBleed = 2.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;

  @override
  Widget build(BuildContext context) {
    final isLive = page.statusTone == ScoreboardStatusTone.live;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLive) ...[
          ScoreboardStagePulse(color: colors.liveDot),
          const SizedBox(width: 6),
        ],
        Text(
          page.statusLabel,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: ScoreboardPalette.text(
            13,
            FontWeight.w700,
            height: 18,
            color: colors.status(page.statusTone),
          ),
        ),
      ],
    );
    if (!isLive || !colors.isGold) return row;
    return Transform.translate(
      offset: const Offset(-_pillBleed, 0),
      child: Container(
        height: ScoreboardStageHeader._statusHeight,
        padding: const EdgeInsets.symmetric(horizontal: _pillPadding),
        decoration: BoxDecoration(
          color: colors.solid,
          borderRadius: BorderRadius.circular(
            ScoreboardStageHeader._statusHeight / 2,
          ),
        ),
        child: row,
      ),
    );
  }
}
