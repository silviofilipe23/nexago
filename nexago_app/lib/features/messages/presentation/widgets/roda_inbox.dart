import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../professor_mode/domain/professor_availability.dart';
import '../../domain/inbox_sections.dart';
import '../../domain/messages.dart';
import 'roda_dock.dart';
import 'roda_list.dart';
import 'roda_style.dart';
import 'roda_wheel.dart';

/// Caixa de entrada do atleta ("Roda"): a roda de conversas, o segmentado,
/// os blocos por contexto e a doca de busca embaixo. Só apresentação: dados,
/// filtro e navegação vêm de `MessagesInboxPage`.
class RodaInbox extends StatefulWidget {
  const RodaInbox({
    super.key,
    required this.conversations,
    required this.failed,
    required this.viewerUid,
    required this.now,
    required this.filter,
    required this.lessons,
    required this.onFilter,
    required this.onOpen,
    required this.onNew,
    required this.onBack,
    required this.onRefresh,
    this.selectedId,
  });

  /// `null` enquanto não chega (ou quando [failed]).
  final List<Conversation>? conversations;
  final bool failed;
  final String viewerUid;
  final DateTime now;
  final InboxFilter filter;

  /// Particulares do aluno: de onde sai a remarcação pendente.
  final List<PrivateLesson> lessons;
  final ValueChanged<InboxFilter> onFilter;
  final ValueChanged<Conversation> onOpen;

  /// Abre a folha; termina quando ela fecha.
  final Future<void> Function() onNew;
  final VoidCallback onBack;
  final VoidCallback onRefresh;

  /// Conversa aberta no painel ao lado (tablet).
  final String? selectedId;

  @override
  State<RodaInbox> createState() => _RodaInboxState();
}

class _RodaInboxState extends State<RodaInbox> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _wheel = GlobalKey<RodaWheelState>();
  bool _refreshing = false;
  bool _sheetOpen = false;

  bool get _searching => _focus.hasFocus || _search.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onFocus() {
    setState(() {});
    if (_focus.hasFocus) _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _closeSearch() {
    _search.clear();
    _focus.unfocus();
    setState(() {});
    _toTop();
  }

  Future<void> _openSheet() async {
    setState(() => _sheetOpen = true);
    await widget.onNew();
    if (mounted) setState(() => _sheetOpen = false);
  }

  Future<void> _refresh() async {
    HapticFeedback.mediumImpact();
    setState(() => _refreshing = true);
    widget.onRefresh();
    await _wheel.currentState?.turn();
    if (mounted) setState(() => _refreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final all = widget.conversations;
    final found = all == null
        ? null
        : filterInbox(
            all,
            viewerUid: widget.viewerUid,
            filter: widget.filter,
            query: _search.text,
          );
    final duration = RodaMotion.of(context, 460);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: AnimatedScale(
        // Com a folha aberta, a tela recua um pouco atrás dela.
        scale: _sheetOpen ? 0.94 : 1,
        duration: duration,
        curve: RodaMotion.ease,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final inset = NexaContentWidth.insetFor(box.maxWidth);
                  final dockInset = NexaContentWidth.insetFor(
                    box.maxWidth - 28,
                    maxWidth: RodaMetrics.maxDockWidth,
                  );
                  final dockBottom = RodaMetrics.dockBottom(
                    context,
                    keyboard: keyboard,
                    focus: _searching ? 1 : 0,
                  );
                  final dockTop = dockBottom +
                      RodaDock.heightOf(context, searching: _searching);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: _content(context, found, inset, dockTop + 34),
                      ),
                      AnimatedPositioned(
                        duration: duration,
                        curve: RodaMotion.ease,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: dockTop + 14,
                        child: LayoutBuilder(
                          builder: (_, b) =>
                              RodaFade(height: b.maxHeight, fromTop: false),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: duration,
                        curve: RodaMotion.spring,
                        left: 14 + dockInset,
                        right: 14 + dockInset,
                        bottom: dockBottom,
                        child: RodaDock(
                          controller: _search,
                          focusNode: _focus,
                          searching: _searching,
                          found: found?.length,
                          onChanged: () {
                            setState(() {});
                            _toTop();
                          },
                          onNew: _openSheet,
                          onCloseSearch: _closeSearch,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final colors = context.themeColors;
    final all = widget.conversations;
    final unread =
        all == null ? null : unreadConversations(all, widget.viewerUid);
    final subtitle = _refreshing
        ? 'Atualizando…'
        : switch (unread) {
            null => widget.failed ? 'Não carregou' : 'Carregando…',
            0 => 'Tudo em dia',
            1 => '1 não lida',
            final n => '$n não lidas',
          };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + RodaMetrics.topGap,
        16,
        6,
      ),
      child: NexaContentWidth(
        child: Row(
          children: [
            RodaRoundButton(
              icon: Icons.arrow_back_rounded,
              label: 'Voltar',
              onTap: widget.onBack,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Mensagens',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rodaSora(22, 28, FontWeight.w800, colors.onSurface,
                          spacing: -0.8),
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      subtitle,
                      key: const Key('messages-subtitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rodaSora(
                          13, 18, FontWeight.w600, colors.onSurfaceMuted,
                          spacing: 0),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Conversation>? found,
    double inset,
    double bottom,
  ) {
    final all = widget.conversations;
    if (all == null) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
        child: Column(
          children: [
            RodaGhostWheel(
              icon: widget.failed ? Icons.cloud_off_rounded : null,
            ),
            if (widget.failed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: RodaMessage(
                  key: const Key('messages-error'),
                  title: 'Não foi possível carregar suas mensagens',
                  actionKey: const Key('messages-retry'),
                  actionLabel: 'Tentar de novo',
                  onAction: widget.onRefresh,
                ),
              )
            else
              const RodaListSkeleton(),
          ],
        ),
      );
    }

    final searching = _searching;
    return CustomScrollView(
      key: const Key('messages-scroll'),
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverRefreshControl(
          refreshTriggerPullDistance: 84,
          refreshIndicatorExtent: 58,
          onRefresh: searching ? null : _refresh,
          builder: searching
              ? (_, _, _, _, _) => const SizedBox.shrink()
              : _refreshIndicator,
        ),
        if (all.isEmpty) ...[
          const SliverToBoxAdapter(
            child: RodaGhostWheel(icon: Icons.chat_bubble_outline_rounded),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, bottom),
              child: const RodaMessage(
                key: Key('messages-empty'),
                title: 'Nenhuma conversa ainda',
                body: 'Toque em "+" para falar com seu professor.',
              ),
            ),
          ),
        ] else ...[
          if (wheelOrder(all) case final open when open.isNotEmpty)
            SliverToBoxAdapter(child: _wheelSliver(context, open, searching)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _FilterHeader(
              inset: inset,
              child: RodaSegmented(
                options: [
                  InboxFilter.all,
                  InboxFilter.unread,
                  InboxFilter.classes,
                  if (all.any((c) => c.isArena)) InboxFilter.arenas,
                ],
                selected: widget.filter,
                unread: unreadConversations(all, widget.viewerUid),
                onSelect: widget.onFilter,
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
            sliver: SliverList.list(children: _groups(all, found!)),
          ),
        ],
      ],
    );
  }

  Widget _wheelSliver(
    BuildContext context,
    List<Conversation> open,
    bool searching,
  ) {
    final wheel = RodaWheel(
      key: _wheel,
      viewerUid: widget.viewerUid,
      onOpen: widget.onOpen,
      entries: [
        for (final c in open)
          RodaWheelEntry(
            conversation: c,
            name: conversationNameParts(c, widget.viewerUid).name,
            shortName: conversationShortName(c, widget.viewerUid),
            role: conversationSubtitle(c, widget.viewerUid, withArena: false),
            unread: c.unreadFor(widget.viewerUid),
            pending: _pendingOf(c) != null,
            semanticLabel: _semanticLabel(c),
          ),
      ],
    );
    return RodaReveal(
      visible: !searching,
      keepAlive: true,
      child: ClipRect(
        // Ao rolar, a roda fica um pouco para trás e some.
        child: AnimatedBuilder(
          animation: _scroll,
          child: wheel,
          builder: (context, child) {
            final up = _scroll.hasClients && _scroll.offset > 0
                ? _scroll.offset
                : 0.0;
            return Opacity(
              opacity: (1 - (up - 40) / 150).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, up * 0.45),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }

  PrivateLesson? _pendingOf(Conversation c) => pendingRescheduleLesson(
        conversationLessons(c, widget.lessons, widget.now),
      );

  String _semanticLabel(Conversation c) {
    final unread = c.unreadFor(widget.viewerUid);
    final lesson = _pendingOf(c);
    final to = lesson?.pendingReschedule?.startAt;
    final when = lesson == null || to == null
        ? null
        : rescheduleShortLabels(lesson.startAt, to);
    return [
      conversationNameParts(c, widget.viewerUid).name,
      conversationSubtitle(c, widget.viewerUid),
      if (unread > 0) '$unread não lida${unread == 1 ? '' : 's'}',
      if (when != null)
        'remarcação pendente: de ${when.from} para ${when.to}',
    ].join(', ');
  }

  List<Widget> _groups(List<Conversation> all, List<Conversation> found) {
    final ids = {for (final c in found) c.id};
    return [
      for (final g in groupInbox(all))
        RodaReveal(
          key: Key('messages-section-${g.section.name}'),
          visible: g.items.any((c) => ids.contains(c.id)),
          child: RodaSection(
            label: inboxSectionLabel(g.section, g.items.length),
            flat: g.section == InboxSection.closed,
            children: [
              for (final c in g.items)
                RodaReveal(
                  key: ValueKey('messages-row-${c.id}'),
                  visible: ids.contains(c.id),
                  child: RodaConversationRow(
                    key: Key('conversation-${c.id}'),
                    conversation: c,
                    viewerUid: widget.viewerUid,
                    now: widget.now,
                    semanticLabel: _semanticLabel(c),
                    pending: _pendingOf(c),
                    selected: c.id == widget.selectedId,
                    onTap: () => widget.onOpen(c),
                  ),
                ),
            ],
          ),
        ),
      if (found.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 44, 24, 0),
          child: RodaMessage(
            key: Key('messages-nothing'),
            title: 'Nada por aqui',
            body: 'Tente outro nome ou volte para Todas.',
          ),
        ),
    ];
  }

  Widget _refreshIndicator(
    BuildContext context,
    RefreshIndicatorMode mode,
    double pulled,
    double trigger,
    double extent,
  ) {
    final loading = mode == RefreshIndicatorMode.refresh ||
        mode == RefreshIndicatorMode.armed;
    final still = MediaQuery.disableAnimationsOf(context);
    return OverflowBox(
      maxHeight: double.infinity,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: (pulled * 0.32).clamp(0.0, 14.0)),
        child: Opacity(
          opacity: loading ? 1 : ((pulled - 14) / 26).clamp(0.0, 1.0),
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(
              value: loading
                  ? (still ? 0.3 : null)
                  : (pulled / trigger).clamp(0.0, 1.0),
              strokeWidth: 3.5,
              strokeCap: StrokeCap.round,
              color: AppColors.brand,
              backgroundColor: context.themeColors.rodaIdle,
              semanticsLabel: 'Atualizando',
            ),
          ),
        ),
      ),
    );
  }
}

/// O segmentado preso no topo, com a lista sumindo por baixo.
class _FilterHeader extends SliverPersistentHeaderDelegate {
  const _FilterHeader({required this.child, required this.inset});

  final Widget child;
  final double inset;

  @override
  double get minExtent => 62;

  @override
  double get maxExtent => 62;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      Stack(
        children: [
          const RodaFade(height: 62, fromTop: true),
          Positioned(
            left: 16 + inset,
            right: 16 + inset,
            top: 4,
            child: child,
          ),
        ],
      );

  @override
  bool shouldRebuild(_FilterHeader old) => true;
}
