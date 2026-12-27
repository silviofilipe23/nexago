import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/nexa_skeleton.dart';
import '../domain/booking_result_record.dart';
import '../domain/booking_result_record_providers.dart';
import '../domain/pelada.dart';
import 'arena_booking_navigation.dart';
import 'pelada_analytics.dart';
import 'pelada_share.dart';
import 'widgets/pelada/pelada_widgets.dart';
import 'widgets/pelada/sumula/peladas_filter_bar.dart';
import 'widgets/pelada/sumula/peladas_glass.dart';
import 'widgets/pelada/sumula/peladas_header.dart';
import 'widgets/pelada/sumula/peladas_month_header.dart';
import 'widgets/pelada/sumula/peladas_pinned_layout.dart';
import 'widgets/pelada/sumula/peladas_summary_board.dart';
import 'widgets/pelada/sumula/sumula_blank.dart';
import 'widgets/pelada/sumula/sumula_board.dart';
import 'widgets/pelada/sumula/sumula_card.dart';
import 'widgets/pelada/sumula/sumula_look.dart';

/// Abre o detalhe da pelada (10c).
void openPeladaDetail(BuildContext context, String bookingId) {
  context.push(
    AppRoutes.peladaDetail.replaceFirst(
      ':bookingId',
      Uri.encodeComponent(bookingId),
    ),
  );
}

/// Filtro dos chips da aba Peladas do próprio Histórico.
final peladaFilterProvider = StateProvider.autoDispose<PeladaFilter>(
  (ref) => const PeladaFilter.all(),
);

/// 10b · Peladas: o ano no alto, o filtro por arena e as peladas por mês, cada
/// uma abrindo no lugar a própria súmula. Só dados — quem embute decide de onde
/// vêm ([all]) e se é o próprio histórico ([readOnly] = só confirmadas, sem
/// "Pendentes").
///
/// Mora dentro de uma lista rolável, que é de quem embute: a página de Peladas
/// ou a aba do Histórico.
class PeladasListContent extends StatefulWidget {
  const PeladasListContent({
    super.key,
    required this.all,
    required this.uid,
    String? viewerUid,
    required this.year,
    required this.filter,
    required this.onFilterChanged,
    required this.onOpen,
    required this.onShare,
    this.readOnly = false,
    this.onReserve,
    this.inset = 0,
    this.pinTop = 0,
    this.trailing = 0,
    this.glassFrom,
    this.month,
  }) : viewerUid = viewerUid ?? uid;

  final List<SavedBookingResult> all;

  /// Dono do histórico.
  final String uid;

  /// Quem está vendo: é "Você" só quando é o dono.
  final String viewerUid;
  final int year;
  final PeladaFilter filter;
  final ValueChanged<PeladaFilter> onFilterChanged;

  /// "Ver pelada" e "Compartilhar resultado" da súmula aberta.
  final ValueChanged<SavedBookingResult> onOpen;
  final ValueChanged<SavedBookingResult> onShare;
  final bool readOnly;

  /// CTA do vazio ("Reservar horário"); `null` esconde.
  final VoidCallback? onReserve;

  /// Folga lateral a mais para centralizar no tablet.
  final double inset;

  /// Onde o filtro gruda, a partir do topo da área que rola, e o que sobra
  /// abaixo deste bloco.
  final double pinTop;
  final double trailing;

  /// Ver [PeladasPinnedLayout.glassFrom].
  final double? glassFrom;

  /// Recebe o mês em que a rolagem está, para a barra do topo.
  final ValueNotifier<String?>? month;

  @override
  State<PeladasListContent> createState() => _PeladasListContentState();
}

class _PeladasListContentState extends State<PeladasListContent>
    with TickerProviderStateMixin {
  late SumulaBoard _board = SumulaBoard(vsync: this);
  late final AnimationController _swap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  final GlobalKey _pinnedKey = GlobalKey();
  final Map<String, GlobalKey> _monthKeys = {};
  List<PeladaMonthGroup> _groups = const [];
  ScrollPosition? _position;

  /// Um mês vira o da barra quando o nome dele chega a esta distância dela.
  static const double _monthReach = 117;

  /// Respiro entre o vidro e a súmula aberta.
  static const double _dockGap = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position == _position) return;
    _position?.removeListener(_trackMonthSoon);
    _position = position?..addListener(_trackMonthSoon);
  }

  @override
  void didUpdateWidget(PeladasListContent old) {
    super.didUpdateWidget(old);
    final open = _board.openId;
    final swapped = old.filter != widget.filter || old.uid != widget.uid;
    if (swapped ||
        (open != null && !widget.all.any((s) => s.bookingId == open))) {
      // Lista nova, quadro novo: tudo volta fechado, sem animar.
      final gone = _board;
      _board = SumulaBoard(vsync: this);
      WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
    }
    if (swapped) {
      _monthKeys.clear();
      if (!MediaQuery.disableAnimationsOf(context)) _swap.forward(from: 0.25);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_trackMonthSoon);
    _board.dispose();
    _swap.dispose();
    super.dispose();
  }

  RenderPeladasPinnedLayout? get _pinned =>
      _pinnedKey.currentContext?.findRenderObject()
          as RenderPeladasPinnedLayout?;

  bool _tracking = false;

  /// Só depois do quadro: durante a rolagem a lista ainda não andou, e a conta
  /// sairia da posição anterior.
  void _trackMonthSoon() {
    if (widget.month == null || _tracking) return;
    _tracking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tracking = false;
      _trackMonth();
    });
  }

  void _trackMonth() {
    final month = widget.month;
    if (month == null || !mounted) return;
    String? current;
    for (final group in _groups) {
      final box = _monthKeys[group.title]?.currentContext?.findRenderObject()
          as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) return;
      final y =
          box.localToGlobal(Offset.zero, ancestor: viewport as RenderObject).dy;
      if (y >= widget.pinTop + _monthReach) break;
      current = group.month;
    }
    month.value = current;
  }

  /// Troca a arena: a lista recomeça, com o filtro encostado se já tinha
  /// passado dele.
  void _changeFilter(PeladaFilter filter) {
    if (filter != widget.filter) {
      final position = _position;
      final pinned = _pinned?.pinnedPixels;
      if (position != null && pinned != null && position.pixels > pinned) {
        position.jumpTo(pinned);
      }
    }
    widget.onFilterChanged(filter);
  }

  void _toggle(SavedBookingResult s) => _board.toggle(
        s.bookingId,
        position: _position,
        dockTop: (_pinned?.pinnedBottom ?? 0) + _dockGap,
        animate: !MediaQuery.disableAnimationsOf(context),
      );

  @override
  Widget build(BuildContext context) => SumulaTextScale(
        child: Builder(builder: _content),
      );

  Widget _content(BuildContext context) {
    final colors = context.themeColors;
    final uid = widget.uid;
    final mine = peladasOf(
      widget.readOnly
          ? [
              for (final s in widget.all)
                if (s.isConfirmed) s
            ]
          : widget.all,
      uid,
    );
    final gutter = SumulaLook.gutter + widget.inset;
    if (mine.isEmpty) {
      _groups = const [];
      return Padding(
        // Na página, um respiro a mais abaixo do título grande.
        padding: EdgeInsets.fromLTRB(
          gutter,
          widget.pinTop > 0 ? 8 : 0,
          gutter,
          0,
        ),
        child: SumulaBlank(
          self: uid == widget.viewerUid,
          onReserve: widget.onReserve,
        ),
      );
    }

    final summary = peladasSummary(mine, uid, year: widget.year);
    _groups = peladaMonthGroups(
      [
        for (final s in mine)
          if (widget.filter.matches(s)) s,
      ],
      uid,
    );
    _trackMonthSoon();

    return PeladasPinnedLayout(
      key: _pinnedKey,
      position: _position,
      pinTop: widget.pinTop,
      trailing: widget.trailing,
      glass: SumulaLook.glass(colors),
      glassLine: SumulaLook.glassLine(colors),
      glassFrom: widget.glassFrom,
      summary: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: PeladasSummaryBoard(summary: summary),
      ),
      filter: PeladasFilterBar(
        filter: widget.filter,
        total: mine.length,
        pendingCount: widget.readOnly ? 0 : summary.pendingCount,
        arenas: peladaArenaChips(mine),
        inset: widget.inset,
        onChanged: _changeFilter,
      ),
      list: FadeTransition(
        opacity: _swap,
        child: KeyedSubtree(
          key: ValueKey(widget.filter),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_groups.isEmpty)
                  _FilterEmpty(
                    onClear: () => _changeFilter(const PeladaFilter.all()),
                  ),
                for (final group in _groups) _month(group),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _month(PeladaMonthGroup group) => Padding(
        key: _monthKeys.putIfAbsent(group.title, GlobalKey.new),
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FadeTransition(
              opacity: _board.focus.drive(_monthDim),
              child: PeladasMonthHeader(group: group),
            ),
            for (final (i, s) in group.items.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              SumulaCard(
                key: ValueKey(s.bookingId),
                saved: s,
                uid: widget.uid,
                viewerUid: widget.viewerUid,
                board: _board,
                onToggle: () => _toggle(s),
                onOpenDetail: () => widget.onOpen(s),
                onShare: () => widget.onShare(s),
              ),
            ],
          ],
        ),
      );

  static final Animatable<double> _monthDim =
      Animatable.fromCallback((f) => (1 - 0.5 * f).clamp(0.5, 1.0));
}

/// A aba Peladas do próprio Histórico: placares ao vivo do atleta logado. Ocupa
/// a largura toda: as margens são daqui, para o vidro do filtro ir de borda a
/// borda.
class MyPeladasTab extends ConsumerWidget {
  const MyPeladasTab({
    super.key,
    this.onReserve,
    this.inset = 0,
    this.trailing = 0,
  });

  final VoidCallback? onReserve;

  /// Ver [PeladasListContent].
  final double inset;
  final double trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(bookingResultUidProvider);
    final async = ref.watch(myBookingResultsProvider);
    return async.when(
      skipLoadingOnRefresh: true,
      loading: () => PeladasSkeleton(inset: inset),
      error: (_, _) => PeladasError(
        onRetry: () => ref.invalidate(myBookingResultsProvider),
      ),
      data: (all) => PeladasListContent(
        all: all,
        uid: uid,
        year: DateTime.now().year,
        filter: ref.watch(peladaFilterProvider),
        onFilterChanged: (f) {
          ref.read(peladaFilterProvider.notifier).state = f;
          logPelada(
            ref,
            (a) => a.logPeladaFilterApplied(
              f.pending ? 'pending' : (f.arena == null ? 'all' : 'arena'),
            ),
          );
        },
        onOpen: (s) {
          logPelada(ref, (a) => a.logPeladaOpened('history'));
          openPeladaDetail(context, s.bookingId);
        },
        onShare: (s) => sharePeladaResult(context, ref, s),
        onReserve: onReserve,
        inset: inset,
        trailing: trailing,
      ),
    );
  }
}

/// A página de Peladas: a do próprio atleta, aberta em Jogar, e a de outro
/// ("Ver todas as peladas" do perfil público). Só as confirmadas, sem o chip
/// "Pendentes".
class PeladasHistoryPage extends ConsumerStatefulWidget {
  const PeladasHistoryPage({
    super.key,
    required this.userId,
    this.title = 'Peladas',
  });

  final String userId;
  final String title;

  @override
  ConsumerState<PeladasHistoryPage> createState() => _PeladasHistoryPageState();
}

class _PeladasHistoryPageState extends ConsumerState<PeladasHistoryPage> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<String?> _month = ValueNotifier(null);
  PeladaFilter _filter = const PeladaFilter.all();

  static const double _bottom = 48;

  @override
  void dispose() {
    _scroll.dispose();
    _month.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final safe = MediaQuery.paddingOf(context);
    final viewer = ref.watch(bookingResultUidProvider);
    final self = widget.userId == viewer;
    final async = ref.watch(userConfirmedPeladasProvider(widget.userId));
    final bottom = math.max(_bottom, safe.bottom + 14);
    final bar = safe.top + PeladasHeader.barHeight;
    // Com a lista na tela, o vidro é dela: ele desce para receber o filtro.
    final listOwnsGlass = async.valueOrNull?.any((s) => s.isConfirmed) ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: SumulaTextScale(
          child: Stack(
            children: [
              NexaReadableInset(
                builder: (_, inset) => ListView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    top: safe.top + PeladasHeader.contentTop,
                    bottom: bottom,
                  ),
                  children: [
                    async.when(
                      skipLoadingOnRefresh: true,
                      loading: () => PeladasSkeleton(inset: inset),
                      error: (_, _) => PeladasError(
                        onRetry: () => ref.invalidate(
                          userConfirmedPeladasProvider(widget.userId),
                        ),
                      ),
                      data: (all) => PeladasListContent(
                        all: all,
                        uid: widget.userId,
                        viewerUid: viewer,
                        year: DateTime.now().year,
                        filter: _filter,
                        readOnly: true,
                        onFilterChanged: (f) => setState(() => _filter = f),
                        onOpen: (s) {
                          logPelada(ref, (a) => a.logPeladaOpened('profile'));
                          openPeladaDetail(context, s.bookingId);
                        },
                        onShare: (s) => sharePeladaResult(context, ref, s),
                        onReserve: self
                            ? () => openDiscoverReservarTab(context, ref: ref)
                            : null,
                        inset: inset,
                        pinTop: bar,
                        trailing: bottom,
                        glassFrom: PeladasHeader.glassFrom,
                        month: _month,
                      ),
                    ),
                  ],
                ),
              ),
              if (!listOwnsGlass)
                PeladasGlassBar(
                  controller: _scroll,
                  height: bar + RenderPeladasPinnedLayout.glassOverhang,
                  from: PeladasHeader.glassFrom,
                ),
              Positioned.fill(
                child: NexaReadableInset(
                  builder: (_, inset) => PeladasHeader(
                    controller: _scroll,
                    title: widget.title,
                    month: _month,
                    inset: inset,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Text(
            'Nada nesse filtro.',
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: PeladaStyle.dim(context.themeColors),
            ),
          ),
          TextButton(
            key: const Key('peladas-clear-filter'),
            onPressed: onClear,
            style: TextButton.styleFrom(
              foregroundColor: context.themeColors.brandText,
            ),
            child: const Text('Limpar filtro'),
          ),
        ],
      ),
    );
  }
}

class PeladasError extends StatelessWidget {
  const PeladasError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Text(
            'Não foi possível carregar as peladas.',
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: PeladaStyle.dim(context.themeColors),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: context.themeColors.brandText,
            ),
            child: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
  }
}

/// O resumo, o filtro e três linhas, enquanto carrega.
class PeladasSkeleton extends StatelessWidget {
  const PeladasSkeleton({super.key, this.inset = 0});

  final double inset;

  static const BorderRadius _card =
      BorderRadius.all(Radius.circular(SumulaLook.cardRadius));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        SumulaLook.gutter + inset,
        24,
        SumulaLook.gutter + inset,
        0,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NexaSkeleton(height: 88, radius: AppRadii.lgAll),
          SizedBox(height: 14),
          NexaSkeleton(height: 60, radius: AppRadii.mdAll),
          SizedBox(height: 20),
          NexaSkeleton(height: 36, width: 220, radius: AppRadii.pillAll),
          SizedBox(height: 28),
          NexaSkeleton(height: 100, radius: _card),
          SizedBox(height: 8),
          NexaSkeleton(height: 100, radius: _card),
          SizedBox(height: 8),
          NexaSkeleton(height: 100, radius: _card),
        ],
      ),
    );
  }
}
