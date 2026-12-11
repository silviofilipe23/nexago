import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_logic.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';

/// Quem está no jogo: organizador + uma linha por vaga com o estado
/// (confirmado / convidado / aberta). Vaga aberta ganha "Convidar" para o
/// organizador enquanto o jogo ainda monta o grupo.
class FriendlyMatchSlotsSection extends StatelessWidget {
  const FriendlyMatchSlotsSection({
    super.key,
    required this.match,
    required this.uid,
    required this.now,
    required this.busy,
    required this.onFillSlot,
  });

  final FriendlyMatch match;
  final String uid;
  final DateTime now;
  final bool busy;
  final ValueChanged<FriendlyMatchSlot> onFillSlot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final filling = match.status == FriendlyMatchStatus.filling;
    final canFill = filling && match.isOrganizer(uid);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Quem joga',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (filling)
                Text(
                  friendlyMatchMissingSlotsLabel(match),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _PersonRow(
            name: _withYou(match.organizerName, match.isOrganizer(uid)),
            statusLabel: 'Organizador',
            statusColor: colors.onSurfaceMuted,
          ),
          for (final slot in match.slots) _slotRow(context, slot, canFill),
        ],
      ),
    );
  }

  Widget _slotRow(BuildContext context, FriendlyMatchSlot slot, bool canFill) {
    final colors = context.themeColors;
    final open = slot.isOpenAt(now);
    final (label, color) = switch (slot.status) {
      FriendlySlotStatus.accepted => ('Confirmado', const Color(0xFF2E7D32)),
      _ when open && slot.status == FriendlySlotStatus.declined => (
          'Recusou · vaga aberta',
          colors.onSurfaceMuted
        ),
      _ when open => ('Não respondeu · vaga aberta', colors.onSurfaceMuted),
      FriendlySlotStatus.countered => (
          'Sugeriu outro horário',
          const Color(0xFFB98900)
        ),
      _ => ('Convidado', const Color(0xFFB98900)),
    };
    return _PersonRow(
      name: _withYou(slot.name, slot.uid == uid),
      statusLabel: label,
      statusColor: color,
      faded: open,
      action: canFill && open
          ? TextButton(
              onPressed: busy ? null : () => onFillSlot(slot),
              style: TextButton.styleFrom(foregroundColor: AppColors.brand),
              child: const Text(
                'Convidar',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
    );
  }
}

String _withYou(String name, bool isYou) => isYou ? '$name (você)' : name;

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.name,
    required this.statusLabel,
    required this.statusColor,
    this.faded = false,
    this.action,
  });

  final String name;
  final String statusLabel;
  final Color statusColor;
  final bool faded;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: faded ? colors.onSurfaceMuted : colors.onSurface,
                    decoration: faded ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  statusLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Avaliações já reveladas (por par): o que recebi de cada pessoa e o que
/// enviei. Pares ainda ocultos não aparecem.
class FriendlyMatchRevealedReviews extends StatelessWidget {
  const FriendlyMatchRevealedReviews({
    super.key,
    required this.match,
    required this.uid,
  });

  final FriendlyMatch match;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final received = match.reviewsReceivedBy(uid);
    final sent = match.reviews[uid] ?? const <String, FriendlyMatchReview>{};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Avaliações',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _ReviewGroup(
            title: 'Você recebeu',
            reviews: {
              for (final entry in received.entries)
                match.nameOf(entry.key): entry.value,
            },
          ),
          _ReviewGroup(
            title: 'Você enviou',
            reviews: {
              for (final entry in sent.entries)
                match.nameOf(entry.key): entry.value,
            },
          ),
        ],
      ),
    );
  }
}

class _ReviewGroup extends StatelessWidget {
  const _ReviewGroup({required this.title, required this.reviews});

  final String title;
  final Map<String, FriendlyMatchReview> reviews;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelMedium
                ?.copyWith(color: colors.onSurfaceMuted),
          ),
          const SizedBox(height: 4),
          if (reviews.isEmpty)
            Text(
              'Sem avaliação revelada.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceMuted),
            ),
          for (final entry in reviews.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.key,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Stars(count: entry.value.stars),
                    ],
                  ),
                  if (entry.value.comment?.isNotEmpty ?? false)
                    Text(
                      '“${entry.value.comment}”',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= count ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 16,
            color: const Color(0xFFB98900),
          ),
      ],
    );
  }
}
