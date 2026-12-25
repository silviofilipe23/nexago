import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_motion.dart';

/// O que o botão redondo da ponta faz na página.
enum ScoreboardStageStep { forward, backToFirst, unpin }

/// Botões da página: seguir ou abrir, placar grande e próxima.
class ScoreboardStageFooter extends StatelessWidget {
  const ScoreboardStageFooter({
    super.key,
    required this.page,
    required this.colors,
    required this.isBig,
    required this.step,
    required this.stepLabel,
    required this.onOpen,
    required this.onToggleFollow,
    required this.onToggleZoom,
    required this.onStep,
  });

  static const height = 44.0;
  static const _gap = 8.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;

  /// Nulo quando a tela não tem placar grande: o botão some.
  final bool? isBig;

  /// Nulo quando só há uma página: o botão some.
  final ScoreboardStageStep? step;
  final String stepLabel;

  final VoidCallback onOpen;
  final VoidCallback onToggleFollow;
  final VoidCallback onToggleZoom;
  final VoidCallback onStep;

  @override
  Widget build(BuildContext context) {
    final isBig = this.isBig;
    final step = this.step;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(child: _mainButton()),
          if (isBig != null) ...[
            const SizedBox(width: _gap),
            _RoundButton(
              glyph: isBig
                  ? ScoreboardStageGlyph.shrink
                  : ScoreboardStageGlyph.expand,
              label: isBig ? 'Diminuir o placar' : 'Placar grande',
              colors: colors,
              onTap: onToggleZoom,
            ),
          ],
          if (step != null) ...[
            const SizedBox(width: _gap),
            _RoundButton(
              glyph: switch (step) {
                ScoreboardStageStep.forward => ScoreboardStageGlyph.next,
                ScoreboardStageStep.backToFirst =>
                  ScoreboardStageGlyph.previous,
                ScoreboardStageStep.unpin => ScoreboardStageGlyph.close,
              },
              label: stepLabel,
              colors: colors,
              onTap: onStep,
            ),
          ],
        ],
      ),
    );
  }

  Widget _mainButton() {
    final follow = page.follow;
    if (follow == null) {
      return _PillButton(
        label: 'Abrir a partida',
        semanticsLabel: 'Abrir a partida',
        background: colors.solid,
        ink: colors.onSolid,
        onTap: onOpen,
      );
    }
    final isOn = follow.isFollowing;
    return _PillButton(
      label: follow.label,
      semanticsLabel: follow.semanticsLabel,
      background: isOn ? colors.solid : colors.chip,
      ink: isOn ? colors.onSolid : colors.ink,
      isBellFilled: isOn,
      onTap: onToggleFollow,
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.semanticsLabel,
    required this.background,
    required this.ink,
    required this.onTap,
    this.isBellFilled,
  });

  final String label;
  final String semanticsLabel;
  final Color background;
  final Color ink;
  final VoidCallback onTap;

  /// Nulo no botão sem sino, que também não liga nem desliga.
  final bool? isBellFilled;

  @override
  Widget build(BuildContext context) {
    final isBellFilled = this.isBellFilled;
    return ScoreboardStagePressable(
      semanticsLabel: semanticsLabel,
      toggled: isBellFilled,
      onTap: onTap,
      child: Container(
        height: ScoreboardStageFooter.height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(ScoreboardStageFooter.height / 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isBellFilled != null) ...[
                ScoreboardStageIcon(
                  ScoreboardStageGlyph.bell,
                  color: ink,
                  filled: isBellFilled,
                ),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                textScaler: TextScaler.noScaling,
                style: ScoreboardPalette.text(
                  14,
                  FontWeight.w700,
                  height: 20,
                  letterSpacing: -0.3,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.glyph,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final ScoreboardStageGlyph glyph;
  final String label;
  final ScoreboardStageColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ScoreboardStagePressable(
    semanticsLabel: label,
    onTap: onTap,
    child: Container(
      width: ScoreboardStageFooter.height,
      height: ScoreboardStageFooter.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors.chip, shape: BoxShape.circle),
      child: ScoreboardStageIcon(glyph, color: colors.ink),
    ),
  );
}
