import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_wallet.dart';

/// Medidas, cores e movimento do desenho "Carteira" (Minhas aulas) que não
/// têm token. O que é igual ao bilhete da aula vem do [ClassTicketLook].
abstract final class WalletLook {
  WalletLook._();

  static const double margin = ClassTicketLook.margin;
  static const double radius = 20;
  static const double notch = 10;
  static const double band = 40;
  static const double avatar = 36;
  static const double dock = 56;

  static const Duration move = Duration(milliseconds: 320);
  static const Curve curve = ClassTicketLook.curve;

  static const Color ink = ClassTicketLook.onTone;
  static const Color light = AppColors.onSurface;
  static const Color credit = Color(0xFF6CB8FF);
  static const Color creditText = Color(0xFF0B4F8A);
  static const Color warn = Color(0xFFF4C543);
  static const Color warnText = Color(0xFF7A4B00);

  /// Tinta do carimbo no papel claro.
  static const Color stamp = Color(0xFF0B7A45);
  static const Color excused = Color(0xFF7A5200);
  static const Color absent = Color(0xFFB3262B);
  static const Color canceled = Color(0xFF5C4B38);
  static const Color streak = Color(0xFFFF7B33);
  static const Color paperSupport = Color(0xFF4A4039);

  static const paper = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFCF6EC), Color(0xFFE8DDCD)],
  );
  static const creditPaper = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF83C4FF), Color(0xFF5FAEF9)],
  );

  /// Botão redondo, abas e aviso, por cima do fundo da tela.
  static Color control(AppThemeColors c) =>
      c.isDark ? const Color(0xFF26262B) : c.surfaceCard;
  static Color controlEdge(AppThemeColors c) =>
      c.onSurface.withValues(alpha: 0.14);
  static Color selected(AppThemeColors c) => c.onSurface;
  static Color onSelected(AppThemeColors c) => c.canvas;

  static (Color, Color) bandOf(WalletPhase phase) => switch (phase) {
    WalletPhase.checkIn => (AppColors.brand, ink),
    WalletPhase.checkedIn || WalletPhase.going => (AppColors.win, ink),
    WalletPhase.awaiting => (warn, ink),
    WalletPhase.notGoing => (const Color(0xFF34343A), light),
    WalletPhase.waiting => (Colors.transparent, WalletPaperLook.draftInk),
    WalletPhase.settled => (const Color(0xFF1B1B1F), light),
  };
}

/// Cada origem é um papel, igual nos dois temas.
@immutable
class WalletPaperLook {
  const WalletPaperLook._({
    required this.fill,
    required this.stub,
    required this.ink,
    required this.stubInk,
    required this.support,
    required this.disc,
    required this.onDisc,
    this.orb,
  });

  factory WalletPaperLook.of(WalletPaper paper) => switch (paper) {
    WalletPaper.arena => _arena,
    WalletPaper.private => _private,
    WalletPaper.center => _center,
    WalletPaper.draft => _draft,
  };

  final LinearGradient fill;
  final LinearGradient stub;
  final Color ink;
  final Color stubInk;
  final Color support;
  final Color disc;
  final Color onDisc;

  /// O disco grande no canto dos papéis claros.
  final LinearGradient? orb;

  bool get isBright => ink == WalletLook.ink;
  Color get divider => ink.withValues(alpha: 0.18);
  Color get edge => isBright
      ? AppColors.white.withValues(alpha: 0.8)
      : const Color(0x47FFDCBE);

  static const Color draftInk = Color(0xFFF3E3CC);
  static const Color draftEdge = Color(0x9EFFE1BE);

  static LinearGradient _fill(List<Color> colors) => LinearGradient(
    begin: const Alignment(-0.5, -1),
    end: const Alignment(0.5, 1),
    colors: colors,
  );

  static final _arena = WalletPaperLook._(
    fill: _fill(const [
      Color(0xFF432817),
      Color(0xFF251910),
      Color(0xFF1A130F),
    ]),
    stub: WalletLook.paper,
    ink: WalletLook.light,
    stubInk: WalletLook.ink,
    support: const Color(0xFFD6C8BE),
    disc: const Color(0xFF46352C),
    onDisc: WalletLook.light,
  );
  static final _private = WalletPaperLook._(
    fill: _fill(const [Color(0xFFFFE9CF), Color(0xFFF2D3AE)]),
    stub: _fill(const [Color(0xFFFFF1DF), Color(0xFFF6DDBF)]),
    ink: WalletLook.ink,
    stubInk: WalletLook.ink,
    support: const Color(0xFF614526),
    disc: WalletLook.ink,
    onDisc: WalletLook.light,
    orb: _fill(const [Color(0xFFFFBE88), Color(0xFFFFDDB9)]),
  );
  static final _center = WalletPaperLook._(
    fill: _fill(const [Color(0xFFEDF1F3), Color(0xFFCDD6DB)]),
    stub: _fill(const [Color(0xFFF7FAFB), Color(0xFFDEE5E8)]),
    ink: WalletLook.ink,
    stubInk: WalletLook.ink,
    support: const Color(0xFF43515A),
    disc: WalletLook.ink,
    onDisc: WalletLook.light,
    orb: _fill(const [Color(0xFFB4C2C9), Color(0xFFDDE4E8)]),
  );
  static final _draft = WalletPaperLook._(
    fill: _fill(const [Color(0xFF14110E), Color(0xFF14110E)]),
    stub: _fill(const [Color(0xFF14110E), Color(0xFF14110E)]),
    ink: WalletLook.light,
    stubInk: draftInk,
    support: const Color(0xFFD9C9B4),
    disc: const Color(0xFF46352C),
    onDisc: WalletLook.light,
  );
}

/// Alturas de linha que acompanham a fonte do sistema.
@immutable
class WalletTextScale {
  WalletTextScale.of(BuildContext context)
    : _scaler = MediaQuery.textScalerOf(context),
      isLarge = ClassTicketLook.isLargeText(context);

  final TextScaler _scaler;

  /// Fonte grande: o que está lado a lado vai um embaixo do outro.
  final bool isLarge;

  /// A altura na tela de uma linha de [line] em corpo [px].
  double line(double px, double line) =>
      _scaler.scale(ClassTicketText.size(px)) * line / px;
}
