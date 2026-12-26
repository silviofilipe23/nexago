import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../tournament_poster/poster_atoms.dart';
import 'duel_header.dart';

/// Botão redondo do pé. Sem [onTap] fica apagado e se diz desabilitado.
class DuelRoundButton extends StatelessWidget {
  const DuelRoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  static const double size = 48;
  static const double _icon = 24;
  static const double _disabledOpacity = 0.35;

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disc = SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: RankingPalette.raised,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: _icon, color: RankingPalette.ink),
      ),
    );
    if (onTap != null) {
      return PosterPressable(
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: disc,
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: false,
      label: semanticLabel,
      child: Opacity(opacity: _disabledOpacity, child: disc),
    );
  }
}

/// "Pular ›" enquanto falta palpite; depois, só a seta.
class DuelNextButton extends StatelessWidget {
  const DuelNextButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  static const double _icon = 22;
  static const double _gap = 2;
  static const double _leading = 16;
  static const double _trailing = 10;

  static final TextStyle _style = rankingRowText(
    size: 14,
    line: 20,
    weight: FontWeight.w700,
  );

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  static double widthOf(BuildContext context, String label) =>
      duelTextWidth(context, label, _style) +
      _leading +
      _gap +
      _icon +
      _trailing;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) {
      return DuelRoundButton(
        icon: Icons.chevron_right_rounded,
        semanticLabel: semanticLabel,
        onTap: onTap,
      );
    }
    return PosterPressable(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        height: DuelRoundButton.size,
        padding: const EdgeInsets.only(left: _leading, right: _trailing),
        decoration: const BoxDecoration(
          color: RankingPalette.raised,
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1, style: _style),
            const SizedBox(width: _gap),
            const Icon(
              Icons.chevron_right_rounded,
              size: _icon,
              color: RankingPalette.ink,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Você foi de Lu e Pri": logo depois do avanço, volta para trocar.
class DuelUndoButton extends StatelessWidget {
  const DuelUndoButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  static const double _padding = 12;
  static const double _verticalPadding = 4;

  /// Nome mais longo que isto é cortado; não vale tirar o "Pular" por ele.
  static const double _enoughLabel = 130;

  static final TextStyle _labelStyle = rankingRowText(
    size: 13,
    line: 18,
    weight: FontWeight.w500,
    color: RankingPalette.softInk,
    letterSpacing: -0.3,
  );
  static final TextStyle _actionStyle = rankingRowText(
    size: 13,
    line: 18,
    weight: FontWeight.w700,
  );

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  static double comfortableWidth(BuildContext context, String label) =>
      math.min(duelTextWidth(context, label, _labelStyle), _enoughLabel) +
      _padding * 2;

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: semanticLabel,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: DuelRoundButton.size),
      padding: const EdgeInsets.symmetric(
        horizontal: _padding,
        vertical: _verticalPadding,
      ),
      decoration: const BoxDecoration(
        color: RankingPalette.raised,
        borderRadius: AppRadii.pillAll,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _labelStyle,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Trocar palpite', maxLines: 1, style: _actionStyle),
          ),
        ],
      ),
    ),
  );
}

/// O botão único do pé, com tudo palpitado.
class DuelFinishButton extends StatelessWidget {
  const DuelFinishButton({super.key, required this.label, required this.onTap});

  static const double _padding = 20;

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: label,
    onTap: onTap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: _padding),
      decoration: const BoxDecoration(
        color: RankingPalette.contrast,
        borderRadius: AppRadii.pillAll,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: rankingRowText(
            size: 16,
            line: 20,
            weight: FontWeight.w700,
            color: RankingPalette.onContrast,
          ),
        ),
      ),
    ),
  );
}
