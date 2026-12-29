import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_news_handlers.dart';
import 'triage_news_pile_block.dart';
import 'triage_news_presence.dart';
import 'triage_news_reveal.dart';
import 'triage_news_row.dart';
import 'triage_news_style.dart';

/// "Novidades": o cabeçalho e as linhas, com a pilha de cada torneio no meio.
/// Entra num [CustomScrollView]; sem novidades à vista não ocupa nada.
class TriageNewsSliver extends StatelessWidget {
  const TriageNewsSliver({
    super.key,
    required this.triage,
    required this.horizontalInset,
    required this.onOpen,
    required this.onAction,
    required this.onMarkRead,
    required this.onDismiss,
    required this.onTogglePile,
    required this.onMarkPileRead,
    required this.onDismissPile,
  });

  final NotificationTriage triage;

  /// Margem extra de cada lado (tablet), somada aos 20 da tela.
  final double horizontalInset;

  /// Tocar a linha: a página abre o destino.
  final void Function(TriageItem item) onOpen;

  /// O botão da ação da linha.
  final void Function(TriageItem item) onAction;
  final void Function(String id) onMarkRead;
  final void Function(String id) onDismiss;
  final void Function(String tournamentId) onTogglePile;
  final void Function(String tournamentId) onMarkPileRead;
  final void Function(String tournamentId) onDismissPile;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: horizontalInset),
    sliver: SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: TriageNewsReveal(
            isVisible: triage.news.isNotEmpty,
            child: _NewsHeader(unreadCount: _unreadCount),
          ),
        ),
        TriageNewsPresence<TriageNewsEntry>(
          items: triage.news,
          keyOf: (entry) => entry.key,
          builder: (_, entries) => _NewsList(
            entries: entries,
            handlers: TriageNewsHandlers(
              onOpen: onOpen,
              onAction: onAction,
              onMarkRead: onMarkRead,
              onDismiss: onDismiss,
              onTogglePile: onTogglePile,
              onMarkPileRead: onMarkPileRead,
              onDismissPile: onDismissPile,
            ),
          ),
        ),
      ],
    ),
  );

  /// Zero quando toda não lida está numa pilha, que já diz quantas tem.
  int get _unreadCount {
    final hasLooseUnread = triage.news.any(
      (entry) => entry is TriageNewsRow && entry.item.isUnread,
    );
    if (!hasLooseUnread) return 0;
    return triage.news.fold(
      0,
      (total, entry) =>
          total +
          switch (entry) {
            TriageNewsRow(:final item) => item.isUnread ? 1 : 0,
            TriageNewsPile(:final unreadCount) => unreadCount,
          },
    );
  }
}

class _NewsHeader extends StatelessWidget {
  const _NewsHeader({required this.unreadCount});

  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kTriageNewsSideInset,
        26,
        kTriageNewsSideInset,
        8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 12,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Novidades',
                style: AppTypography.soraRegular(
                  fontSize: 18,
                  color: style.colors.onSurface,
                  letterSpacing: -0.3,
                  height: 1.3,
                ),
              ),
            ),
          ),
          if (unreadCount > 0)
            Text(triageUnreadLabel(unreadCount), style: style.caption),
        ],
      ),
    );
  }
}

/// Guarda qual linha está com "Dispensar" à mostra; rolar a tela a fecha.
class _NewsList extends StatefulWidget {
  const _NewsList({required this.entries, required this.handlers});

  final List<TriagePresent<TriageNewsEntry>> entries;
  final TriageNewsHandlers handlers;

  @override
  State<_NewsList> createState() => _NewsListState();
}

class _NewsListState extends State<_NewsList> {
  final ValueNotifier<String?> _openRow = ValueNotifier(null);
  ValueNotifier<bool>? _scrolling;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrolling = Scrollable.maybeOf(context)?.position.isScrollingNotifier;
    if (scrolling == _scrolling) return;
    _scrolling?.removeListener(_onScroll);
    _scrolling = scrolling?..addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrolling?.value ?? false) _openRow.value = null;
  }

  @override
  void dispose() {
    _scrolling?.removeListener(_onScroll);
    _openRow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    return SliverList.builder(
      itemCount: entries.length,
      // Quem muda de lugar leva o estado (deslize, saída) junto.
      findChildIndexCallback: (key) {
        final index = entries.indexWhere((e) => ValueKey(e.key) == key);
        return index < 0 ? null : index;
      },
      itemBuilder: (_, index) => _entry(entries[index]),
    );
  }

  Widget _entry(TriagePresent<TriageNewsEntry> entry) => TriageNewsReveal(
    key: ValueKey(entry.key),
    isVisible: entry.isPresent,
    entersAnimated: entry.isNew,
    child: switch (entry.item) {
      TriageNewsRow(:final item) => TriageNewsRowTile(
        item: item,
        isPresent: entry.isPresent,
        openRow: _openRow,
        handlers: widget.handlers,
      ),
      final TriageNewsPile pile => TriageNewsPileBlock(
        pile: pile,
        handlers: widget.handlers,
      ),
    },
  );
}
