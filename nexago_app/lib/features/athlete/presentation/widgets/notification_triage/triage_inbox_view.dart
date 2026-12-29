import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import 'triage_control.dart';

/// A armação da tela: o baralho e as Novidades rolando juntos e, preso
/// embaixo, o que o polegar alcança. Só cuida de rolagem e lugar.
class TriageInboxView extends StatefulWidget {
  const TriageInboxView({
    super.key,
    required this.deck,
    required this.newsBuilder,
    required this.undoBar,
    required this.controlBuilder,
  });

  /// O baralho, que já traz a própria margem.
  final Widget deck;

  /// O sliver de Novidades; recebe a margem extra do tablet.
  final Widget Function(double inset) newsBuilder;
  final Widget undoBar;

  /// O controle flutuante; recebe se o baralho saiu da vista e como voltar.
  final Widget Function({
    required bool isDeckAway,
    required VoidCallback scrollToTop,
  })
  controlBuilder;

  @override
  State<TriageInboxView> createState() => _TriageInboxViewState();
}

class _TriageInboxViewState extends State<TriageInboxView> {
  final GlobalKey _deckKey = GlobalKey();
  final ValueNotifier<bool> _isDeckAway = ValueNotifier(false);

  /// Com só este pedaço à vista os botões do cartão já passaram da borda.
  static const double _deckTail = 68;

  @override
  void dispose() {
    _isDeckAway.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics metrics) {
    // Fora da rolagem (já passou muito dela) o baralho nem tem caixa: vale o
    // que já se sabia.
    final box = _deckKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      _isDeckAway.value = metrics.pixels > box.size.height - _deckTail;
    }
    return false;
  }

  void _scrollToTop() {
    final controller = PrimaryScrollController.of(context);
    if (!controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return controller.jumpTo(0);
    unawaited(
      controller.animateTo(
        0,
        duration: AppMotion.slow,
        curve: AppMotion.emphasized,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        Positioned.fill(child: _scroll(context)),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 8,
          child: _Fade(solidUntil: 0, isTop: true),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: kTriageControlReservedHeight + safeBottom + 10,
          child: const _Fade(solidUntil: 0.58),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: _dock(safeBottom)),
      ],
    );
  }

  /// Usa a rolagem principal da rota: no iPhone, tocar na barra de status
  /// também volta ao topo.
  Widget _scroll(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (event) => _onMetrics(event.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (event) => _onMetrics(event.metrics),
          child: NexaReadableInset(
            builder: (_, inset) => CustomScrollView(
              primary: true,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    key: _deckKey,
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: widget.deck,
                  ),
                ),
                widget.newsBuilder(inset),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height:
                        kTriageControlReservedHeight +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _dock(double safeBottom) => Padding(
    padding: EdgeInsets.only(bottom: math.max(safeBottom, 8) + 4),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        widget.undoBar,
        ValueListenableBuilder(
          valueListenable: _isDeckAway,
          builder: (_, isDeckAway, _) => widget.controlBuilder(
            isDeckAway: isDeckAway,
            scrollToTop: _scrollToTop,
          ),
        ),
      ],
    ),
  );
}

/// O fundo da tela se desfazendo sobre a lista, para ela não ser cortada seca.
class _Fade extends StatelessWidget {
  const _Fade({required this.solidUntil, this.isTop = false});

  final double solidUntil;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: isTop ? Alignment.topCenter : Alignment.bottomCenter,
            end: isTop ? Alignment.bottomCenter : Alignment.topCenter,
            stops: [solidUntil, 1],
            colors: [canvas, canvas.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
