import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

class BookingDetailsActionsSection extends StatelessWidget {
  const BookingDetailsActionsSection({
    super.key,
    required this.onDirections,
    required this.onShare,
    required this.onCancel,
    this.onReschedule,
    this.rescheduleHint,
    this.onOrderAtCourt,
    this.shareLoading = false,
    this.canCancel = true,
    this.actionsEnabled = true,
    this.showCancel = true,
    this.cancelHint,
  });

  final VoidCallback onDirections;
  final VoidCallback onShare;
  final VoidCallback? onCancel;

  /// Remarcar (outro dia/horário) — `null` esconde o botão.
  final VoidCallback? onReschedule;

  /// Por que não dá para remarcar pelo app (prazo ou já remarcou) — sem botão.
  final String? rescheduleHint;

  /// Peça na quadra — `null` quando a reserva não tem `arenaId` conhecido.
  final VoidCallback? onOrderAtCourt;
  final bool shareLoading;
  final bool canCancel;
  final bool actionsEnabled;

  /// Convidado não cancela a reserva de outro atleta: o botão nem aparece.
  final bool showCancel;

  /// Por que "Cancelar reserva" está desligado — só quando o prazo acabou.
  final String? cancelHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'AÇÕES',
          style: AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: context.themeColors.onSurfaceMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),
        if (onOrderAtCourt != null) ...[
          _ActionButton(
            label: 'Peça na quadra',
            icon: Icons.local_bar_outlined,
            onTap: actionsEnabled ? onOrderAtCourt : null,
          ),
          const SizedBox(height: 8),
        ],
        _ActionButton(
          label: 'Como chegar',
          icon: Icons.near_me_outlined,
          onTap: actionsEnabled ? onDirections : null,
        ),
        const SizedBox(height: 8),
        _ActionButton(
          label: shareLoading ? 'Compartilhando...' : 'Compartilhar reserva',
          icon: Icons.ios_share_rounded,
          onTap: actionsEnabled && !shareLoading ? onShare : null,
        ),
        if (onReschedule != null) ...[
          const SizedBox(height: 8),
          _ActionButton(
            label: 'Remarcar reserva',
            icon: Icons.event_repeat_rounded,
            onTap: onReschedule,
          ),
        ] else if (rescheduleHint != null) ...[
          const SizedBox(height: 8),
          Text(
            rescheduleHint!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.themeColors.onSurfaceMuted,
                  height: 1.35,
                ),
          ),
        ],
        if (showCancel) ...[
          const SizedBox(height: 8),
          _ActionButton(
            label: 'Cancelar reserva',
            icon: Icons.cancel_outlined,
            onTap: canCancel ? onCancel : null,
            danger: true,
          ),
          if (cancelHint != null) ...[
            const SizedBox(height: 6),
            Text(
              cancelHint!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.themeColors.onSurfaceMuted,
                    height: 1.35,
                  ),
            ),
          ],
        ],
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFE57373) : AppColors.brand;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: color),
        label: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: onTap == null ? color.withValues(alpha: 0.4) : color,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}
