import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';

const Color _onBrand = Color(0xFF0A0A0A);

/// Botão laranja cheio; [compact] é o "Participar" da linha do brinde.
class PrizePrimaryButton extends StatelessWidget {
  const PrizePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 44.0 : 50.0;
    return SizedBox(
      height: height,
      width: compact ? null : double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: _onBrand,
          disabledBackgroundColor: AppColors.brand.withValues(alpha: 0.45),
          disabledForegroundColor: _onBrand.withValues(alpha: 0.7),
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
          ),
        ),
        child: _ButtonContent(
          label: label,
          icon: icon,
          busy: busy,
          compact: compact,
          color: _onBrand,
        ),
      ),
    );
  }
}

/// Botão de contorno na superfície do tema ("Participando", "Salvar").
class PrizeGhostButton extends StatelessWidget {
  const PrizeGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: compact ? 44 : 50,
      width: compact ? null : double.infinity,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.surfaceRaised,
          foregroundColor: colors.onSurface,
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.16)),
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
          ),
        ),
        child: _ButtonContent(
          label: label,
          icon: icon,
          busy: busy,
          compact: compact,
          color: colors.onSurface,
        ),
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.busy,
    required this.compact,
    required this.color,
  });

  final String label;
  final IconData? icon;
  final bool busy;
  final bool compact;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
      );
    }
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: compact ? 13 : 15,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
    if (icon == null) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 16 : 18, color: color),
        const SizedBox(width: 6),
        Flexible(child: text),
      ],
    );
  }
}
