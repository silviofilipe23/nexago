import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_footer_parts.dart';
import 'duel_header.dart';
import 'duel_stage_rise.dart';

/// O pé do palco: voltar, o recado do jogo em cena e seguir. Com tudo
/// palpitado, um botão só.
class DuelFooter extends StatelessWidget {
  const DuelFooter({
    super.key,
    required this.footer,
    required this.canNavigate,
    required this.onBack,
    required this.onNext,
    required this.onFinish,
    required this.onGoTo,
  });

  static const double _gap = 10;

  /// O recado encolhe até aqui antes de "Pular" ceder o nome e ficar só a seta.
  static const double _messageShrink = 0.85;

  final PredictionDuelFooter footer;

  /// Falso com um jogo só na fila: as setas não levariam a lugar nenhum.
  final bool canNavigate;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onFinish;

  /// "Você foi de…": volta ao jogo para trocar.
  final ValueChanged<String> onGoTo;

  @override
  Widget build(BuildContext context) {
    final finish = footer.finishLabel;
    if (finish != null) {
      return DuelRise(
        key: ValueKey(finish),
        child: DuelFinishButton(label: finish, onTap: onFinish),
      );
    }
    if (!canNavigate) return Center(child: _middle());
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          DuelRoundButton(
            icon: Icons.chevron_left_rounded,
            semanticLabel: 'Jogo anterior',
            onTap: footer.canGoBack ? onBack : null,
          ),
          const SizedBox(width: _gap),
          Expanded(child: _middle()),
          const SizedBox(width: _gap),
          DuelNextButton(
            label: _fitsNextLabel(context, constraints.maxWidth)
                ? footer.nextLabel
                : '',
            semanticLabel: footer.nextSemanticLabel,
            onTap: onNext,
          ),
        ],
      ),
    );
  }

  Widget _middle() {
    final undoLabel = footer.undoLabel;
    final undoMatchId = footer.undoMatchId;
    if (undoLabel == null || undoMatchId == null) {
      return DuelFooterMessage(footer: footer);
    }
    return DuelRise(
      key: ValueKey(undoMatchId),
      child: DuelUndoButton(
        label: undoLabel,
        semanticLabel: footer.undoSemanticLabel ?? undoLabel,
        onTap: () => onGoTo(undoMatchId),
      ),
    );
  }

  bool _fitsNextLabel(BuildContext context, double width) {
    if (footer.nextLabel.isEmpty) return false;
    final middle =
        width -
        DuelRoundButton.size -
        _gap * 2 -
        DuelNextButton.widthOf(context, footer.nextLabel);
    final wanted = footer.undoLabel == null
        ? DuelFooterMessage.widthOf(context, footer) * _messageShrink
        // O nome aqui não encolhe: seria cortado.
        : DuelUndoButton.comfortableWidth(context, footer.undoLabel!);
    return middle >= wanted;
  }
}

/// Duas linhas: o que fazer (ou como está o jogo ao vivo) e um detalhe.
class DuelFooterMessage extends StatelessWidget {
  const DuelFooterMessage({super.key, required this.footer});

  static const double _arrow = 16;
  static const double _arrowGap = 4;

  static final TextStyle _titleStyle = rankingRowText(
    size: 15,
    line: 20,
    weight: FontWeight.w700,
    letterSpacing: -0.3,
  );
  static final TextStyle _subtitleStyle = rankingRowText(
    size: 13,
    line: 18,
    weight: FontWeight.w500,
    color: RankingPalette.softInk,
  );

  final PredictionDuelFooter footer;

  static double widthOf(BuildContext context, PredictionDuelFooter footer) =>
      math.max(
        duelTextWidth(context, footer.title, _titleStyle) +
            (_arrowOf(footer.lead) == null ? 0 : _arrow + _arrowGap),
        duelTextWidth(context, footer.subtitle, _subtitleStyle),
      );

  static IconData? _arrowOf(PredictionDuelLead? lead) => switch (lead) {
    PredictionDuelLead.ahead => Icons.arrow_upward_rounded,
    PredictionDuelLead.behind => Icons.arrow_downward_rounded,
    PredictionDuelLead.level || null => null,
  };

  Color get _tone => switch (footer.lead) {
    PredictionDuelLead.ahead => RankingPalette.up,
    PredictionDuelLead.behind ||
    PredictionDuelLead.level => RankingPalette.softInk,
    null => RankingPalette.ink,
  };

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: _title()),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(footer.subtitle, maxLines: 1, style: _subtitleStyle),
        ),
      ],
    ),
  );

  Widget _title() {
    final arrow = _arrowOf(footer.lead);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (arrow != null) ...[
          Icon(arrow, size: _arrow, color: _tone),
          const SizedBox(width: _arrowGap),
        ],
        Text(
          footer.title,
          maxLines: 1,
          style: _titleStyle.copyWith(color: _tone),
        ),
      ],
    );
  }
}
