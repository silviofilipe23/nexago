import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import '../../../domain/notification_triage/notification_triage_rules.dart';
import 'triage_news_handlers.dart';
import 'triage_news_presence.dart';
import 'triage_news_reveal.dart';
import 'triage_news_row.dart';
import 'triage_news_style.dart';
import 'triage_news_target.dart';

/// As notificações de um torneio na ordem em que chegaram, ligadas por um fio.
class TriageNewsTimeline extends StatelessWidget {
  const TriageNewsTimeline({
    super.key,
    required this.pile,
    required this.handlers,
  });

  final TriageNewsPile pile;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) => TriageNewsPresence<TriageItem>(
    items: pile.items,
    keyOf: (item) => item.id,
    builder: (context, items) {
      final firstId = pile.items.firstOrNull?.id;
      final lastId = pile.items.lastOrNull?.id;
      return Column(
        children: [
          for (final entry in items)
            TriageNewsReveal(
              key: ValueKey(entry.key),
              isVisible: entry.isPresent,
              entersAnimated: entry.isNew,
              child: _TimelineTile(
                item: entry.item,
                body: triagePileBody(entry.item.body, pile.title),
                isFirst: entry.key == firstId,
                isLast: entry.key == lastId,
                handlers: handlers,
              ),
            ),
        ],
      );
    },
  );
}

/// Dentro da pilha o nome do torneio já está no cabeçalho: "Copa Verão: check-in
/// aberto" vira "Check-in aberto".
String triagePileBody(String body, String pileTitle) {
  for (final mark in const [': ', ', ']) {
    final prefix = '$pileTitle$mark';
    if (!body.startsWith(prefix) || body.length == prefix.length) continue;
    final rest = body.substring(prefix.length);
    return rest[0].toUpperCase() + rest.substring(1);
  }
  return body;
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.item,
    required this.body,
    required this.isFirst,
    required this.isLast,
    required this.handlers,
  });

  static const double _topPadding = 10;
  static const double _railWidth = 24;

  final TriageItem item;
  final String body;
  final bool isFirst;
  final bool isLast;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final titleHeight = scaler.scale(15) * TriageNewsStyle.titleLineHeight;
    // Cabe "59 min" e "14/01" em mono, no tamanho de fonte do aparelho.
    final timeWidth = 16 + scaler.scale(12) * 4;
    final nodeCenter = _topPadding + titleHeight / 2;
    return TriageNewsTarget(
      item: item,
      handlers: handlers,
      child: Stack(
        children: [
          if (!(isFirst && isLast))
            Positioned(
              left: timeWidth + _railWidth / 2 - 1,
              top: isFirst ? nodeCenter : 0,
              bottom: isLast ? null : 0,
              height: isLast ? nodeCenter : null,
              width: 2,
              child: ColoredBox(color: style.rail),
            ),
          Positioned(
            left: timeWidth + _railWidth / 2 - _Node.size / 2,
            top: nodeCenter - _Node.size / 2,
            child: _Node(isUnread: item.isUnread),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, _topPadding, 16, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: timeWidth - 16,
                  height: titleHeight,
                  child: ExcludeSemantics(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item.timeLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: style.time,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _railWidth + 8),
                Expanded(child: _content(style)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(TriageNewsStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(
        child: Text(item.title, style: style.title(isUnread: item.isUnread)),
      ),
      if (body.isNotEmpty)
        ExcludeSemantics(
          child: Text(body, style: style.body(isUnread: item.isUnread)),
        ),
      if (item.statusLine case final status?)
        ExcludeSemantics(
          child: TriageNewsStatusLine(status: status, item: item),
        ),
      if (_answerLabel case final label?)
        TriageNewsActionButton(item: item, label: label, handlers: handlers),
    ],
  );

  /// Na pilha só fica o botão que resolve algo ("Pagar"): "Ver torneio" em
  /// cada linha repetiria o toque.
  String? get _answerLabel {
    final label = item.primaryAction?.label;
    if (label == null || !item.hasDestination) return null;
    return isAnswerActionLabel(label) ? label : null;
  }
}

/// O nó no fio: cheio na não lida, vazado na lida.
class _Node extends StatelessWidget {
  const _Node({required this.isUnread});

  static const double _dot = 12;
  static const double _gap = 3;
  static const double size = _dot + _gap * 2;

  final bool isUnread;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(_gap),
      decoration: BoxDecoration(color: style.pile, shape: BoxShape.circle),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isUnread ? AppColors.brand : style.pile,
          shape: BoxShape.circle,
          border: Border.all(
            color: isUnread ? AppColors.brand : style.readNode,
            width: 2,
          ),
        ),
      ),
    );
  }
}
