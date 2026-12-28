import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/athlete_home_pending_items.dart';
import '../../../domain/home_pile/home_pile_card.dart';

/// As cores de um cartão da pilha. O fundo é um degradê opaco de [surface]
/// (o topo, que é também a aba) até [surfaceEdge] (a borda de baixo): dá para
/// medir contraste com qualquer um dos dois.
@immutable
class HomePilePalette {
  const HomePilePalette({
    required this.surface,
    required this.surfaceEdge,
    required this.accent,
    required this.onSurface,
    required this.onSurfaceMuted,
    required this.veil,
  });

  final Color surface;
  final Color surfaceEdge;

  /// Ícone e destaque de texto na cor da função, legível sobre o fundo.
  final Color accent;
  final Color onSurface;
  final Color onSurfaceMuted;

  /// Opaca. A pilha a aplica com transparência sobre os cartões de trás.
  final Color veil;

  /// O fundo do cartão, de cima para baixo.
  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      surface,
      Color.lerp(surface, surfaceEdge, _middle) ?? surfaceEdge,
      surfaceEdge,
    ],
    stops: const [0, 0.52, 1],
  );

  static const _middle = 0.75;
}

HomePilePalette homePilePaletteOf(BuildContext context, HomePileTone tone) {
  final colors = context.themeColors;
  return colors.isDark ? _dark(tone) : _light(colors, tone);
}

/// Fundos do protótipo aprovado: a cor da função quase apagada, para o texto
/// claro e o botão laranja mandarem.
HomePilePalette _dark(HomePileTone tone) {
  final (surface, edge, accent, muted) = switch (tone) {
    HomePileTone.good => (
      const Color(0xFF16402C),
      const Color(0xFF0A1611),
      AppColors.win,
      const Color(0xFFC9D6CF),
    ),
    HomePileTone.pending => (
      const Color(0xFF423510),
      const Color(0xFF16130A),
      AppColors.pending,
      const Color(0xFFD8D2BF),
    ),
    HomePileTone.alert => (
      const Color(0xFF591814),
      const Color(0xFF1A0A09),
      const Color(0xFFFF8A80),
      const Color(0xFFE3C8C5),
    ),
    HomePileTone.invite => (
      const Color(0xFF173B62),
      const Color(0xFF0B1623),
      AppColors.invite,
      const Color(0xFFC6D3E1),
    ),
    HomePileTone.nexago => (
      const Color(0xFF54280F),
      const Color(0xFF170C06),
      AppColors.brandHover,
      const Color(0xFFE0CDC2),
    ),
    HomePileTone.neutral => (
      const Color(0xFF34343B),
      const Color(0xFF131316),
      AppColors.onSurface,
      const Color(0xFFC9C9D0),
    ),
  };
  return HomePilePalette(
    surface: surface,
    surfaceEdge: edge,
    accent: accent,
    onSurface: AppColors.onSurface,
    onSurfaceMuted: muted,
    veil: AppColors.canvas,
  );
}

/// No claro o cartão é papel tingido: a mesma função, tinta escura por cima.
HomePilePalette _light(AppThemeColors colors, HomePileTone tone) {
  final (hue, strength) = switch (tone) {
    HomePileTone.good => (AppColors.win, 0.34),
    HomePileTone.pending => (AppColors.pending, 0.42),
    HomePileTone.alert => (AppColors.live, 0.24),
    HomePileTone.invite => (AppColors.invite, 0.42),
    HomePileTone.nexago => (AppColors.brand, 0.26),
    HomePileTone.neutral => (AppColors.onSurfaceMutedLight, 0.18),
  };
  final accent = tone == HomePileTone.neutral
      ? colors.onSurface
      : colors.readableTone(hue);
  return HomePilePalette(
    surface: _tint(hue, strength),
    surfaceEdge: _tint(hue, strength * 0.3),
    // O tom de texto do app foi medido no branco; aqui o papel é tingido.
    accent: Color.lerp(accent, AppColors.black, 0.22) ?? accent,
    onSurface: colors.onSurface,
    onSurfaceMuted:
        Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.5) ??
        colors.onSurface,
    // Escurecer papel tingido vira sujeira: no claro o fundo clareia o que
    // está longe.
    veil: AppColors.canvasLight,
  );
}

Color _tint(Color hue, double strength) =>
    Color.alphaBlend(hue.withValues(alpha: strength), AppColors.white);

IconData homePileIconOf(HomePileCard card) => switch (card) {
  HomePileFocusCard() => Icons.local_fire_department_rounded,
  HomePileBookingCard() => Icons.calendar_today_rounded,
  HomePileTrainingCard() => Icons.school_outlined,
  HomePilePendingCard(:final kind) => _pendingIcon(kind),
  HomePileRegistrationCard() => Icons.assignment_turned_in_outlined,
  HomePileFirstReserveCard() => Icons.stadium_outlined,
  HomePileFirstTournamentCard() => Icons.emoji_events_outlined,
  HomePileNewsCard() => Icons.auto_awesome_outlined,
};

IconData _pendingIcon(HomePendingKind kind) => switch (kind) {
  HomePendingKind.overdueCharges => Icons.receipt_long_rounded,
  HomePendingKind.bookingInvite => Icons.event_available_outlined,
  HomePendingKind.partnerInviteReceived => Icons.person_add_alt_1_outlined,
  HomePendingKind.tournamentReview => Icons.star_outline_rounded,
  HomePendingKind.partnerInviteWaiting => Icons.schedule_rounded,
  HomePendingKind.partnerInvitePayment => Icons.payments_outlined,
  HomePendingKind.trainingCenterInvite => Icons.school_outlined,
  HomePendingKind.trainingFeedback => Icons.chat_bubble_outline_rounded,
};
