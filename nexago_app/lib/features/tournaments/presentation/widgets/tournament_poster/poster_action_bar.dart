import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';

/// A ação do polegar: pílula flutuante com o preço à esquerda e o botão
/// laranja à direita. Vai por cima da rolagem, encostada embaixo.
class PosterActionBar extends StatelessWidget {
  const PosterActionBar({
    super.key,
    required this.action,
    required this.onPressed,
  });

  static const double _height = 64;
  static const double _buttonHeight = 56;
  static const double _inset = 4;
  static const double _maxWidth = 560;
  static const double _fadeAbove = 40;
  static const double _bottomGap = 20;
  static const double _scrollGap = 32;

  /// Texto maior que isto não cabe na altura da pílula.
  static const double _maxTextScale = 1.3;

  /// Largura do "a partir de" na escala 1x, que o botão não pode comer.
  static const double _priceWidth = 68;

  /// Margens da pílula, respiro e lados do botão.
  static const double _fixedWidth = 84;

  /// Abaixo disto o rótulo do botão encolheria demais: preço e botão passam a
  /// ocupar uma linha cada.
  static const double _minLabelWidth = 148;
  static const double _priceLineHeight = 40;

  final PosterAction action;
  final VoidCallback onPressed;

  static double _textScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, _maxTextScale);

  static double _widthFor(BuildContext context) => math.min(
    MediaQuery.sizeOf(context).width - AppSpacing.screenH * 2,
    _maxWidth,
  );

  static bool _isStacked(BuildContext context) =>
      _widthFor(context) - _fixedWidth - _priceWidth * _textScale(context) <
      _minLabelWidth;

  static double _bottomPadding(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return inset > 0 ? inset + 4 : _bottomGap;
  }

  /// Quanto a rolagem reserva embaixo para o fim do conteúdo não ficar atrás
  /// da barra.
  static double reservedHeight(BuildContext context) {
    final extra = _isStacked(context)
        ? _priceLineHeight * _textScale(context)
        : 0.0;
    return _height + extra + _bottomPadding(context) + _scrollGap;
  }

  @override
  Widget build(BuildContext context) {
    if (action.kind == PosterActionKind.none) return const SizedBox.shrink();
    final hasPrice = action.caption != null || action.value != null;
    return Stack(
      children: [
        const Positioned.fill(child: IgnorePointer(child: _CanvasFade())),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            _fadeAbove,
            AppSpacing.screenH,
            _bottomPadding(context),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _maxTextScale,
                child: hasPrice
                    ? _PricedPill(
                        action: action,
                        onPressed: onPressed,
                        stacked: _isStacked(context),
                      )
                    : PosterPillButton(
                        label: action.label,
                        onTap: onPressed,
                        height: _buttonHeight,
                        expand: true,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// O conteúdo some no fundo antes de chegar à barra.
class _CanvasFade extends StatelessWidget {
  const _CanvasFade();

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.52, 1],
          colors: [
            canvas.withValues(alpha: 0),
            canvas.withValues(alpha: 0.88),
            canvas,
          ],
        ),
      ),
    );
  }
}

class _PricedPill extends StatelessWidget {
  const _PricedPill({
    required this.action,
    required this.onPressed,
    required this.stacked,
  });

  static const double _stackedRadius = 32;
  static const double _maxPriceWidth = 120;

  final PosterAction action;
  final VoidCallback onPressed;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final button = PosterPillButton(
      label: action.label,
      onTap: onPressed,
      height: PosterActionBar._buttonHeight,
      expand: stacked,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceSheet,
        borderRadius: BorderRadius.circular(_stackedRadius),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: colors.isDark ? 0.5 : 0.16,
            ),
            offset: const Offset(0, 8),
            blurRadius: 24,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(PosterActionBar._inset),
        child: stacked
            ? _stackedLayout(button)
            : _inlineLayout(context, button),
      ),
    );
  }

  /// Espaço do lado esquerdo: o preço aparece inteiro (até o limite); quem
  /// encolhe é o rótulo do botão. A legenda longa ganha reticências.
  double _priceRoom(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: action.value ?? '',
        // O estilo herdado entra na conta: ele traz espaço entre letras.
        style: DefaultTextStyle.of(
          context,
        ).style.merge(_valueStyle(AppColors.black)),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final valueWidth = painter.width.ceilToDouble();
    painter.dispose();
    final scale = PosterActionBar._textScale(context);
    return valueWidth.clamp(
      PosterActionBar._priceWidth * scale,
      _maxPriceWidth * scale,
    );
  }

  Widget _inlineLayout(BuildContext context, Widget button) {
    final reserved = _priceRoom(context);
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          const SizedBox(width: 16),
          Expanded(child: _PriceSide(action: action)),
          const SizedBox(width: 12),
          // Largura do rótulo, até o ponto em que o preço ainda cabe.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth - 28 - reserved,
            ),
            child: IntrinsicWidth(child: button),
          ),
        ],
      ),
    );
  }

  Widget _stackedLayout(Widget button) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: _PriceSide(action: action, inOneLine: true),
        ),
        button,
      ],
    );
  }
}

TextStyle _valueStyle(Color color) =>
    AppTypography.soraRegular(fontSize: 16, color: color, height: 20 / 16);

/// Legenda e valor. Região viva: muda quando o atleta marca uma categoria.
class _PriceSide extends StatelessWidget {
  const _PriceSide({required this.action, this.inOneLine = false});

  final PosterAction action;
  final bool inOneLine;

  @override
  Widget build(BuildContext context) {
    final caption = action.caption;
    final value = action.value;
    final captionText = caption == null
        ? null
        : Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: posterSecondary(context),
              height: 16 / 12,
            ),
          );
    final valueText = value == null
        ? null
        : Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _valueStyle(context.themeColors.onSurface),
          );
    return Semantics(
      container: true,
      liveRegion: true,
      label: [if (caption != null) caption, if (value != null) value].join(' '),
      excludeSemantics: true,
      child: inOneLine
          ? Row(
              children: [
                Expanded(child: captionText ?? const SizedBox.shrink()),
                if (valueText != null) ...[
                  const SizedBox(width: 12),
                  valueText,
                ],
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (captionText != null) captionText,
                if (valueText != null) valueText,
              ],
            ),
    );
  }
}
