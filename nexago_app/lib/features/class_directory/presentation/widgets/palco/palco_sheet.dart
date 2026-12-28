import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../messages/presentation/widgets/roda_composer.dart'
    show RodaMeasure;
import '../imersiva/class_look.dart';
import 'palco_metrics.dart';
import 'palco_sheet_controller.dart';
import 'palco_sheet_surface.dart';

/// A folha que sobe sobre o palco, com a doca fixa no pé.
///
/// O conteúdo entra em três partes: [header] some por baixo da alça, [rail]
/// fica presa no alto e [body] rola. As peças põem a própria margem até a
/// coluna de leitura ([PalcoMetrics.margins]).
class PalcoSheet extends StatefulWidget {
  const PalcoSheet({
    super.key,
    required this.controller,
    required this.metrics,
    required this.tone,
    required this.header,
    required this.rail,
    required this.body,
    required this.dock,
  });

  final PalcoSheetController controller;
  final PalcoMetrics metrics;
  final ClassOriginTone tone;
  final Widget header;

  /// `null` sem turma nenhuma.
  final Widget? rail;
  final Widget body;
  final Widget dock;

  @override
  State<PalcoSheet> createState() => _PalcoSheetState();
}

class _PalcoSheetState extends State<PalcoSheet> {
  /// O alvo da alça começa acima da folha, para ter 44.
  static const double _grabLead = 20;

  /// Respiro entre o fim do conteúdo e a doca.
  static const double _endRoom = 50;

  double _dockHeight = 72;

  PalcoSheetController get _controller => widget.controller;
  PalcoMetrics get _metrics => widget.metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final metrics = _metrics;
    final rail = widget.rail;
    final pinned = rail != null && metrics.pinRail;

    return Stack(
      fit: StackFit.expand,
      children: [
        _surface(colors),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.fullTop - _grabLead,
          bottom: 0,
          child: CustomScrollView(
            key: const Key('class-provider-detail'),
            controller: _controller.scroll,
            physics: _controller.physics,
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: metrics.travel)),
              PinnedHeaderSliver(
                child: PalcoPinnedFade(
                  controller: _controller,
                  tone: widget.tone,
                  from: -_grabLead,
                  enabled: !pinned,
                  child: SizedBox(
                    height: _grabLead + PalcoMetrics.grabHeight,
                    child: metrics.travel > 0
                        ? _Grab(controller: _controller)
                        : const _GrabMark(),
                  ),
                ),
              ),
              SliverClipRect(
                sliver: SliverToBoxAdapter(
                  child: PalcoHeightProbe(
                    onLayout: (h) => _controller.headerExtent = h,
                    child: widget.header,
                  ),
                ),
              ),
              if (pinned)
                PinnedHeaderSliver(
                  child: PalcoPinnedFade(
                    controller: _controller,
                    tone: widget.tone,
                    from: PalcoMetrics.grabHeight,
                    child: rail,
                  ),
                )
              else if (rail != null)
                SliverClipRect(sliver: SliverToBoxAdapter(child: rail)),
              SliverClipRect(sliver: SliverToBoxAdapter(child: widget.body)),
              _bottomRoom(),
            ],
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: _dock(colors)),
      ],
    );
  }

  /// O fundo segue a rolagem até o encaixe cheio e para.
  Widget _surface(AppThemeColors colors) {
    final metrics = _metrics;
    return Positioned(
      left: 0,
      right: 0,
      top: metrics.fullTop,
      height: metrics.size.height - metrics.fullTop,
      child: AnimatedBuilder(
        animation: _controller.progressChanges,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: PalcoSurfacePainter(tone: widget.tone, colors: colors),
          ),
        ),
        builder: (context, child) => Transform.translate(
          offset: Offset(0, metrics.travel * (1 - _controller.progress)),
          child: child,
        ),
      ),
    );
  }

  /// Folga do fim. Com pouco conteúdo ela cresce até a folha poder subir e a
  /// régua prender.
  Widget _bottomRoom() => SliverLayoutBuilder(
        builder: (context, constraints) {
          final missing = constraints.viewportMainAxisExtent +
              _metrics.travel +
              (_metrics.travel > 0 ? _controller.headerExtent : 0) -
              constraints.precedingScrollExtent;
          final min = _metrics.bottomInset + _dockHeight + _endRoom;
          return SliverToBoxAdapter(
            child: SizedBox(height: missing > min ? missing : min),
          );
        },
      );

  Widget _dock(AppThemeColors colors) {
    final metrics = _metrics;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(child: PalcoDockShade(colors: colors)),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            metrics.margins.left + ClassLook.gutter,
            PalcoDockShade.lead,
            metrics.margins.right + ClassLook.gutter,
            metrics.bottomInset,
          ),
          child: RodaMeasure(
            onHeight: (h) => setState(() => _dockHeight = h),
            child: widget.dock,
          ),
        ),
      ],
    );
  }
}

/// A alça: tocar alterna os encaixes.
class _Grab extends StatelessWidget {
  const _Grab({required this.controller});

  final PalcoSheetController controller;

  static const double _width = 200;

  @override
  Widget build(BuildContext context) => Center(
        child: ValueListenableBuilder<bool>(
          valueListenable: controller.full,
          builder: (context, full, child) => Semantics(
            button: true,
            expanded: full,
            label: full ? 'Recolher a folha' : 'Abrir a folha inteira',
            excludeSemantics: true,
            onTap: controller.toggle,
            child: child,
          ),
          child: GestureDetector(
            key: const Key('class-provider-grab'),
            behavior: HitTestBehavior.opaque,
            onTap: controller.toggle,
            child: const SizedBox(
              width: _width,
              height: double.infinity,
              child: _GrabMark(),
            ),
          ),
        ),
      );
}

class _GrabMark extends StatelessWidget {
  const _GrabMark();

  /// Do alto da folha à marca.
  static const double _inset = 9;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
          top: _PalcoSheetState._grabLead + _inset,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.themeColors.onSurface.withValues(alpha: 0.36),
              borderRadius: BorderRadius.circular(3),
            ),
            child: const SizedBox(width: 40, height: 5),
          ),
        ),
      );
}
