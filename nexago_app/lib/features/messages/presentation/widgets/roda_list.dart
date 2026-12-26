import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import '../../../professor_mode/domain/professor_availability.dart';
import '../../domain/inbox_sections.dart';
import '../../domain/messages.dart';
import 'roda_style.dart';

/// Controle segmentado da caixa, com o polegar que desliza.
class RodaSegmented extends StatelessWidget {
  const RodaSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.unread,
    required this.onSelect,
  });

  final List<InboxFilter> options;
  final InboxFilter selected;

  /// Conversas não lidas, ao lado de "Não lidas".
  final int unread;
  final ValueChanged<InboxFilter> onSelect;

  static const double height = 46;
  static const double _pad = 3;

  static String _label(InboxFilter f) => switch (f) {
        InboxFilter.all => 'Todas',
        InboxFilter.unread => 'Não lidas',
        InboxFilter.classes => 'Turmas',
        InboxFilter.arenas => 'Arenas',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Com quatro opções, "Não lidas" (que leva o número) fica mais larga.
    final weights = [
      for (final f in options)
        options.length > 3 && f == InboxFilter.unread ? 1.45 : 1.0,
    ];
    final total = weights.fold(0.0, (s, w) => s + w);
    final at = options.indexOf(selected);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Container(
        height: height,
        padding: const EdgeInsets.all(_pad),
        decoration: BoxDecoration(
          color: colors.rodaTrack,
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            double widthOf(int i) => box.maxWidth * weights[i] / total;
            final left = [for (var i = 0; i < at; i++) widthOf(i)]
                .fold(0.0, (s, w) => s + w);
            return Stack(
              children: [
                if (at >= 0)
                  AnimatedPositioned(
                    duration: RodaMotion.of(context, 420),
                    curve: RodaMotion.spring,
                    left: left,
                    top: 0,
                    bottom: 0,
                    width: widthOf(at),
                    child: DecoratedBox(
                      key: const Key('messages-filter-thumb'),
                      decoration: BoxDecoration(
                        color: colors.rodaThumb,
                        borderRadius: BorderRadius.circular(height / 2),
                        boxShadow: colors.rodaLift,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    for (var i = 0; i < options.length; i++)
                      SizedBox(
                        width: widthOf(i),
                        child: _option(context, options[i], i == at),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _option(BuildContext context, InboxFilter f, bool on) {
    final colors = context.themeColors;
    final count = f == InboxFilter.unread ? unread : 0;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      label: count > 0 ? '${_label(f)}, $count' : _label(f),
      excludeSemantics: true,
      onTap: () => onSelect(f),
      child: GestureDetector(
        key: Key('messages-filter-${f.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: RodaMotion.of(context, 260),
                    style: rodaSora(
                      14,
                      20,
                      FontWeight.w700,
                      on ? colors.onSurface : colors.rodaSoft,
                    ),
                    child: Text(_label(f)),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 7),
                    Text(
                      '$count',
                      style: rodaMono(
                        14,
                        20,
                        FontWeight.w800,
                        colors.isDark ? AppColors.brandHover : colors.brandText,
                        spacing: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bloco de um grupo: rótulo e as linhas, sem divisória.
class RodaSection extends StatelessWidget {
  const RodaSection({
    super.key,
    required this.label,
    required this.children,
    this.flat = false,
  });

  final String label;
  final List<Widget> children;

  /// Encerradas: sem o bloco atrás.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 4, 28, 6),
            child: Semantics(
              header: true,
              child: Text(
                label,
                style: rodaSora(
                    13.5, 20, FontWeight.w700, colors.onSurfaceMuted,
                    spacing: -0.1),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: flat ? null : colors.rodaBlock,
              borderRadius: BorderRadius.circular(28),
              border: flat || colors.isDark
                  ? null
                  : Border.all(color: colors.rodaHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Linha de uma conversa. Com remarcação pendente, a faixa amarela entra
/// embaixo e faz parte do mesmo toque.
class RodaConversationRow extends StatelessWidget {
  const RodaConversationRow({
    super.key,
    required this.conversation,
    required this.viewerUid,
    required this.now,
    required this.semanticLabel,
    required this.onTap,
    this.pending,
    this.selected = false,
  });

  final Conversation conversation;
  final String viewerUid;
  final DateTime now;

  /// Nome, papel, não lidas e pendência (o mesmo da roda).
  final String semanticLabel;
  final VoidCallback onTap;

  /// Particular com pedido de remarcação esperando resposta.
  final PrivateLesson? pending;

  /// Aberta no painel ao lado (tablet).
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final c = conversation;
    final parts = conversationNameParts(c, viewerUid);
    final unread = c.unreadFor(viewerUid);
    final preview = inboxPreview(c, viewerUid);
    final time = inboxTimeLabel(c.lastAt, now);
    final ink = c.closed ? colors.rodaSoft : colors.onSurface;
    final quiet = unread > 0 ? colors.onSurface : colors.onSurfaceMuted;
    final nameStyle =
        rodaSora(16, 21, FontWeight.w700, ink, spacing: -0.4);
    final lesson = pending;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$semanticLabel. $preview $time'.trim(),
      excludeSemantics: true,
      onTap: onTap,
      child: RodaPressable(
        color: selected
            ? colors.onSurface.withValues(alpha: 0.08)
            : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        pressedScale: 0.97,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, 0, 10, lesson == null ? 0 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    RodaAvatar.of(
                      context,
                      c,
                      viewerUid,
                      key: Key('conversation-avatar-${c.id}'),
                      size: 52,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: parts.detail.isEmpty
                                    ? Text(
                                        parts.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: nameStyle,
                                      )
                                    : Text.rich(
                                        TextSpan(
                                          text: parts.name,
                                          style: nameStyle,
                                          children: [
                                            TextSpan(
                                              text: '  ${parts.detail}',
                                              style: rodaSora(
                                                13,
                                                21,
                                                FontWeight.w600,
                                                colors.onSurfaceMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                time,
                                style: rodaMono(
                                    12.5, 16, FontWeight.w600, quiet),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 22),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: rodaSora(
                                      14,
                                      20,
                                      unread > 0
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      quiet,
                                    ),
                                  ),
                                ),
                                if (unread > 0) ...[
                                  const SizedBox(width: 10),
                                  RodaUnreadBadge(
                                    key: Key('conversation-unread-${c.id}'),
                                    count: unread,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (lesson?.pendingReschedule case final r?)
                _PendingStrip(
                  key: Key('conversation-pending-${c.id}'),
                  labels: rescheduleShortLabels(lesson!.startAt, r.startAt),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Remarcação pendente · Sáb 09:00 → Dom 10:00".
class _PendingStrip extends StatelessWidget {
  const _PendingStrip({super.key, required this.labels});

  final ({String from, String to}) labels;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = colors.pending;
    return Container(
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.pending.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Remarcação pendente',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rodaSora(13, 17, FontWeight.w700, ink, spacing: -0.1),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Text(
                        labels.from,
                        style: rodaMono(
                            17, 22, FontWeight.w600, colors.rodaSoft,
                            spacing: -0.5),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 19, color: ink),
                      const SizedBox(width: 8),
                      Text(
                        labels.to,
                        style: rodaMono(17, 22, FontWeight.w800, ink,
                            spacing: -0.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, size: 26, color: ink),
        ],
      ),
    );
  }
}

/// Os blocos enquanto a caixa não chega.
class RodaListSkeleton extends StatelessWidget {
  const RodaListSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando conversas',
        excludeSemantics: true,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: NexaSkeleton(
                height: RodaSegmented.height,
                radius: BorderRadius.all(Radius.circular(23)),
              ),
            ),
            const SizedBox(height: 16),
            for (final rows in const [2, 1])
              RodaSection(
                label: '',
                children: [
                  for (var i = 0; i < rows; i++)
                    const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Row(
                        children: [
                          NexaSkeleton.circle(size: 52),
                          SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                NexaSkeleton(width: 130, height: 15),
                                SizedBox(height: 10),
                                NexaSkeleton(height: 12),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
}
