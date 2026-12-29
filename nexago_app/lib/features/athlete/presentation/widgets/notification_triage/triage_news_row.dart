import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import '../../../domain/notification_triage/notification_triage_rules.dart';
import 'triage_news_handlers.dart';
import 'triage_news_style.dart';
import 'triage_news_swipe.dart';
import 'triage_news_target.dart';

/// Uma novidade solta: linha sem cartão, com os gestos de deslizar e segurar.
class TriageNewsRowTile extends StatelessWidget {
  const TriageNewsRowTile({
    super.key,
    required this.item,
    required this.isPresent,
    required this.openRow,
    required this.handlers,
  });

  /// Metade do respiro entre duas linhas.
  static const double _gap = 9;

  final TriageItem item;
  final bool isPresent;
  final ValueNotifier<String?> openRow;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) => TriageNewsSwipe(
    id: item.id,
    isUnread: item.isUnread,
    isPresent: isPresent,
    openRow: openRow,
    onMarkRead: () => handlers.onMarkRead(item.id),
    onDismiss: () => handlers.onDismiss(item.id),
    child: TriageNewsTarget(
      item: item,
      handlers: handlers,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kTriageNewsSideInset,
          _gap,
          kTriageNewsSideInset,
          0,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            _IconTile(item: item),
            Expanded(
              child: _RowContent(item: item, handlers: handlers),
            ),
          ],
        ),
      ),
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.item});

  static const double _size = 40;

  final TriageItem item;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final tone = item.presentation.iconColor;
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: _size,
        height: _size,
        margin: const EdgeInsets.only(top: 1, bottom: TriageNewsRowTile._gap),
        decoration: BoxDecoration(
          // O `iconBackground` do modelo às vezes é um tom fixo do escuro.
          color: item.isUnread
              ? tone.withValues(alpha: 0.15)
              : style.readIconFill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          item.presentation.icon,
          size: 21,
          color: item.isUnread
              ? style.iconTone(tone)
              : style.colors.onSurfaceMuted,
        ),
      ),
    );
  }
}

class _RowContent extends StatelessWidget {
  const _RowContent({required this.item, required this.handlers});

  final TriageItem item;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final action = _action();
    final isBeside = action != null && _fitsBeside(context, action.label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: _headline(style)),
        const SizedBox(height: 1),
        if (isBeside)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: _details(style, bodyLines: 3)),
              action,
            ],
          )
        else
          _details(style),
        // O alvo de 44 do botão já traz o respiro de baixo.
        if (action != null && !isBeside)
          action
        else
          const SizedBox(height: TriageNewsRowTile._gap),
      ],
    );
  }

  /// Só o que resolve algo; consultar é tocar a linha.
  TriageNewsActionButton? _action() {
    final label = item.primaryAction?.label;
    if (label == null || !item.hasDestination) return null;
    if (isViewOnlyActionLabel(label)) return null;
    return TriageNewsActionButton(item: item, label: label, handlers: handlers);
  }

  /// Rótulo curto ("Entrar", "Pagar") fica ao lado do corpo; o comprido, ou a
  /// fonte grande do aparelho, espremeria o texto e vai para baixo.
  static bool _fitsBeside(BuildContext context, String label) =>
      label.length <= _besideMaxLetters &&
      MediaQuery.textScalerOf(context).scale(_bodySize) <= _besideMaxScaled;

  static const int _besideMaxLetters = 7;
  static const double _bodySize = 14;
  static const double _besideMaxScaled = 16;

  Widget _headline(TriageNewsStyle style) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Expanded(
        child: Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style.title(isUnread: item.isUnread),
        ),
      ),
      const SizedBox(width: 8),
      Text.rich(
        TextSpan(
          children: [
            if (item.isUnread)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: TriageUnreadDot(
                    key: Key('triage-news-dot-${item.id}'),
                  ),
                ),
              ),
            TextSpan(text: item.timeLabel),
          ],
        ),
        style: style.time,
      ),
    ],
  );

  /// Ao lado do botão o texto perde largura: ganha uma linha para o horário do
  /// convite não sumir.
  Widget _details(TriageNewsStyle style, {int bodyLines = 2}) =>
      ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.body.isNotEmpty)
              Text(
                item.body,
                maxLines: bodyLines,
                overflow: TextOverflow.ellipsis,
                style: style.body(isUnread: item.isUnread),
              ),
            if (item.statusLine case final status?)
              TriageNewsStatusLine(status: status, item: item),
          ],
        ),
      );
}

class TriageUnreadDot extends StatelessWidget {
  const TriageUnreadDot({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 9,
    child: DecoratedBox(
      decoration: BoxDecoration(color: AppColors.brand, shape: BoxShape.circle),
    ),
  );
}

/// "Você aceitou o convite" / "Você recusou o convite".
class TriageNewsStatusLine extends StatelessWidget {
  const TriageNewsStatusLine({
    super.key,
    required this.status,
    required this.item,
  });

  final String status;
  final TriageItem item;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final isPositive = item.presentation.iconColor == AppColors.win;
    final color = isPositive
        ? style.colors.win
        : style.titleOf(isUnread: false);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        spacing: 6,
        children: [
          Icon(
            isPositive ? Icons.check_rounded : Icons.close_rounded,
            size: 16,
            color: color,
          ),
          Flexible(
            child: Text(
              status,
              style: AppTypography.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
