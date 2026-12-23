import 'dart:async';

import 'package:flutter/material.dart';

import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_categories_sheet.dart';
import 'album_dock.dart';
import 'album_grid.dart';
import 'album_header.dart';
import 'album_mode_toggle.dart';
import 'album_palette.dart';
import 'album_people_grid.dart';
import 'album_reading_order.dart';
import 'album_reveal.dart';
import 'album_search_overlay.dart';
import 'album_top_bar.dart';
import 'album_top_bar_host.dart';

/// A tela "Equipes inscritas" (visual Álbum) montada: cabeçalho e grade
/// rolando sob a barra do topo, a base do polegar e a busca por cima de tudo.
///
/// Guarda a categoria, o modo, o bloco aberto e se a busca está aberta; para
/// onde cada toque leva é decisão da página. Precisa de ao menos uma categoria
/// em [view].
class TournamentEnrolledAlbumBody extends StatefulWidget {
  const TournamentEnrolledAlbumBody({
    super.key,
    required this.view,
    required this.onBack,
    required this.onOpenPerson,
    required this.onOpenTeam,
    required this.onAction,
    required this.onInvite,
  });

  final EnrolledAlbumView view;
  final VoidCallback onBack;

  /// Uid do atleta.
  final ValueChanged<String> onOpenPerson;

  /// Id da equipe.
  final ValueChanged<String> onOpenTeam;
  final ValueChanged<EnrolledAlbumAction> onAction;

  /// O texto do convite, pronto para compartilhar.
  final ValueChanged<String> onInvite;

  @override
  State<TournamentEnrolledAlbumBody> createState() =>
      _TournamentEnrolledAlbumBodyState();
}

class _TournamentEnrolledAlbumBodyState
    extends State<TournamentEnrolledAlbumBody> {
  static const double _teamsTop = 12;

  /// O rosto não tem o respiro de dentro do bloco.
  static const double _peopleTop = 20;
  static const double _gridBottom = 32;

  /// Abrir uma equipe empurra os vizinhos mais do que os 250 de fábrica: sem
  /// esta folga eles somem antes de terminar de deslizar.
  static const _cacheExtent = ScrollCacheExtent.pixels(600);

  final _scroll = ScrollController();
  final _openTileKey = GlobalKey();

  late String _categoryId = _initialIn(widget.view).id;
  String? _openRegistrationId;
  AlbumMode _pickedMode = AlbumMode.teams;
  bool _isSearching = false;

  /// Já tocou ou rolou: daqui em diante só ele troca a categoria.
  bool _isEngaged = false;

  EnrolledAlbumCategory get _category =>
      widget.view.categoryById(_categoryId) ?? _initialIn(widget.view);

  AlbumMode get _mode => _category.hasModes ? _pickedMode : AlbumMode.teams;

  EnrolledAlbumCategory _initialIn(EnrolledAlbumView view) =>
      view.categoryById(view.initialCategoryId) ?? view.categories.first;

  @override
  void didUpdateWidget(TournamentEnrolledAlbumBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.view, widget.view)) return;
    final current = widget.view.categoryById(_categoryId);
    if (current == null || _viewerArrivedAfter(current)) {
      _show(_initialIn(widget.view));
      return;
    }
    final isOpenTileGone = !current.tiles.any(
      (tile) => tile.registrationId == _openRegistrationId,
    );
    if (isOpenTileGone) _openRegistrationId = null;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A inscrição de quem olha pode chegar depois da lista. Enquanto ele não
  /// mexeu em nada, a tela ainda pode abrir na categoria dele.
  bool _viewerArrivedAfter(EnrolledAlbumCategory current) {
    final hasScrolled = _scroll.hasClients && _scroll.offset > 0;
    return !_isEngaged &&
        !hasScrolled &&
        current.group != EnrolledAlbumGroup.mine &&
        _initialIn(widget.view).group == EnrolledAlbumGroup.mine;
  }

  // ── Categoria, modo e bloco aberto ────────────────────────────────────────

  /// Põe [category] na tela, do topo. Quem chama cuida do `setState`.
  void _show(EnrolledAlbumCategory category, {String? openRegistrationId}) {
    _categoryId = category.id;
    _openRegistrationId = openRegistrationId;
    if (openRegistrationId != null || !category.hasModes) {
      _pickedMode = AlbumMode.teams;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _selectCategory(String categoryId) {
    final category = widget.view.categoryById(categoryId);
    if (category == null || category.id == _category.id) return;
    setState(() {
      _isEngaged = true;
      _show(category);
    });
  }

  Future<void> _openCategories() async {
    _isEngaged = true;
    final categoryId = await showAlbumCategoriesSheet(
      context,
      view: widget.view,
      currentCategoryId: _category.id,
    );
    if (categoryId != null && mounted) _selectCategory(categoryId);
  }

  void _changeMode(AlbumMode mode) => setState(() {
    _isEngaged = true;
    _pickedMode = mode;
    _openRegistrationId = null;
  });

  void _toggleTile(String registrationId) {
    final isOpening = registrationId != _openRegistrationId;
    setState(() {
      _isEngaged = true;
      _openRegistrationId = isOpening ? registrationId : null;
    });
    if (isOpening) _revealOpenTile();
  }

  void _revealOpenTile() {
    final categoryId = _categoryId;
    final registrationId = _openRegistrationId;
    bool isStillWanted() =>
        mounted &&
        _categoryId == categoryId &&
        _openRegistrationId == registrationId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isStillWanted()) return;
      unawaited(
        revealAlbumTile(
          controller: _scroll,
          tileKey: _openTileKey,
          isStillWanted: isStillWanted,
          topInset: AlbumTopBar.heightOf(context),
          bottomInset: _dockHeight(context),
          animate: !MediaQuery.disableAnimationsOf(context),
        ),
      );
    });
  }

  // ── Vagas e busca ─────────────────────────────────────────────────────────

  void _tapSlot(EnrolledAlbumSlot slot) {
    switch (slot.tap) {
      case EnrolledAlbumSlotTap.none:
        break;
      case EnrolledAlbumSlotTap.invite:
        final message = _category.inviteMessage;
        if (message != null) widget.onInvite(message);
      case EnrolledAlbumSlotTap.action:
        final action = _category.action;
        if (action != null) widget.onAction(action);
    }
  }

  void _setSearching(bool isSearching) => setState(() {
    _isEngaged = true;
    _isSearching = isSearching;
  });

  void _openSearchEntry(EnrolledAlbumSearchEntry entry) {
    if (!entry.tile.isExpandable) {
      final uid = entry.tile.members.firstOrNull?.uid ?? '';
      if (uid.isNotEmpty) widget.onOpenPerson(uid);
      return;
    }
    final category = widget.view.categoryById(entry.categoryId);
    if (category == null) return;
    setState(() {
      _isSearching = false;
      _show(category, openRegistrationId: entry.tile.registrationId);
    });
    _revealOpenTile();
  }

  // ── Desenho ───────────────────────────────────────────────────────────────

  double _dockHeight(BuildContext context) => AlbumDock.heightOf(
    context,
    categories: widget.view.categories,
    selectedCategoryId: _category.id,
  );

  @override
  Widget build(BuildContext context) {
    final category = _category;
    // Por fora do Scaffold: é aqui que ele procura a lista que o toque na
    // barra de status (iOS) leva ao topo.
    return PrimaryScrollController(
      controller: _scroll,
      automaticallyInheritForPlatforms: const {},
      child: Scaffold(
        backgroundColor: AlbumPalette.of(context).canvas,
        // O teclado só existe na busca: a base não sobe por trás dela.
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            AlbumTopBarHost(
              category: category,
              deadlineLine: widget.view.deadlineLine,
              onBack: widget.onBack,
              onSearch: () => _setSearching(true),
              child: _content(context, category),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: AlbumReadingOrder.dock(
                child: AlbumDock(
                  categories: widget.view.categories,
                  selectedCategoryId: category.id,
                  onSelectCategory: _selectCategory,
                  onAction: widget.onAction,
                ),
              ),
            ),
            AlbumSearchOverlay(
              view: widget.view,
              isOpen: _isSearching,
              onClose: () => _setSearching(false),
              onOpenPerson: widget.onOpenPerson,
              onOpenEntry: _openSearchEntry,
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, EnrolledAlbumCategory category) {
    final isPeople = _mode == AlbumMode.people;
    // Uma grade por categoria. Reaproveitada, a lista preguiçosa mede a nova a
    // partir das linhas da antiga e "corrige" a rolagem: o topo sairia do lugar.
    final gridKey = ValueKey(category.id);
    return CustomScrollView(
      controller: _scroll,
      scrollCacheExtent: _cacheExtent,
      slivers: [
        _gap(AlbumTopBar.heightOf(context)),
        SliverToBoxAdapter(
          child: AlbumHeader(
            category: category,
            mode: _mode,
            onModeChanged: _changeMode,
            onOpenCategories: _openCategories,
          ),
        ),
        _gap(isPeople ? _peopleTop : _teamsTop),
        if (isPeople)
          AlbumPeopleGrid(
            key: gridKey,
            people: category.people,
            resetKey: category.id,
            onOpenPerson: widget.onOpenPerson,
          )
        else
          AlbumGrid(
            key: gridKey,
            category: category,
            openRegistrationId: _openRegistrationId,
            openTileKey: _openTileKey,
            onToggleTile: _toggleTile,
            onOpenPerson: widget.onOpenPerson,
            onOpenTeam: widget.onOpenTeam,
            onSlotTap: _tapSlot,
          ),
        _gap(_gridBottom + _dockHeight(context)),
      ],
    );
  }

  Widget _gap(double height) =>
      SliverToBoxAdapter(child: SizedBox(height: height));
}
