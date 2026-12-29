import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Margem lateral da tela, somada à do tablet.
const double kTriageNewsSideInset = 20;

/// Tons das Novidades, derivados do tema. No escuro são os do protótipo.
@immutable
class TriageNewsStyle {
  const TriageNewsStyle._(this.colors);

  factory TriageNewsStyle.of(BuildContext context) =>
      TriageNewsStyle._(context.themeColors);

  final AppThemeColors colors;

  bool get _isDark => colors.isDark;

  Color _tint(Color tone, double strength, Color base) =>
      Color.alphaBlend(tone.withValues(alpha: strength), base);

  // ── Texto ──

  Color titleOf({required bool isUnread}) => isUnread
      ? colors.onSurface
      : Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.5)!;

  Color bodyOf({required bool isUnread}) => isUnread
      ? Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.65)!
      : colors.onSurfaceMuted;

  TextStyle title({required bool isUnread, double fontSize = 15}) =>
      AppTypography.ui(
        fontSize: fontSize,
        fontWeight: isUnread ? FontWeight.w700 : FontWeight.w500,
        color: titleOf(isUnread: isUnread),
        height: titleLineHeight,
      );

  static const double titleLineHeight = 1.35;

  TextStyle body({required bool isUnread}) => AppTypography.ui(
    fontSize: 14,
    color: bodyOf(isUnread: isUnread),
    height: 1.36,
  );

  TextStyle get time => AppTypography.mono(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: colors.onSurfaceMuted,
  );

  TextStyle get caption => AppTypography.ui(
    fontSize: 13,
    color: colors.onSurfaceMuted,
    height: 1.35,
  );

  // ── Linha ──

  /// O tom que vem do modelo, legível no tema ativo.
  Color iconTone(Color tone) => tone == AppColors.onSurfaceMuted
      ? colors.onSurfaceMuted
      : colors.readableTone(tone);

  Color get readIconFill => colors.surfaceRaised;

  /// Pílula do botão de ação da linha.
  Color get chip => _isDark
      ? _tint(colors.onSurface, 0.15, colors.canvas)
      : colors.surfaceSheet;

  Color get readZone => _tint(AppColors.win, 0.18, colors.canvas);

  /// Atrás da linha, "Dispensar" à mostra; [dismissArmed] quando soltar já
  /// dispensa.
  Color get dismissZone => _tint(AppColors.live, 0.2, colors.canvas);
  Color get onDismissZone =>
      _isDark ? Color.lerp(AppColors.live, AppColors.white, 0.5)! : colors.live;
  Color get dismissArmed => AppColors.live;
  Color get onDismissArmed => AppColors.black;

  // ── Pilha do torneio ──

  Color get pile => _isDark ? colors.surfaceSheet : colors.surfaceCard;
  Color get pileBehind => _isDark
      ? Color.lerp(colors.surfaceSheet, colors.canvas, 0.35)!
      : colors.surfaceRaised;
  Color get pileFurther => _isDark
      ? Color.lerp(colors.surfaceSheet, colors.canvas, 0.6)!
      : colors.surfaceSheet;
  Color get pileButton => _isDark
      ? _tint(colors.onSurface, 0.08, colors.surfaceSheet)
      : colors.surfaceRaised;
  Color get rail => _tint(colors.onSurface, 0.12, pile);
  Color get readNode => _tint(colors.onSurface, _isDark ? 0.3 : 0.35, pile);

  /// No claro a pilha é branca sobre quase branco: a sombra a levanta.
  List<BoxShadow> get pileShadow => _isDark
      ? const []
      : [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ];

  // ── Controle flutuante e aviso ──

  Color get control => _isDark
      ? Color.lerp(colors.surfaceSheet, colors.onSurface, 0.04)!
      : colors.surfaceCard;
  Color get controlBorder => colors.onSurface.withValues(alpha: 0.08);
  List<BoxShadow> get floatingShadow => [
    BoxShadow(
      color: AppColors.black.withValues(alpha: _isDark ? 0.6 : 0.18),
      blurRadius: 32,
      offset: const Offset(0, 12),
    ),
  ];
}

/// "1 não lida" / "4 não lidas".
String triageUnreadLabel(int count) =>
    count == 1 ? '1 não lida' : '$count não lidas';
