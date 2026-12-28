import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';

import '../../../../../core/ui/app_snackbar.dart';
import '../../../domain/agenda/agenda_list_logic.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import '../agenda/agenda_month_picker_sheet.dart';
import 'agenda_sheet_filter_menu.dart';
import 'agenda_sheet_footer.dart';
import 'agenda_sheet_frame.dart';
import 'agenda_sheet_header.dart';
import 'agenda_sheet_list.dart';
import 'agenda_sheet_peek.dart';

const _openDuration = Duration(milliseconds: 380);
const _jumpDuration = Duration(milliseconds: 320);

/// A agenda inteira, que sobe de baixo. Fechada, espia o que vem "Depois" do
/// passe da frente; aberta, tem Próximos e Histórico, busca, filtro e ir para
/// data. A página mede os dois pontos de parada, em pixels.
class AgendaSheet extends StatefulWidget {
  const AgendaSheet({
    super.key,
    required this.controller,
    required this.peekHeight,
    required this.maxHeight,
    required this.allItems,
    required this.now,
    required this.peekItem,
    required this.onPickUpcoming,
    required this.onOpenItem,
    required this.onRowAction,
    required this.onSubscribeCalendar,
    this.upcomingFooter = const [],
    this.bottomInset = 0,
    this.onReserveCourt,
  });

  final DraggableScrollableController controller;
  final double peekHeight;
  final double maxHeight;
  final List<AthleteAgendaItem> allItems;
  final DateTime now;

  /// "Depois": o compromisso seguinte ao passe da frente.
  final AthleteAgendaItem? peekItem;

  /// Toque numa linha de Próximos: a página traz o passe para a frente.
  final ValueChanged<AthleteAgendaItem> onPickUpcoming;

  /// Toque numa linha do Histórico: abre o detalhe.
  final ValueChanged<AthleteAgendaItem> onOpenItem;
  final void Function(AthleteAgendaItem, AgendaPassActionKind) onRowAction;
  final VoidCallback onSubscribeCalendar;

  /// Cartões no fim de Próximos. Uma [AgendaSheetLinkRow] entra no cartão da
  /// assinatura do calendário; o resto vem antes dele.
  final List<Widget> upcomingFooter;

  /// Altura coberta pela barra de abas flutuante.
  final double bottomInset;

  /// Botão "Reservar quadra" de Próximos sem nada marcado; sem ele, só a
  /// frase.
  final VoidCallback? onReserveCourt;

  @override
  State<AgendaSheet> createState() => _AgendaSheetState();
}

class _AgendaSheetState extends State<AgendaSheet> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  /// Um bloco por aba e dia: alvo de "ir para data".
  final _sectionKeys = <String, GlobalKey>{};

  AthleteAgendaTimeTab _tab = AthleteAgendaTimeTab.upcoming;
  AthleteAgendaFilter _filter = AthleteAgendaFilter.all;
  String _query = '';
  bool _isSearching = false;
  bool _isOpen = false;

  AgendaSheetExtents _extents = const AgendaSheetExtents(min: 0, max: 1);
  ScrollController? _list;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onSheetMoved);
  }

  @override
  void didUpdateWidget(AgendaSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onSheetMoved);
    widget.controller.addListener(_onSheetMoved);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSheetMoved);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSheetMoved() {
    if (!widget.controller.isAttached) return;
    final progress = _extents.progressOf(widget.controller.size);
    if (progress >= 1) _isOpen = true;
    if (progress > 0 || !_isOpen) return;
    _isOpen = false;
    // A folha avisa também no meio de um build (quando a altura dela muda);
    // aí o setState espera o quadro terminar.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _closeSearch());
    } else {
      _closeSearch();
    }
  }

  void _closeSearch() {
    if (!mounted) return;
    _searchFocus.unfocus();
    if (!_isSearching) return;
    setState(() {
      _isSearching = false;
      _query = '';
      _searchController.clear();
    });
  }

  void _toggleSearch() {
    if (_isSearching) return _closeSearch();
    setState(() => _isSearching = true);
  }

  void _open() => _animateSheetTo(_extents.max);

  void _animateSheetTo(double size) {
    if (!widget.controller.isAttached) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.controller.jumpTo(size);
      return;
    }
    widget.controller.animateTo(
      size,
      duration: _openDuration,
      curve: Curves.easeOutCubic,
    );
  }

  /// Medida nova (teclado, fonte, tela girada): a folha fica onde estava,
  /// aberta ou fechada, e não no meio do caminho.
  void _syncExtents(AgendaSheetExtents next) {
    if (next == _extents) return;
    _extents = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.controller.isAttached) return;
      final target = _isOpen ? _extents.max : _extents.min;
      if ((widget.controller.size - target).abs() < 0.0005) return;
      widget.controller.jumpTo(target);
    });
  }

  GlobalKey _sectionKey(AthleteAgendaTimeTab tab, DateTime day) =>
      _sectionKeys.putIfAbsent('${tab.name}-${dateOnly(day)}', GlobalKey.new);

  List<AthleteAgendaItem> _scope(AthleteAgendaTimeTab tab) =>
      tab == AthleteAgendaTimeTab.past
      ? agendaHistoryScope(widget.allItems, now: widget.now)
      : agendaUpcomingScope(widget.allItems, now: widget.now);

  List<AthleteAgendaItem> _visible(AthleteAgendaTimeTab tab) => [
    for (final item in _scope(tab))
      if (matchesAgendaFilter(item, _filter) &&
          matchesAgendaQuery(item, _query))
        item,
  ];

  void _changeList(VoidCallback change) {
    setState(change);
    final list = _list;
    if (list != null && list.hasClients) list.jumpTo(0);
  }

  void _clearNarrowing() => _changeList(() {
    _filter = AthleteAgendaFilter.all;
    _isSearching = false;
    _query = '';
    _searchController.clear();
  });

  Future<void> _pickFilter(BuildContext anchor) async {
    _searchFocus.unfocus();
    final picked = await showAgendaSheetFilterMenu(
      anchor,
      selected: _filter,
      counts: countAgendaFilters(_scope(_tab)),
    );
    if (picked == null || !mounted) return;
    _changeList(() => _filter = picked);
  }

  /// Abre o mês e leva a lista ao dia tocado (ou ao bloco mais perto dele).
  /// Limpa filtro e busca: o dia escolhido pode ter só o que eles escondem.
  Future<void> _jumpToDate() async {
    _searchFocus.unfocus();
    final now = widget.now;
    final picked = await showAgendaMonthPicker(
      context,
      items: [
        for (final item in widget.allItems)
          if (!item.isCanceled) item,
      ],
      now: now,
      onSubscribeCalendar: widget.onSubscribeCalendar,
    );
    if (picked == null || !mounted) return;

    final target = agendaJumpTarget(
      picked,
      upcoming: buildUpcomingAgendaSections(widget.allItems, now: now),
      history: buildHistoryAgendaSections(widget.allItems, now: now),
      now: now,
    );
    _clearNarrowing();
    setState(() => _tab = target.tab);

    final label = DateFormat('dd/MM', 'pt_BR').format(picked);
    final sectionDay = target.sectionDay;
    if (sectionDay == null) {
      showAppSnackBar(context, 'Nada marcado a partir de $label.');
      return;
    }
    if (!target.exact) {
      showAppSnackBar(
        context,
        'Nada marcado em $label. Mostrando a data mais perto.',
      );
    }
    final key = _sectionKey(target.tab, sectionDay);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(key));
  }

  /// Os títulos grudam no topo, e o `Scrollable.ensureVisible` desconta todos
  /// os que vêm antes; o começo do bloco sai direto do layout.
  void _scrollTo(GlobalKey section) {
    final list = _list;
    final offset = agendaSheetSectionOffset(section);
    if (!mounted || list == null || !list.hasClients || offset == null) return;
    final target = math.min(offset, list.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) return list.jumpTo(target);
    list.animateTo(target, duration: _jumpDuration, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final extents = AgendaSheetExtents.fromPixels(
        peek: widget.peekHeight,
        max: widget.maxHeight,
        available: constraints.maxHeight,
      );
      _syncExtents(extents);
      return DraggableScrollableSheet(
        controller: widget.controller,
        snap: true,
        initialChildSize: _isOpen ? extents.max : extents.min,
        minChildSize: extents.min,
        maxChildSize: extents.max,
        builder: (context, listController) {
          _list = listController;
          return AgendaSheetFrame(
            controller: widget.controller,
            extents: extents,
            availableHeight: constraints.maxHeight,
            bottomInset: widget.bottomInset,
            onOpen: _open,
            onSettle: _animateSheetTo,
            peekLabel: agendaSheetPeekSpoken(widget.peekItem, now: widget.now),
            peek: _buildPeek(),
            header: _buildHeader(),
            list: _buildList(context, listController),
          );
        },
      );
    },
  );

  Widget _buildPeek() => AgendaSheetPeek(
    item: widget.peekItem,
    now: widget.now,
    upcomingCount: _scope(AthleteAgendaTimeTab.upcoming).length,
    isNewAccount: widget.allItems.isEmpty,
  );

  Widget _buildHeader() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AgendaSheetHeader(
        tab: _tab,
        upcomingCount: _visible(AthleteAgendaTimeTab.upcoming).length,
        historyCount: _visible(AthleteAgendaTimeTab.past).length,
        isSearching: _isSearching,
        filterKind: agendaSheetFilterKind(_filter),
        onTabChanged: (tab) => _changeList(() => _tab = tab),
        onSearch: _toggleSearch,
        onFilter: _pickFilter,
        onJumpToDate: _jumpToDate,
      ),
      if (_isSearching)
        AgendaSheetSearchField(
          controller: _searchController,
          focusNode: _searchFocus,
          onChanged: (value) => _changeList(() => _query = value),
        ),
    ],
  );

  Widget _buildList(BuildContext context, ScrollController controller) {
    final isHistory = _tab == AthleteAgendaTimeTab.past;
    final visible = _visible(_tab);
    final sections = isHistory
        ? buildHistoryAgendaSections(visible, now: widget.now)
        : buildUpcomingAgendaSections(visible, now: widget.now);
    final isNarrowed =
        _filter != AthleteAgendaFilter.all || _query.trim().isNotEmpty;
    // Com o teclado aberto a tela já encolheu: não soma a altura dele aqui.
    final bottom = widget.bottomInset + 16;

    return CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_filter != AthleteAgendaFilter.all)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AgendaSheetFilterTag(
                  filter: _filter,
                  onRemove: () =>
                      _changeList(() => _filter = AthleteAgendaFilter.all),
                ),
              ),
            ),
          ),
        for (final section in sections)
          AgendaSheetSection(
            key: _sectionKey(_tab, section.day),
            section: section,
            tab: _tab,
            now: widget.now,
            onTapItem: isHistory ? widget.onOpenItem : widget.onPickUpcoming,
            onRowAction: widget.onRowAction,
          ),
        if (sections.isEmpty)
          SliverToBoxAdapter(child: _buildEmpty(isHistory, isNarrowed)),
        if (!isHistory && !isNarrowed)
          SliverToBoxAdapter(
            child: AgendaSheetFooter(
              extras: widget.upcomingFooter,
              onSubscribeCalendar: widget.onSubscribeCalendar,
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: bottom)),
      ],
    );
  }

  Widget _buildEmpty(bool isHistory, bool isNarrowed) {
    if (isNarrowed) {
      final query = _query.trim();
      return AgendaSheetEmpty(
        title: query.isEmpty ? 'Nada com esse filtro' : 'Nada com "$query"',
        actionLabel: query.isEmpty ? 'Limpar filtro' : 'Limpar busca',
        onAction: _clearNarrowing,
      );
    }
    if (isHistory) {
      return const AgendaSheetEmpty(
        title: 'Nada por aqui ainda.',
        hint: 'Reservas, aulas e torneios ficam guardados aqui depois do jogo.',
      );
    }
    return AgendaSheetEmpty(
      title: widget.allItems.isEmpty ? 'Nada marcado ainda' : 'Nada marcado',
      hint:
          'Reservas, aulas, torneios e jogos combinados aparecem aqui, por dia '
          'e em ordem de horário.',
      actionLabel: 'Reservar quadra',
      onAction: widget.onReserveCourt,
    );
  }
}
