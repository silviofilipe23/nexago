import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';

/// Cores do bilhete. No escuro são as do desenho; no claro, o papel é branco
/// sobre o canvas e os tons de estado usam a versão legível do tema.
extension TicketPalette on AppThemeColors {
  // ── Papel ─────────────────────────────────────────────────────────────

  List<Color> get ticketStub => isDark
      ? const [Color(0xFF26262C), Color(0xFF1C1C21)]
      : const [AppColors.white, Color(0xFFF8F6F3)];
  Color get ticketBody => isDark ? const Color(0xFF131317) : AppColors.white;

  /// Bilhete curto do Histórico: mais apagado que os vivos.
  Color get ticketMini => isDark ? const Color(0xFF101013) : AppColors.white;
  Color get ticketMiniStub => isDark
      ? AppColors.white.withValues(alpha: 0.035)
      : surfaceRaised.withValues(alpha: 0.6);

  /// Fio de luz na borda de cima do papel. No claro ele não aparece sobre o
  /// branco: quem separa o papel do fundo é o [ticketHairline].
  Color get ticketEdge =>
      isDark ? AppColors.white.withValues(alpha: 0.2) : Colors.transparent;
  Color get ticketSoftEdge =>
      isDark ? AppColors.white.withValues(alpha: 0.1) : Colors.transparent;
  Color get ticketHairline => isDark
      ? AppColors.white.withValues(alpha: 0.05)
      : onSurface.withValues(alpha: 0.1);
  Color get ticketDash => isDark
      ? AppColors.white.withValues(alpha: 0.26)
      : onSurface.withValues(alpha: 0.26);
  Color get ticketMiniDash => (isDark ? AppColors.white : onSurface).withValues(
        alpha: 0.2,
      );
  Color get ticketDivider =>
      isDark ? AppColors.white.withValues(alpha: 0.07) : ticketHairline;

  List<BoxShadow> get ticketShadow => [
        BoxShadow(
          color: isDark
              ? AppColors.black.withValues(alpha: 0.95)
              : onSurface.withValues(alpha: 0.24),
          blurRadius: 30,
          spreadRadius: -20,
          offset: const Offset(0, 18),
        ),
      ];

  /// Contorno do "próximo" vindo do topo.
  Color get ticketRing => isDark
      ? AppColors.white.withValues(alpha: 0.85)
      : onSurface.withValues(alpha: 0.75);

  // ── Texto ─────────────────────────────────────────────────────────────

  /// Dia e hora.
  Color get ticketHero => isDark ? AppColors.white : onSurface;
  Color get ticketInk => onSurface;

  /// Data curta, nota lateral, apoio do vazio.
  Color get ticketSoft =>
      isDark ? const Color(0xFFC3C3CB) : const Color(0xFF4A4A4E);

  /// Objetivo, detalhe das vagas, "compatível".
  Color get ticketMuted =>
      isDark ? const Color(0xFFA8A8B2) : const Color(0xFF626266);
  Color get ticketMiniTitle => isDark ? const Color(0xFFD8D8DE) : onSurface;

  /// Compatibilidade e estrela do "Avaliar".
  Color get ticketAmber => pending;

  Color get ticketMessage => isDark
      ? AppColors.white.withValues(alpha: 0.065)
      : surfaceRaised.withValues(alpha: 0.75);
  Color get ticketMessageInk =>
      isDark ? const Color(0xFFE2E2E8) : const Color(0xFF2E2E32);

  // ── Botões ────────────────────────────────────────────────────────────

  Color get ticketNeutralButton =>
      isDark ? AppColors.white.withValues(alpha: 0.1) : surfaceRaised;
  Color get ticketNeutralEdge =>
      isDark ? AppColors.white.withValues(alpha: 0.12) : Colors.transparent;
  Color get ticketInfoButton => isDark
      ? const Color(0xFF8DBBFF).withValues(alpha: 0.15)
      : invite.withValues(alpha: 0.1);
  Color get ticketInfoInk => isDark ? const Color(0xFFA5C9FF) : invite;

  /// Realce sob o dedo.
  Color get ticketPress =>
      (isDark ? AppColors.white : onSurface).withValues(alpha: 0.12);

  Color get ticketTrayDecline =>
      isDark ? const Color(0xFF2A2A30) : AppColors.white;
  Color get ticketTrayDeclineInk => isDark ? const Color(0xFFFF8178) : live;

  /// Ladrilho do "Como funciona".
  List<Color> get ticketTile => isDark
      ? [
          AppColors.white.withValues(alpha: 0.13),
          AppColors.white.withValues(alpha: 0.06),
        ]
      : [surfaceRaised, surfaceRaised];
  Color get ticketTileInk =>
      isDark ? const Color(0xFFE2E2E8) : const Color(0xFF3A3A3E);

  // ── Confirmação ───────────────────────────────────────────────────────

  Color get ticketConfirmPanel => AppColors.win.withValues(alpha: 0.13);
  Color get ticketConfirmBody =>
      isDark ? const Color(0xFFC9E9D8) : const Color(0xFF2C5743);

  /// Luz que atravessa o bilhete. Branca não aparece no papel claro.
  Color get ticketSweep => isDark
      ? AppColors.white.withValues(alpha: 0.13)
      : AppColors.win.withValues(alpha: 0.16);

  // ── Rostos ────────────────────────────────────────────────────────────

  List<Color> get ticketViewerFace => isDark
      ? const [AppColors.white, Color(0xFFDADAE0)]
      : const [Color(0xFFF0EDE8), Color(0xFFD9D5CE)];

  /// Quem recusou, e o "+3" do grupo grande.
  Color get ticketQuietFace => isDark ? const Color(0xFF2A2A30) : surfaceRaised;
  Color get ticketQuietFaceInk =>
      isDark ? const Color(0xFFA8A8B2) : const Color(0xFF5F5F63);

  /// Disco tracejado do vazio.
  Color get ticketSeat => isDark ? const Color(0xFF1B1B20) : surfaceRaised;
  Color get ticketSeatDash =>
      isDark ? const Color(0xFF6F6F7A) : const Color(0xFF8A8A90);

  /// Texto e ícone da linha de estado.
  Color ticketTone(InviteTicketTone tone) => switch (tone) {
        InviteTicketTone.urgent => pending,
        InviteTicketTone.neutral => ticketSoft,
        InviteTicketTone.waiting => isDark ? const Color(0xFF9CC4FF) : invite,
        InviteTicketTone.declined => isDark ? const Color(0xFFFF9A92) : live,
        InviteTicketTone.confirmed => isDark ? const Color(0xFF4BE59A) : win,
        InviteTicketTone.review => isDark ? const Color(0xFFFF9A5C) : brandText,
        InviteTicketTone.muted => ticketMuted,
      };

  /// O mesmo tom no Histórico, um grau mais calmo.
  Color ticketQuietTone(InviteTicketTone tone) => switch (tone) {
        InviteTicketTone.confirmed when isDark => const Color(0xFF54D595),
        InviteTicketTone.declined when isDark => const Color(0xFFE98F88),
        _ => ticketTone(tone),
      };
}

/// Luz do canto superior direito do canhoto. Vale nos dois temas.
abstract final class TicketGlow {
  static const Color none = Color(0x00FFFFFF);
  static final Color justConfirmed = AppColors.win.withValues(alpha: 0.3);
  static final Color empty = const Color(0xFFFF7828).withValues(alpha: 0.26);

  static Color of(InviteTicketTone tone) => switch (tone) {
        InviteTicketTone.urgent =>
          const Color(0xFFFFB02E).withValues(alpha: 0.19),
        InviteTicketTone.waiting => AppColors.invite.withValues(alpha: 0.16),
        InviteTicketTone.declined =>
          const Color(0xFFFF6054).withValues(alpha: 0.2),
        InviteTicketTone.confirmed => AppColors.win.withValues(alpha: 0.24),
        InviteTicketTone.review =>
          const Color(0xFFFF7828).withValues(alpha: 0.2),
        InviteTicketTone.neutral || InviteTicketTone.muted => none,
      };
}

/// Fundos cheios com o texto de cima já escolhido: iguais nos dois temas.
abstract final class TicketSolid {
  static const List<Color> brand = [Color(0xFFFF8640), AppColors.brand];
  static const Color onBrand = Color(0xFF1A0700);
  static final Color brandEdge = AppColors.white.withValues(alpha: 0.45);
  static final List<BoxShadow> brandLift = [
    BoxShadow(
      color: AppColors.brand.withValues(alpha: 0.7),
      blurRadius: 24,
      spreadRadius: -12,
      offset: const Offset(0, 12),
    ),
  ];
  static final List<BoxShadow> brandBallLift = [
    BoxShadow(
      color: AppColors.brand.withValues(alpha: 0.6),
      blurRadius: 24,
      spreadRadius: -8,
      offset: const Offset(0, 10),
    ),
  ];

  static const Color urgency = AppColors.pending;
  static const Color onUrgency = Color(0xFF1A1400);

  static const List<Color> confirm = [Color(0xFF4BE59A), AppColors.win];
  static const Color onConfirm = Color(0xFF03210F);
  static final Color confirmEdge = AppColors.white.withValues(alpha: 0.5);
}

/// Selo sobre o rosto: a forma do ícone diz o estado, a cor só reforça.
abstract final class TicketSeal {
  static ({IconData icon, Color fill, Color ink})? of(InviteFaceState state) =>
      switch (state) {
        InviteFaceState.none => null,
        InviteFaceState.accepted => (
            icon: Icons.check_rounded,
            fill: AppColors.win,
            ink: TicketSolid.onConfirm,
          ),
        InviteFaceState.waiting => (
            icon: Icons.hourglass_top_rounded,
            fill: const Color(0xFF44444E),
            ink: AppColors.onSurface,
          ),
        InviteFaceState.mine => (
            icon: Icons.hourglass_top_rounded,
            fill: TicketSolid.urgency,
            ink: TicketSolid.onUrgency,
          ),
        InviteFaceState.declined => (
            icon: Icons.close_rounded,
            fill: const Color(0xFFD92D23),
            ink: AppColors.white,
          ),
        InviteFaceState.arrived => (
            icon: Icons.place_rounded,
            fill: AppColors.win,
            ink: TicketSolid.onConfirm,
          ),
      };
}

/// Tons pastel dos rostos sem foto, sempre com a mesma tinta escura.
abstract final class TicketFaceTint {
  static const Color ink = Color(0xFF131317);

  static const List<List<Color>> tints = [
    [Color(0xFFA3D0FF), Color(0xFF6CB8FF)],
    [Color(0xFFFFB199), Color(0xFFFF8F70)],
    [Color(0xFFD9C4FF), Color(0xFFBB9BF8)],
    [Color(0xFFFFE08A), Color(0xFFF4C543)],
    [Color(0xFFFFC0DA), Color(0xFFF592BC)],
    [Color(0xFFA5EBD3), Color(0xFF62D2AE)],
  ];

  // Semente escolhida para espalhar nomes curtos pelos seis tons.
  static const int _seed = 25;
  static const int _factor = 37;
  static const int _mask = 0x3FFFFFFF;

  /// Sempre o mesmo tom para a mesma pessoa, em qualquer lugar da tela. Não
  /// usa `hashCode`, que o Dart não promete manter entre versões.
  static List<Color> of(String uid) {
    final hash = uid.codeUnits.fold(
      _seed,
      (hash, unit) => (hash * _factor + unit) & _mask,
    );
    return tints[(hash >> 4) % tints.length];
  }
}
