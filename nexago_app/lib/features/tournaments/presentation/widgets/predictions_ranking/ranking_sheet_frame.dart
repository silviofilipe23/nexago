import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/app_typography.dart';
import '../tournament_poster/poster_atoms.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';

/// Sobe uma folha da seção Ranking. Se ela fechar por [closeRankingSheet] com
/// um próximo passo, ele roda aqui, já com a folha fora do caminho.
Future<void> showRankingSheet(
  BuildContext context, {
  required WidgetBuilder builder,
}) async {
  final next = await _showSheet(context, builder);
  next?.call();
}

Future<VoidCallback?> _showSheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: RankingPalette.scrim,
      elevation: 0,
      constraints: const BoxConstraints(
        maxWidth: RankingMetrics.maxContentWidth,
      ),
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      // A seção é escura nos dois temas do app: nada aqui herda cor do claro.
      builder: (_) => Theme(
        data: AppTheme.dark,
        child: Builder(builder: builder),
      ),
    );

/// Fecha a folha de [context] uma vez só: um segundo toque enquanto ela desce
/// não pode fechar a tela de baixo. [then] roda depois de ela fechar.
void closeRankingSheet(BuildContext context, {VoidCallback? then}) {
  if (ModalRoute.of(context)?.isCurrent ?? false) {
    Navigator.of(context).pop(then);
  }
}

/// Moldura das folhas da seção: alça, cabeçalho com "Fechar", conteúdo que
/// rola e, quando há [action], o botão preso no pé.
///
/// Alça e [heading] ficam fora da rolagem: por eles o dedo arrasta a
/// folha para baixo e ela fecha.
class RankingSheetFrame extends StatelessWidget {
  const RankingSheetFrame({
    super.key,
    required this.heading,
    required this.body,
    this.action,
  });

  /// 788 de 844 no protótipo.
  static const double _maxHeightFactor = 788 / 844;
  static const double _maxTextScale = 1.3;
  static const double _bodyBottom = 16;
  static const double _bodyBottomAlone = 32;

  /// O que fica à esquerda do "Fechar".
  final Widget heading;

  final Widget body;

  /// Botão do pé: fecha a folha e só então roda `onTap`.
  final ({String label, VoidCallback onTap})? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * _maxHeightFactor,
        ),
        child: Material(
          color: RankingPalette.raised,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(RankingMetrics.sheetCorner),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RankingSheetHandle(),
              _header(),
              Flexible(child: _scroll(context, hasAction: action != null)),
              if (action != null)
                _SheetAction(label: action.label, onTap: action.onTap),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(
      RankingMetrics.gutter,
      AppSpacing.xs,
      RankingMetrics.gutter,
      0,
    ),
    child: Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(child: heading),
        const _CloseButton(),
      ],
    ),
  );

  Widget _scroll(BuildContext context, {required bool hasAction}) {
    final bottom = hasAction
        ? _bodyBottom
        : _bodyBottomAlone + MediaQuery.viewPaddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        RankingMetrics.gutter,
        AppSpacing.xs,
        RankingMetrics.gutter,
        bottom,
      ),
      child: body,
    );
  }
}

/// A alça do alto da folha.
class RankingSheetHandle extends StatelessWidget {
  const RankingSheetHandle({super.key});

  static const double _width = 36;
  static const double _height = 4;

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 10, bottom: 6),
    child: Center(
      child: SizedBox(
        width: _width,
        height: _height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: RankingPalette.handle,
            borderRadius: AppRadii.pillAll,
          ),
        ),
      ),
    ),
  );
}

/// Título das folhas, lido como cabeçalho.
class RankingSheetTitle extends StatelessWidget {
  /// Nome da pessoa, no alto da folha dela: até duas linhas.
  const RankingSheetTitle.person(this.text, {super.key})
    : _fontSize = 20,
      _lineHeight = 25,
      _letterSpacing = -0.6,
      _maxLines = 2;

  /// Título de uma folha sem rosto.
  const RankingSheetTitle.sheet(this.text, {super.key})
    : _fontSize = 22,
      _lineHeight = 28,
      _letterSpacing = -0.6,
      _maxLines = null;

  /// Título de um bloco dentro da folha.
  const RankingSheetTitle.section(this.text, {super.key})
    : _fontSize = 18,
      _lineHeight = 24,
      _letterSpacing = -0.5,
      _maxLines = null;

  final String text;
  final double _fontSize;
  final double _lineHeight;
  final double _letterSpacing;
  final int? _maxLines;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    child: Text(
      text,
      maxLines: _maxLines,
      overflow: _maxLines == null ? null : TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: _fontSize,
        fontWeight: FontWeight.w800,
        color: RankingPalette.ink,
        height: _lineHeight / _fontSize,
        letterSpacing: _letterSpacing,
      ),
    ),
  );
}

/// Linha de apoio das folhas (13/500, tinta suave).
class RankingSheetNote extends StatelessWidget {
  const RankingSheetNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: RankingPalette.softInk,
      height: 18 / 13,
      letterSpacing: -0.1,
    ),
  );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  static const double _size = 44;
  static const double _iconSize = 22;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: PosterPressable(
      semanticLabel: 'Fechar',
      onTap: () => closeRankingSheet(context),
      child: Container(
        width: _size,
        height: _size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: RankingPalette.pill,
        ),
        child: const Icon(
          Icons.close_rounded,
          size: _iconSize,
          color: RankingPalette.ink,
        ),
      ),
    ),
  );
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({required this.label, required this.onTap});

  static const double _height = 52;
  static const double _bottomGap = 20;
  static const double _insetGap = 4;

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: RankingPalette.hairline)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          RankingMetrics.gutter,
          AppSpacing.md,
          RankingMetrics.gutter,
          math.max(_bottomGap, inset + _insetGap),
        ),
        child: Semantics(
          container: true,
          child: PosterPressable(
            semanticLabel: label,
            onTap: () => closeRankingSheet(context, then: onTap),
            child: Container(
              height: _height,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: const BoxDecoration(
                color: RankingPalette.contrast,
                borderRadius: AppRadii.pillAll,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 16,
                  color: RankingPalette.onContrast,
                  height: 20 / 16,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
