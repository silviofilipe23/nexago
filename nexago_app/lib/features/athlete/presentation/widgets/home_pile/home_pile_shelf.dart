import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../home_banners/application/home_banners_providers.dart';
import '../../../../tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock_clearance.dart';
import '../../../domain/athlete_shell_providers.dart';
import 'home_pile_shelf_controller.dart';
import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_entries.dart';
import 'home_pile_shelf_header.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_parts.dart';
import 'home_pile_shelf_row.dart';

export 'home_pile_shelf_controller.dart' show HomePileShelfController;
export 'home_pile_shelf_data.dart' show homePileShelfHasContentProvider;
export 'home_pile_shelf_metrics.dart' show HomePileShelfMetrics;

/// A prateleira da Início: tudo que não pede ação (jogos seguidos, torneios,
/// "Pra você" e o blog) numa folha que sobe de baixo.
///
/// Ocupa a página inteira (`Positioned.fill`) e se posiciona sozinha; fora da
/// folha o toque passa. A folha continua por trás da doca e da barra de abas,
/// que a página desenha por cima. Sem conteúdo, não ocupa nada.
class HomePileShelf extends ConsumerStatefulWidget {
  const HomePileShelf({
    super.key,
    required this.controller,
    required this.hideNews,
  });

  final HomePileShelfController controller;

  /// Conta nova: a novidade já é um cartão da pilha.
  final bool hideNews;

  @override
  ConsumerState<HomePileShelf> createState() => _HomePileShelfState();
}

class _HomePileShelfState extends ConsumerState<HomePileShelf>
    with SingleTickerProviderStateMixin {
  HomePileShelfController get _controller => widget.controller;

  /// Fora da vista os cartões não são montados: nada de baixar capas nem de
  /// contar o que ninguém viu.
  late bool _showsContent = _wantsContent;
  bool get _wantsContent =>
      _controller.position.value > 0 || _controller.isOpen.value;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(HomePileShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    _detach(oldWidget.controller);
    _attach();
    _showsContent = _wantsContent;
  }

  @override
  void dispose() {
    _detach(_controller);
    super.dispose();
  }

  void _attach() => _controller
    ..attach(
      vsync: this,
      reducesMotion: () => mounted && MediaQuery.disableAnimationsOf(context),
    )
    ..position.addListener(_onMoved)
    ..isOpen.addListener(_onMoved);

  void _detach(HomePileShelfController controller) => controller
    ..position.removeListener(_onMoved)
    ..isOpen.removeListener(_onMoved)
    ..detach();

  void _onMoved() {
    if (_wantsContent == _showsContent) return;
    setState(() => _showsContent = _wantsContent);
  }

  void _closeWhenEmpty() {
    if (!_wantsContent) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hasContent = ref.read(
        homePileShelfHasContentProvider(widget.hideNews),
      );
      if (!hasContent) _controller.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(homePileShelfContentProvider(widget.hideNews));
    if (content.isEmpty) {
      _closeWhenEmpty();
      return const SizedBox.shrink();
    }
    // Vivo enquanto a prateleira existir: é ele que lembra o que já gravou.
    ref.watch(homeBannerTrackerProvider);
    final onHomeTab = ref.watch(
      athleteShellTabIndexProvider.select(
        (index) => index == athleteShellHomeTabIndex,
      ),
    );
    return ValueListenableBuilder<bool>(
      valueListenable: _controller.isOpen,
      builder: (context, isOpen, child) {
        final holdsBack = isOpen && onHomeTab;
        return PopScope(
          canPop: !holdsBack,
          onPopInvokedWithResult: (didPop, _) {
            // O aviso chega a todas as abas: só age quem segurou o voltar.
            if (!didPop && holdsBack) _controller.close();
          },
          child: child!,
        );
      },
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: HomePileShelfMetrics.scalerOf(context)),
        child: HubMosaicDockClearance(
          builder: (context, clearance) => LayoutBuilder(
            builder: (context, box) => _buildSheet(
              context,
              content,
              HomePileShelfMetrics.of(
                context,
                width: box.maxWidth,
                height: box.maxHeight,
                clearance: clearance,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSheet(
    BuildContext context,
    HomePileShelfContent content,
    HomePileShelfMetrics metrics,
  ) {
    final inset =
        NexaContentWidth.insetFor(metrics.viewportWidth) +
        HomePileShelfMetrics.sideInset;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: -_overshoot,
          height: metrics.openExtent + _overshoot,
          child: AnimatedBuilder(
            animation: _controller.position,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                0,
                metrics.travel * (1 - _controller.position.value),
              ),
              child: child,
            ),
            child: _SheetDrag(
              controller: _controller,
              travel: metrics.travel,
              child: _SheetSurface(
                child: Stack(
                  children: [
                    if (_showsContent)
                      Positioned.fill(
                        child: HomePileShelfFade(
                          controller: _controller,
                          whenOpen: true,
                          child: HomePileShelfRow(
                            tabs: content.tabs,
                            entries: HomePileShelfEntries(
                              content: content,
                              metrics: metrics,
                              isOpen: _controller.isOpen,
                            ).build(context, ref),
                            hasLive: content.hasLive,
                            metrics: metrics,
                            inset: inset,
                          ),
                        ),
                      ),
                    HomePileShelfHeader(
                      controller: _controller,
                      content: content,
                      metrics: metrics,
                      inset: inset,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Folha a mais embaixo, para a mola passar do ponto sem abrir uma fresta.
  static const double _overshoot = 80;
}

/// Arrasto vertical da folha. Os cartões ganham o arrasto para o lado.
class _SheetDrag extends StatelessWidget {
  const _SheetDrag({
    required this.controller,
    required this.travel,
    required this.child,
  });

  final HomePileShelfController controller;
  final double travel;
  final Widget child;

  void _release(double velocity) {
    final wasOpen = controller.isOpen.value;
    controller.release(velocity: velocity, travel: travel);
    if (controller.isOpen.value != wasOpen) {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragStart: (_) => controller.grab(),
    onVerticalDragUpdate: (details) =>
        controller.dragBy(-details.delta.dy / travel),
    onVerticalDragEnd: (details) =>
        _release(-details.velocity.pixelsPerSecond.dy),
    onVerticalDragCancel: () => _release(0),
    child: child,
  );
}

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  final Widget child;

  static const BorderRadius _radius = BorderRadius.vertical(
    top: Radius.circular(30),
  );

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tones.sheet,
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: tones.colors.isDark ? 0.55 : 0.16,
            ),
            offset: const Offset(0, -18),
            blurRadius: 44,
          ),
        ],
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(color: tones.edge),
        ),
        child: ClipRRect(borderRadius: _radius, child: child),
      ),
    );
  }
}

/// Apaga a pilha com a prateleira aberta; tocar volta para ela. O véu é da cor
/// do fundo: um véu preto no claro deixaria o topo da página ilegível.
class HomePileShelfScrim extends StatelessWidget {
  const HomePileShelfScrim({super.key, required this.controller});

  final HomePileShelfController controller;

  static const double _maxAlpha = 0.62;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: controller.progress,
    builder: (context, progress, _) {
      if (progress == 0) return const SizedBox.shrink();
      return IgnorePointer(
        ignoring: progress <= 0.5,
        child: Semantics(
          button: true,
          label: 'Voltar para a pilha',
          onTap: controller.close,
          child: GestureDetector(
            key: const Key('home-shelf-scrim'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: controller.close,
            child: ColoredBox(
              color: context.themeColors.canvas.withValues(
                alpha: _maxAlpha * progress,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
    },
  );
}
