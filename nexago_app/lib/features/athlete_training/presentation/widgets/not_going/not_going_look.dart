import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/not_going_note.dart';

/// Medidas, cores e movimento do desenho "Recado" (folha "Não vou à aula")
/// que não têm token. O que é igual ao bilhete da aula vem do
/// [ClassTicketLook].
///
/// O recado é sempre o avesso do tema: papel claro na folha escura, papel
/// escuro na folha clara.
abstract final class NotGoingLook {
  NotGoingLook._();

  static const double margin = 16;
  static const double cardInset = 18;
  static const double sheetRadius = 32;
  static const double cardRadius = 24;
  static const double tileRadius = 18;
  static const double actionRadius = 22;
  static const double tileHeight = 64;
  static const double gap = 12;

  static const Duration swap = Duration(milliseconds: 300);
  static const Duration tag = Duration(milliseconds: 280);
  static const Duration lift = Duration(milliseconds: 460);

  /// Corpo cheio de texto escuro sobre laranja, azul e âmbar.
  static const Color ink = ClassTicketLook.onTone;

  /// O véu sobre a tela de trás, igual nos dois temas.
  static const Color veil = Color(0xA3020203);

  static List<Color> sheet(AppThemeColors c) => c.isDark
      ? const [Color(0xFF242429), Color(0xFF161619), Color(0xFF121214)]
      : [c.surfaceRaised, c.surfaceRaised, c.surfaceSheet];

  /// Teclas de motivo e botões neutros.
  static List<Color> tile(AppThemeColors c) => c.isDark
      ? const [Color(0xFF2C2C32), Color(0xFF232327)]
      : [c.surfaceCard, c.surfaceCard];
  static List<Color> glass(AppThemeColors c) => c.isDark
      ? const [Color(0xFF3A3A41), Color(0xFF2E2E34)]
      : [c.surfaceCard, c.surfaceCard];
  static List<Color> disc(AppThemeColors c) => c.isDark
      ? const [Color(0xFF4A4A55), Color(0xFF33333B)]
      : [c.surfaceCard, c.surfaceCard];

  static const List<Color> brand = [Color(0xFFFF7A30), AppColors.brand];
  static const List<Color> credit = [Color(0xFF7FC2FF), AppColors.invite];

  static Color field(AppThemeColors c) =>
      c.isDark ? const Color(0xFF0C0C0E) : c.surfaceCard;

  static Color support(AppThemeColors c) => ClassTicketLook.support(c);

  /// Vermelho legível em corpo pequeno.
  static Color error(AppThemeColors c) =>
      c.isDark ? const Color(0xFFFF7A7E) : c.live;

  static LinearGradient down(List<Color> colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
  );

  /// O fio de luz das peças que sobem da folha.
  static JogarEdgeLight edge(
    AppThemeColors c, {
    required double radius,
    double top = 0.20,
  }) => JogarEdgeLight(
    radius: BorderRadius.circular(radius),
    top: c.isDark
        ? AppColors.white.withValues(alpha: top)
        : c.onSurface.withValues(alpha: 0.10),
    bottom: c.isDark
        ? AppColors.white.withValues(alpha: 0.07)
        : c.onSurface.withValues(alpha: 0.14),
    reach: radius,
  );

  /// A luz na quina de cima da folha.
  static JogarEdgeLight sheetEdge(AppThemeColors c) => JogarEdgeLight(
    radius: const BorderRadius.vertical(top: Radius.circular(sheetRadius)),
    top: AppColors.white.withValues(alpha: c.isDark ? 0.24 : 0.9),
    bottom: AppColors.white.withValues(alpha: 0),
    reach: sheetRadius,
  );

  /// O mesmo fio nas peças de cor cheia.
  static JogarEdgeLight solidEdge(double radius) => JogarEdgeLight(
    radius: BorderRadius.circular(radius),
    top: AppColors.white.withValues(alpha: 0.42),
    bottom: AppColors.white.withValues(alpha: 0),
    reach: radius,
  );

  static Duration motion(BuildContext context, Duration d) =>
      ClassTicketLook.motion(context, d);
}

/// O papel do recado e o que se escreve nele.
@immutable
class NotGoingPaper {
  const NotGoingPaper._({
    required this.fill,
    required this.ink,
    required this.body,
    required this.soft,
    required this.tag,
    required this.onTag,
  });

  factory NotGoingPaper.of(AppThemeColors c) => c.isDark ? _light : _dark;

  final List<Color> fill;
  final Color ink;

  /// A mensagem digitada.
  final Color body;

  /// A turma e o selo.
  final Color soft;

  /// A etiqueta do motivo.
  final Color tag;
  final Color onTag;

  static const _light = NotGoingPaper._(
    fill: [Color(0xFFFFFFFF), Color(0xFFECECF1)],
    ink: Color(0xFF0E0E11),
    body: Color(0xFF1C1C21),
    soft: Color(0xFF55555F),
    tag: Color(0xFF17171A),
    onTag: AppColors.onSurface,
  );
  static const _dark = NotGoingPaper._(
    fill: [Color(0xFF2B2B30), AppColors.onSurfaceLight],
    ink: AppColors.onSurface,
    body: Color(0xFFE4E4EA),
    soft: Color(0xFFB8B8C0),
    tag: AppColors.onSurface,
    onTag: Color(0xFF0E0E11),
  );

  /// A marca de enviado, igual nos dois papéis.
  static const Color sent = Color(0xFFC9F4DC);
  static const Color onSent = Color(0xFF075C33);
}

/// As cores da faixa do crédito.
@immutable
class NotGoingStripPalette {
  const NotGoingStripPalette({
    required this.fill,
    required this.edge,
    required this.title,
    required this.text,
    required this.disc,
    required this.onDisc,
  });

  factory NotGoingStripPalette.of(AppThemeColors c, NotGoingTone tone) =>
      switch (tone) {
        NotGoingTone.earned => _earned,
        NotGoingTone.promise => _promise(c),
        NotGoingTone.late => _late(c),
        NotGoingTone.neutral => _neutral(c),
      };

  final Color fill;
  final Color edge;
  final Color title;
  final Color text;
  final Color disc;
  final Color onDisc;

  static const _earned = NotGoingStripPalette(
    fill: AppColors.invite,
    edge: AppColors.invite,
    title: NotGoingLook.ink,
    text: Color(0xFF0B2036),
    disc: Color(0xFF0A1420),
    onDisc: Color(0xFF8CC8FF),
  );

  static NotGoingStripPalette _promise(AppThemeColors c) =>
      NotGoingStripPalette(
        fill: c.isDark ? const Color(0xFF12293D) : _tint(c, AppColors.invite),
        edge: AppColors.invite.withValues(alpha: c.isDark ? 0.34 : 0.7),
        title: ClassTicketLook.credit(c),
        text: c.isDark ? const Color(0xFFD3E3F1) : NotGoingLook.support(c),
        disc: AppColors.invite,
        onDisc: NotGoingLook.ink,
      );

  static NotGoingStripPalette _late(AppThemeColors c) => NotGoingStripPalette(
    fill: c.isDark ? const Color(0xFF332C17) : _tint(c, AppColors.pending),
    edge: AppColors.pending.withValues(alpha: c.isDark ? 0.26 : 0.8),
    title: c.pending,
    text: c.isDark ? const Color(0xFFE2DAC4) : NotGoingLook.support(c),
    disc: AppColors.pending.withValues(alpha: c.isDark ? 0.16 : 0.35),
    onDisc: c.pending,
  );

  static NotGoingStripPalette _neutral(AppThemeColors c) =>
      NotGoingStripPalette(
        fill: c.isDark ? const Color(0xFF26262B) : c.surfaceCard,
        edge: c.onSurface.withValues(alpha: 0.14),
        title: c.onSurface,
        text: NotGoingLook.support(c),
        disc: c.onSurface.withValues(alpha: c.isDark ? 0.12 : 0.08),
        onDisc: c.onSurface,
      );

  static Color _tint(AppThemeColors c, Color tone) =>
      Color.alphaBlend(tone.withValues(alpha: 0.22), c.surfaceCard);
}
