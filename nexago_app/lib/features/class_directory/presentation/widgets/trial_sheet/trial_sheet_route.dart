import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../palco/palco_look.dart';
import '../palco/palco_sheet_surface.dart' show paintPalcoSurface;
import '../palco/palco_stage_painters.dart' show paintPalcoEllipse;
import 'trial_sheet_look.dart';

/// Rota da folha: sobe do pé da tela sobre a página de trás, que continua à
/// vista sob o véu. Tocar fora e o voltar do sistema passam pelo `PopScope` da
/// página; o arrasto também, porque fecha com `maybePop`.
class TrialSheetRoute<T> extends PopupRoute<T> {
  TrialSheetRoute({required this.builder, required bool still})
      : transitionDuration = still ? Duration.zero : TrialSheetLook.open,
        reverseTransitionDuration =
            still ? Duration.zero : TrialSheetLook.close;

  final WidgetBuilder builder;

  @override
  final Duration transitionDuration;

  @override
  final Duration reverseTransitionDuration;

  @override
  Color get barrierColor => TrialSheetLook.barrier;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Fechar';

  /// Puxada além disto, ou solta mais rápido que [_flick], a folha fecha.
  static const double _closeAt = 0.25;
  static const double _flick = 600;

  /// O que o dedo nunca leva embora: em zero a rota se daria por encerrada.
  static const double _least = 0.02;

  /// Segue o dedo em linha reta; solta, volta na curva a partir de onde está.
  Curve _curve = TrialSheetLook.curve;
  bool _dragging = false;

  /// Quanto da folha está à vista, de 0 a 1.
  double get shown => _curve.transform(animation?.value ?? 1);

  void dragStart() {
    final controller = this.controller;
    if (controller == null) return;
    _dragging = true;
    controller.value = shown;
    _curve = Curves.linear;
  }

  /// [fraction]: quanto o dedo desceu, em alturas da folha.
  void dragBy(double fraction) {
    final controller = this.controller;
    if (controller == null || !_dragging) return;
    controller.value = (controller.value - fraction).clamp(_least, 1.0);
  }

  void dragEnd({double velocity = 0}) {
    final controller = this.controller;
    // Um toque também cancela o arrasto que nem começou.
    if (controller == null || !_dragging) return;
    _dragging = false;
    if (velocity > _flick || controller.value < 1 - _closeAt) {
      navigator?.maybePop();
      return;
    }
    if (controller.value < 1) {
      _curve = Split(controller.value, endCurve: TrialSheetLook.curve);
      controller.forward();
    } else {
      _curve = TrialSheetLook.curve;
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      builder(context);
}

/// A folha: o vidro escuro com a luz no canto, a alça e a altura do conteúdo.
/// Sai do tamanho antigo para o novo sem pular. Fora de uma [TrialSheetRoute]
/// ela só fica no pé da tela, sem arrasto.
class TrialSheetFrame extends StatelessWidget {
  const TrialSheetFrame({
    super.key,
    required this.glow,
    required this.locked,
    required this.child,
  });

  /// Cor da luz do canto: a da origem, ou a do estado.
  final Color glow;

  /// Salvando: o arrasto não faz nada.
  final bool locked;
  final Widget child;

  static const String _label = 'Agendar experimental';

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    final modal = ModalRoute.of(context);
    final route = modal is TrialSheetRoute ? modal : null;
    final room = media.size.height - media.padding.top - TrialSheetLook.topGap;

    final sheet = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: _label,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(0, room)),
        child: CustomPaint(
          key: const Key('class-trial-surface'),
          painter: _SurfacePainter(glow: glow, colors: colors),
          child: DefaultTextStyle(
            style: TextStyle(color: colors.onSurface),
            child: still
                ? child
                : AnimatedSize(
                    duration: TrialSheetLook.resize,
                    curve: TrialSheetLook.curve,
                    alignment: Alignment.topCenter,
                    child: child,
                  ),
          ),
        ),
      ),
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: NexaContentWidth(
        maxWidth: TrialSheetLook.maxWidth,
        child: route == null
            ? sheet
            : _Draggable(route: route, locked: locked, child: sheet),
      ),
    );
  }
}

class _Draggable extends StatelessWidget {
  const _Draggable({
    required this.route,
    required this.locked,
    required this.child,
  });

  final TrialSheetRoute<dynamic> route;
  final bool locked;
  final Widget child;

  double _heightOf(BuildContext context) => context.size?.height ?? 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
        // Toque no vão da folha não chega ao véu, que a fecharia.
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragStart: locked ? null : (_) => route.dragStart(),
        onVerticalDragUpdate: locked
            ? null
            : (d) {
                final height = _heightOf(context);
                if (height > 0) route.dragBy((d.primaryDelta ?? 0) / height);
              },
        onVerticalDragEnd: locked
            ? null
            : (d) => route.dragEnd(velocity: d.primaryVelocity ?? 0),
        onVerticalDragCancel: locked ? null : route.dragEnd,
        child: AnimatedBuilder(
          animation: route.animation ?? kAlwaysCompleteAnimation,
          builder: (context, child) => FractionalTranslation(
            translation: Offset(0, 1 - route.shown),
            child: child,
          ),
          child: RepaintBoundary(child: child),
        ),
      );
}

class _SurfacePainter extends CustomPainter {
  const _SurfacePainter({required this.glow, required this.colors});

  final Color glow;
  final AppThemeColors colors;

  static const double _fade = 260;
  static const Offset _light = Offset(40, 0);
  static const Size _reach = Size(320, 180);

  @override
  void paint(Canvas canvas, Size size) => paintPalcoSurface(
        canvas,
        size,
        colors: colors,
        shadowDrop: -16,
        shadowBlur: 48,
        shadowAlpha: 0.55,
        edge: 0.30,
        fill: () {
          canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: TrialSheetLook.surface(colors),
              ).createShader(Rect.fromLTWH(0, 0, size.width, _fade)),
          );
          paintPalcoEllipse(
            canvas,
            center: _light,
            radii: _reach,
            colors: [
              glow.withValues(alpha: colors.isDark ? 0.16 : 0.10),
              glow.withValues(alpha: 0),
            ],
          );
        },
      );

  @override
  bool shouldRepaint(_SurfacePainter old) =>
      old.glow != glow || old.colors.isDark != colors.isDark;
}

/// A alça da folha. O arrasto vale na folha inteira; ela só mostra que dá.
class TrialGrabMark extends StatelessWidget {
  const TrialGrabMark({super.key});

  static const double _top = 9;
  static const Size _size = Size(40, 5);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: _top),
        child: Center(
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.themeColors.onSurface.withValues(alpha: 0.40),
              borderRadius: BorderRadius.circular(PalcoLook.cardRadius),
            ),
            child: SizedBox.fromSize(size: _size),
          ),
        ),
      );
}
