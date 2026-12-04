import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Tom das etiquetas do sorteio.
enum PrizeTagTone { open, registered, neutral, live }

/// Etiqueta em mono caixa alta ("ABERTO A TODOS", "SÓ INSCRITOS"…).
class PrizeTag extends StatelessWidget {
  const PrizeTag({super.key, required this.label, required this.tone});

  final String label;
  final PrizeTagTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final filled = tone == PrizeTagTone.live;
    final color = switch (tone) {
      PrizeTagTone.open => colors.win,
      PrizeTagTone.registered => colors.brandText,
      PrizeTagTone.neutral => colors.onSurfaceMuted,
      PrizeTagTone.live => AppColors.white,
    };
    final border = switch (tone) {
      PrizeTagTone.live => AppColors.live,
      _ => color.withValues(alpha: 0.5),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? AppColors.live : null,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        style: AppTypography.mono(
          fontSize: 10,
          letterSpacing: 1,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Foto do brinde num quadrado arredondado; sem foto, o ícone de presente.
class PrizeImage extends StatelessWidget {
  const PrizeImage({super.key, required this.imageUrl, this.size = 64});

  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final icon = Icon(
      Icons.card_giftcard_rounded,
      size: size * 0.42,
      color: colors.brandText,
    );
    final url = imageUrl;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? icon
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => icon,
              errorWidget: (_, _, _) => icon,
            ),
    );
  }
}

/// Rótulo de seção em mono caixa alta.
class PrizeSectionLabel extends StatelessWidget {
  const PrizeSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppTypography.mono(
        fontSize: 10,
        letterSpacing: 1.6,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

/// Faixa de aviso com ícone (cadeado, informação, alerta).
class PrizeNotice extends StatelessWidget {
  const PrizeNotice({
    super.key,
    required this.icon,
    required this.text,
    this.tone,
  });

  final IconData icon;
  final String text;

  /// Cor do ícone; padrão, o texto apagado.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: tone ?? colors.onSurfaceMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodyS.copyWith(
                color: colors.onSurface.withValues(alpha: 0.78),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card de superfície do sorteio.
class PrizeCard extends StatelessWidget {
  const PrizeCard({super.key, required this.child, this.highlight = false});

  final Widget child;

  /// Borda e degradê laranja (número da sorte, "você está neste brinde").
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight ? null : colors.surfaceCard,
        gradient: highlight
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.brand.withValues(alpha: colors.isDark ? 0.18 : 0.1),
                  colors.surfaceCard,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlight
              ? AppColors.brand.withValues(alpha: 0.35)
              : colors.onSurface.withValues(alpha: 0.08),
        ),
      ),
      child: child,
    );
  }
}
