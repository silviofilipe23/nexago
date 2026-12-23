import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import 'season_rank_header.dart';
import 'season_rank_list.dart';
import 'season_rank_pull_controller.dart';
import 'season_rank_strip.dart';

/// Altura da faixa recolhida, sem a área segura de baixo.
const double seasonRankStripHeight = 96;

/// Abre e fecha a folha do ranking de fora dela.
class SeasonRankSheetController extends ChangeNotifier {
  bool _isExpanded = false;
  bool get isExpanded => _isExpanded;

  void expand() => _set(true);
  void collapse() => _set(false);
  void toggle() => _set(!_isExpanded);

  void _set(bool value) {
    if (_isExpanded == value) return;
    _isExpanded = value;
    notifyListeners();
  }
}

/// O ranking da liga, preso embaixo: uma faixa que, puxada, cobre a tela até
/// [topGap] do alto. Vai em `Positioned.fill`; recolhida, só a faixa recebe
/// toque.
class SeasonRankSheet extends StatefulWidget {
  const SeasonRankSheet({
    super.key,
    required this.view,
    required this.controller,
    required this.topGap,
    required this.onOpenRules,
    required this.onOpenProfile,
    required this.onOpenStage,
  });

  final LeagueSeasonView view;
  final SeasonRankSheetController controller;

  /// Distância do alto da camada até a folha aberta (a barra do alto, com a
  /// área segura de cima).
  final double topGap;
  final VoidCallback onOpenRules;
  final ValueChanged<LeagueSeasonRow> onOpenProfile;

  /// Página da etapa tocada na campanha. A folha já se recolhe sozinha.
  final ValueChanged<int> onOpenStage;

  @override
  State<SeasonRankSheet> createState() => _SeasonRankSheetState();
}

class _SeasonRankSheetState extends State<SeasonRankSheet>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 280);
  static const _curve = Cubic(0.2, 0.8, 0.2, 1);
  static const _noCategoryMessage =
      'O ranking aparece aqui quando a liga '
      'tiver categorias.';

  /// Decisão do gesto: distância, ou um empurrão rápido.
  static const double _minDistance = 100;
  static const double _minFlingDistance = 24;
  static const double _minFlingVelocity = 450;

  static const double _maxWidth = 640;
  static const double _veilOpacity = 0.72;
  static const double _minBottomInset = 20;
  static const _shape = BorderRadius.vertical(top: Radius.circular(24));

  /// 0 recolhida, 1 aberta.
  late final AnimationController _rise;
  late final SeasonRankPullController _scroll;

  double _travel = 1;
  double _dragged = 0;
  bool _isDragging = false;

  String? _pickedCategoryId;
  bool _showsAthletes = false;
  String? _openRowId;

  SeasonRankSheetController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _rise = AnimationController(
      vsync: this,
      duration: _duration,
      value: _controller.isExpanded ? 1 : 0,
    );
    _scroll = SeasonRankPullController(
      onPullStart: _dragStart,
      onPull: _dragBy,
      onPullEnd: _dragEnd,
    );
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(SeasonRankSheet old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_onControllerChanged);
    widget.controller.addListener(_onControllerChanged);
    _settle();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _scroll.dispose();
    _rise.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    setState(() {});
    _settle();
  }

  /// Leva a folha até o estado do controller, de onde ela estiver.
  void _settle() {
    final target = _controller.isExpanded ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _rise.value = target;
    } else {
      _rise.animateTo(target, curve: _curve);
    }
  }

  // ── Gestos ────────────────────────────────────────────────────────────────

  void _dragStart() {
    _rise.stop();
    _dragged = 0;
    setState(() => _isDragging = true);
  }

  /// Falso quando a folha chegou ao alto com o dedo ainda subindo.
  bool _dragBy(double delta) {
    if (delta < 0 && _rise.value >= 1) return false;
    _dragged += delta;
    _rise.value -= delta / _travel;
    return true;
  }

  void _dragEnd(double velocity) {
    if (!_isDragging) return;
    final isFling =
        velocity.abs() > _minFlingVelocity &&
        _dragged.abs() > _minFlingDistance;
    final goesDown = isFling ? velocity > 0 : _dragged > 0;
    final changes = isFling || _dragged.abs() > _minDistance;
    final expands = changes ? !goesDown : _controller.isExpanded;
    setState(() => _isDragging = false);
    if (expands == _controller.isExpanded) {
      _settle();
    } else {
      _controller.toggle();
    }
  }

  Widget _draggable({required Widget child}) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragStart: (_) => _dragStart(),
    onVerticalDragUpdate: (details) => _dragBy(details.delta.dy),
    onVerticalDragEnd: (details) =>
        _dragEnd(details.velocity.pixelsPerSecond.dy),
    onVerticalDragCancel: () => _dragEnd(0),
    child: child,
  );

  // ── Escolhas ──────────────────────────────────────────────────────────────

  LeagueSeasonCategory? get _category {
    final view = widget.view;
    final picked = _pickedCategoryId;
    return (picked == null ? null : view.categoryById(picked)) ??
        view.categoryById(view.viewerCategoryId) ??
        view.categories.firstOrNull;
  }

  void _selectCategory(String id) {
    if (id == _category?.id) return;
    _resetList(() => _pickedCategoryId = id);
  }

  void _selectMode(bool showsAthletes) {
    if (showsAthletes == _showsAthletes) return;
    _resetList(() => _showsAthletes = showsAthletes);
  }

  void _resetList(VoidCallback change) {
    setState(() {
      change();
      _openRowId = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _toggleRow(LeagueSeasonRow row) =>
      setState(() => _openRowId = _openRowId == row.id ? null : row.id);

  void _openStage(int pageIndex) {
    _controller.collapse();
    widget.onOpenStage(pageIndex);
  }

  // ── Desenho ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return PopScope(
      canPop: !_controller.isExpanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _controller.collapse();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = math.max(0.0, constraints.maxHeight - widget.topGap);
          final side = math.max(0.0, (constraints.maxWidth - _maxWidth) / 2);
          _travel = math.max(1, height - seasonRankStripHeight - bottomInset);
          final strip = _buildStrip(bottomInset);
          final ranking = _buildRanking(context, bottomInset);
          return AnimatedBuilder(
            animation: _rise,
            builder: (context, _) => Stack(
              children: [
                if (_rise.value > 0) _buildVeil(context),
                Positioned(
                  key: const ValueKey('panel'),
                  left: side,
                  right: side,
                  top: widget.topGap + (1 - _rise.value) * _travel,
                  height: height,
                  child: _buildPanel(context, strip, ranking),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVeil(BuildContext context) => Positioned.fill(
    child: BlockSemantics(
      child: Semantics(
        button: true,
        label: 'Baixar o ranking',
        onTap: _controller.collapse,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _controller.collapse,
          child: ColoredBox(
            color: context.themeColors.black.withValues(
              alpha: _veilOpacity * _rise.value,
            ),
          ),
        ),
      ),
    ),
  );

  /// A faixa e o ranking no mesmo painel, trocando um pelo outro no começo da
  /// subida. Os dois ficam montados enquanto o dedo arrasta: desmontar quem
  /// recebeu o toque cancelaria o gesto.
  Widget _buildPanel(BuildContext context, Widget strip, Widget ranking) {
    final rise = _rise.value;
    final hasRanking = rise > 0 || _isDragging || _controller.isExpanded;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.themeColors.surfaceSheet,
        borderRadius: _shape,
      ),
      child: ClipRRect(
        borderRadius: _shape,
        child: Stack(
          children: [
            if (hasRanking)
              Positioned.fill(
                child: Opacity(
                  opacity: (rise * 5 - 0.4).clamp(0, 1),
                  child: ranking,
                ),
              ),
            Positioned(
              // Sem chave, o ranking que entra antes dela no começo do arrasto
              // remontaria a faixa e mataria o gesto.
              key: const ValueKey('strip'),
              left: 0,
              right: 0,
              top: 0,
              child: IgnorePointer(
                ignoring: rise > 0.5,
                child: ExcludeSemantics(
                  excluding: _controller.isExpanded,
                  child: Opacity(
                    opacity: (1 - rise * 5).clamp(0, 1),
                    child: strip,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStrip(double bottomInset) => Semantics(
    button: true,
    expanded: false,
    label: widget.view.strip.semanticLabel,
    onTap: _controller.toggle,
    excludeSemantics: true,
    child: _draggable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _controller.toggle,
        child: SizedBox(
          height: seasonRankStripHeight + bottomInset,
          child: SeasonRankStrip(strip: widget.view.strip),
        ),
      ),
    ),
  );

  Widget _buildRanking(BuildContext context, double bottomInset) {
    final category = _category;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _draggable(
          child: SeasonRankHeader(
            categories: widget.view.categories,
            selected: category,
            showsAthletes: _showsAthletes,
            onCollapse: _controller.collapse,
            onOpenRules: widget.onOpenRules,
            onSelectCategory: _selectCategory,
            onSelectMode: _selectMode,
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: math.max(_minBottomInset, bottomInset),
            ),
            child: category == null
                ? SeasonRankEmpty(
                    message: _noCategoryMessage,
                    controller: _scroll,
                  )
                : SeasonRankList(
                    board: _showsAthletes ? category.athletes : category.teams,
                    controller: _scroll,
                    openRowId: _openRowId,
                    onToggleRow: _toggleRow,
                    onOpenProfile: widget.onOpenProfile,
                    onOpenStage: _openStage,
                  ),
          ),
        ),
      ],
    );
  }
}
