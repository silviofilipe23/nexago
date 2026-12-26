import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme_colors.dart';
import 'app_toast.dart';
import 'app_toast_controller.dart';
import 'app_toast_dock.dart';

/// Camada dos avisos do app (desenho "Doca"). Vai no `builder` do
/// `MaterialApp`, por cima do navegador: o aviso aparece em qualquer tela,
/// inclusive sobre modais, sempre 8 px acima da barra de navegação quando
/// ela está à vista.
class AppToastHost extends StatefulWidget {
  const AppToastHost({
    super.key,
    required this.child,
    this.controller,
    this.dock,
  });

  final Widget child;
  final AppToastController? controller;
  final AppToastDock? dock;

  @override
  State<AppToastHost> createState() => _AppToastHostState();
}

class _AppToastHostState extends State<AppToastHost> {
  late AppToastController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? AppToastController.instance;
    _controller.attachHost();
  }

  @override
  void didUpdateWidget(AppToastHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.controller ?? AppToastController.instance;
    if (!identical(next, _controller)) {
      _controller.detachHost();
      _controller = next..attachHost();
    }
  }

  @override
  void dispose() {
    _controller.detachHost();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: _ToastLayer(
            controller: _controller,
            dock: widget.dock ?? AppToastDock.instance,
          ),
        ),
      ],
    );
  }
}

// Medidas do desenho.
const double _kSide = 16;
const double _kMaxWidth = 420;
const double _kBarGap = 8;
const double _kStackGap = 8;
const double _kPeek = 10;
const double _kPeekScale = 0.06;
const double _kCardRadius = 24;
const double _kCardPadding = 11;

/// A linha do cartão tem a altura do alvo de toque (44); com 9 de respiro
/// em cima e embaixo e a borda, o cartão simples fecha nos 64 do desenho.
const double _kCardPaddingV = 9;
const double _kRowHeight = 44;
const double _kPlainHeight = 64;
const double _kActionHeight = 120;

const Duration _kEnter = Duration(milliseconds: 440);
const Duration _kExit = Duration(milliseconds: 260);
const Duration _kResize = Duration(milliseconds: 360);
const Curve _kSpring = Cubic(0.22, 1.12, 0.36, 1);
const Curve _kExitCurve = Cubic(0.4, 0, 1, 1);

const double _kDismissDown = 24;
const double _kDismissSide = 72;

class _Entry {
  _Entry(this.toast, {required this.isPill});

  AppToast toast;
  final bool isPill;
  bool leaving = false;
  double dy = 0;
  double scale = 1;
  bool open = true;

  int get id => toast.id;
}

class _ToastLayer extends StatefulWidget {
  const _ToastLayer({required this.controller, required this.dock});

  final AppToastController controller;
  final AppToastDock dock;

  @override
  State<_ToastLayer> createState() => _ToastLayerState();
}

class _ToastLayerState extends State<_ToastLayer> {
  final List<_Entry> _entries = <_Entry>[];
  final Map<int, double> _heights = <int, double>{};

  /// Avisos entrando, saindo ou sendo arrastados. Só enquanto há algum a
  /// camada é cortada no topo da barra (o aviso passa "por trás" dela);
  /// parado, o aviso mantém a sombra inteira.
  final Set<int> _moving = <int>{};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    widget.dock.addListener(_onDock);
    _sync(initial: true);
  }

  @override
  void didUpdateWidget(_ToastLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
      _sync();
    }
    if (!identical(oldWidget.dock, widget.dock)) {
      oldWidget.dock.removeListener(_onDock);
      widget.dock.addListener(_onDock);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    widget.dock.removeListener(_onDock);
    super.dispose();
  }

  void _onDock() {
    if (mounted) setState(() {});
  }

  void _sync({bool initial = false}) {
    final controller = widget.controller;
    final live = <int, AppToast>{
      for (final t in controller.stack) t.id: t,
      if (controller.pill != null) controller.pill!.id: controller.pill!,
    };
    for (final entry in _entries) {
      final toast = live.remove(entry.id);
      if (toast != null) {
        entry.toast = toast;
      } else {
        entry.leaving = true;
        _moving.add(entry.id);
      }
    }
    for (final toast in live.values) {
      _entries.add(
        _Entry(toast, isPill: identical(toast, controller.pill)),
      );
      _moving.add(toast.id);
      _announce(toast);
    }
    if (!initial && mounted) setState(() {});
  }

  void _announce(AppToast toast) {
    switch (toast.tone) {
      case AppToastTone.success:
        unawaited(HapticFeedback.successNotification());
      case AppToastTone.error:
        unawaited(HapticFeedback.errorNotification());
      case AppToastTone.warning:
        unawaited(HapticFeedback.warningNotification());
      case AppToastTone.info:
        unawaited(HapticFeedback.selectionClick());
    }
    // Erro e aviso interrompem o leitor de tela; sucesso e informação usam a
    // região viva do próprio cartão (educada).
    if (toast.tone == AppToastTone.error ||
        toast.tone == AppToastTone.warning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final message =
            toast.body == null ? toast.title : '${toast.title}. ${toast.body}';
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            message,
            Directionality.of(context),
            assertiveness: Assertiveness.assertive,
          ),
        );
      });
    }
  }

  void _onGone(int id) {
    if (!mounted) return;
    setState(() {
      _entries.removeWhere((e) => e.id == id && e.leaving);
      if (_entries.every((e) => e.id != id)) {
        _heights.remove(id);
        _moving.remove(id);
      }
    });
  }

  void _onMotion(int id, bool moving) {
    if (!mounted) return;
    if (!moving && _entries.any((e) => e.id == id && e.leaving)) return;
    final changed = moving ? _moving.add(id) : _moving.remove(id);
    if (changed) setState(() {});
  }

  void _onMeasured(int id, double height) {
    final previous = _heights[id];
    if (previous != null && (previous - height).abs() < 0.5) return;
    if (!mounted) return;
    setState(() => _heights[id] = height);
  }

  double _heightOf(AppToast toast) =>
      _heights[toast.id] ??
      (toast.action != null && !toast.hasInlineAction
          ? _kActionHeight
          : _kPlainHeight);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (_entries.isEmpty) return const SizedBox.shrink();
    final media = MediaQuery.of(context);
    final reduceMotion = media.disableAnimations;
    final keyboard = media.viewInsets.bottom;
    final barTop = widget.dock.barTopFromBottom;

    // Onde o aviso pousa: acima do teclado, senão 8 px acima da barra de
    // navegação, senão acima da área segura.
    final double bottom;
    final double clipBottom;
    if (keyboard > 0) {
      bottom = keyboard + 12;
      clipBottom = keyboard;
    } else if (barTop != null) {
      bottom = barTop + _kBarGap;
      clipBottom = barTop;
    } else {
      bottom = media.viewPadding.bottom + 16;
      clipBottom = 0;
    }
    final side = math.max(_kSide, (media.size.width - _kMaxWidth) / 2);

    final byId = <int, _Entry>{
      for (final e in _entries)
        if (!e.leaving) e.id: e,
    };
    final cards = <_Entry>[
      for (final t in controller.stack)
        if (byId[t.id] != null) byId[t.id]!,
    ];
    final expanded = controller.expanded;
    final frontHeight = cards.isEmpty ? 0.0 : _heightOf(cards.first.toast);
    var y = 0.0;
    for (var i = 0; i < cards.length; i++) {
      final entry = cards[i];
      if (expanded) {
        entry
          ..dy = -y
          ..scale = 1
          ..open = true;
      } else {
        entry
          ..dy = -_kPeek * i
          ..scale = 1 - _kPeekScale * i
          ..open = i == 0;
      }
      y += _heightOf(entry.toast) + _kStackGap;
    }
    final n = cards.length;
    // Topo da pilha, já com o respiro de cima.
    final top = n == 0
        ? 0.0
        : expanded
            ? y
            : frontHeight + _kPeek * (n - 1) + _kStackGap;
    final pillLift = n == 0
        ? 0.0
        : n > 1
            ? top + 40
            : top;

    final moveDuration = reduceMotion ? Duration.zero : _kEnter;
    // Quem sai da frente desce por cima; quem cai do fundo some por baixo.
    final leavingBack = _entries
        .where((e) => e.leaving && !e.isPill && !e.open)
        .toList(growable: false);
    final leavingFront = _entries
        .where((e) => e.leaving && !e.isPill && e.open)
        .toList(growable: false);
    final pills = _entries.where((e) => e.isPill).toList(growable: false);

    Widget cardSlot(_Entry entry, {required int index}) {
      return AnimatedPositioned(
        key: ValueKey<String>('toast-${entry.id}'),
        duration: moveDuration,
        curve: Curves.easeOutCubic,
        left: side,
        right: side,
        bottom: bottom,
        child: _ToastSlot(
          entry: entry,
          controller: controller,
          frontHeight: frontHeight,
          height: _heightOf(entry.toast),
          behind: index,
          reduceMotion: reduceMotion,
          onGone: _onGone,
          onMotion: _onMotion,
          onMeasured: _onMeasured,
        ),
      );
    }

    // Sem `Material` aqui: ele absorveria todos os toques do app.
    return ClipRect(
      clipper: _BottomInsetClipper(_moving.isEmpty ? 0 : clipBottom),
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        child: Stack(
          children: [
            for (final entry in leavingBack) cardSlot(entry, index: 2),
            for (var i = cards.length - 1; i >= 0; i--)
              cardSlot(cards[i], index: i),
            for (final entry in leavingFront) cardSlot(entry, index: 0),
            if (n > 1)
              AnimatedPositioned(
                key: const ValueKey<String>('toast-toggle'),
                duration: moveDuration,
                curve: Curves.easeOutCubic,
                right: side,
                bottom: bottom + top - 6,
                child: _StackToggle(
                  hidden: [for (final e in cards.skip(1)) e.toast.tone],
                  expanded: expanded,
                  total: n,
                  onTap: controller.toggleExpanded,
                ),
              ),
            for (final entry in pills)
              AnimatedPositioned(
                key: ValueKey<String>('toast-${entry.id}'),
                duration: moveDuration,
                curve: Curves.easeOutCubic,
                left: side,
                right: side,
                bottom: bottom + pillLift,
                child: Align(
                  heightFactor: 1,
                  child: _ToastSlot(
                    entry: entry,
                    controller: controller,
                    frontHeight: 44,
                    height: 44,
                    behind: 0,
                    reduceMotion: reduceMotion,
                    onGone: _onGone,
                    onMotion: _onMotion,
                    onMeasured: _onMeasured,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Corta a camada no topo da barra de navegação: o aviso entra e sai "por
/// trás" dela, e a sombra não vaza por cima.
class _BottomInsetClipper extends CustomClipper<Rect> {
  const _BottomInsetClipper(this.inset);

  final double inset;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, math.max(0, size.height - inset));

  @override
  bool shouldReclip(_BottomInsetClipper oldClipper) => oldClipper.inset != inset;
}

class _ToastSlot extends StatefulWidget {
  const _ToastSlot({
    required this.entry,
    required this.controller,
    required this.frontHeight,
    required this.height,
    required this.behind,
    required this.reduceMotion,
    required this.onGone,
    required this.onMotion,
    required this.onMeasured,
  });

  final _Entry entry;
  final AppToastController controller;
  final double frontHeight;

  /// Altura deste aviso: de quanto ele desce para entrar e sair.
  final double height;

  /// Quantos cartões há na frente deste (0 = o da frente).
  final int behind;
  final bool reduceMotion;
  final ValueChanged<int> onGone;

  /// Começou a ser arrastado (true) ou assentou no lugar (false).
  final void Function(int id, bool moving) onMotion;
  final void Function(int id, double height) onMeasured;

  @override
  State<_ToastSlot> createState() => _ToastSlotState();
}

class _ToastSlotState extends State<_ToastSlot> with TickerProviderStateMixin {
  late final AnimationController _presence;
  late final CurvedAnimation _presenceCurve;
  late final AnimationController _clock;
  late final AnimationController _settle;

  int _generation = 0;
  bool _leaving = false;
  bool _dragging = false;
  bool _pastThreshold = false;

  /// Deslocamento bruto do dedo e o já filtrado (um eixo, com resistência).
  Offset _rawDrag = Offset.zero;
  Offset _drag = Offset.zero;

  /// De onde o cartão volta quando o gesto não chega a dispensar.
  Offset _settleStart = Offset.zero;

  /// Saída lateral: até onde o cartão segue depois do deslize.
  double _exitSide = 0;

  AppToast get _toast => widget.entry.toast;
  int get _id => widget.entry.id;

  Duration get _enterDuration =>
      widget.reduceMotion ? const Duration(milliseconds: 160) : _kEnter;
  Duration get _exitDuration =>
      widget.reduceMotion ? const Duration(milliseconds: 160) : _kExit;

  @override
  void initState() {
    super.initState();
    _presence = AnimationController(
      vsync: this,
      duration: _enterDuration,
      reverseDuration: _exitDuration,
    )..addStatusListener(_onRestStatus);
    _presenceCurve = CurvedAnimation(
      parent: _presence,
      curve: _kSpring,
      reverseCurve: _kExitCurve.flipped,
    );
    _clock = AnimationController(vsync: this, duration: _toast.duration)
      ..addStatusListener(_onClockStatus);
    _settle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    )..addStatusListener(_onRestStatus);
    _generation = _toast.generation;
    // Direto no controlador: segurar o aviso para o relógio na hora, sem
    // esperar o próximo quadro.
    widget.controller.addListener(_syncClock);
    _presence.forward();
    _syncClock();
  }

  @override
  void didUpdateWidget(_ToastSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _presence
      ..duration = _enterDuration
      ..reverseDuration = _exitDuration;
    if (_toast.generation != _generation) {
      _generation = _toast.generation;
      _clock
        ..duration = _toast.duration
        ..value = 0;
    }
    if (widget.entry.leaving && !_leaving) {
      _leaving = true;
      _clock.stop();
      _presence.reverse().whenCompleteOrCancel(() {
        if (mounted) widget.onGone(_id);
      });
    }
    _syncClock();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncClock);
    _presenceCurve.dispose();
    _presence.dispose();
    _clock.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _syncClock() {
    if (_leaving) return;
    final running = widget.controller.isRunning(_id);
    if (running && !_clock.isAnimating && _clock.value < 1) {
      _clock.forward();
    } else if (!running && _clock.isAnimating) {
      _clock.stop();
    }
  }

  void _onRestStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_leaving && !_dragging) {
      widget.onMotion(_id, false);
    }
  }

  void _onClockStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_leaving) {
      widget.controller.dismiss(_id);
    }
  }

  void _dismiss({double side = 0}) {
    _exitSide = side;
    widget.controller.dismiss(_id);
  }

  Future<void> _runAction() async {
    final action = _toast.action;
    final controller = widget.controller;
    final id = _id;
    if (action == null || controller.isBusy(id)) return;
    final result = action.onPressed();
    if (result is! Future) {
      controller.dismiss(id);
      return;
    }
    controller.setBusy(id, true);
    try {
      await result;
    } finally {
      controller
        ..setBusy(id, false)
        ..dismiss(id);
    }
  }

  void _onPanStart(DragStartDetails details) {
    _settle.stop();
    widget.onMotion(_id, true);
    setState(() {
      _dragging = true;
      _pastThreshold = false;
      _rawDrag = Offset.zero;
      _drag = Offset.zero;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final raw = _rawDrag = _rawDrag + details.delta;
    final sideways = raw.dx.abs() > raw.dy.abs();
    // Um eixo por vez; para cima há resistência (o aviso não sobe).
    final next = sideways
        ? Offset(raw.dx, 0)
        : Offset(0, raw.dy < 0 ? raw.dy * 0.18 : raw.dy);
    final past = next.dx.abs() > _kDismissSide || next.dy > _kDismissDown;
    if (past && !_pastThreshold) unawaited(HapticFeedback.lightImpact());
    setState(() {
      _pastThreshold = past;
      _drag = next;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond;
    final drag = _drag;
    if (drag.dx.abs() > _kDismissSide ||
        (drag.dx != 0 && velocity.dx.abs() > 900)) {
      final width = context.size?.width ?? 360;
      // O deslocamento fica onde o dedo soltou: a saída parte dali.
      _dismiss(side: drag.dx.sign * (width + 60));
      return;
    }
    if (drag.dy > _kDismissDown || (drag.dy > 0 && velocity.dy > 900)) {
      _dismiss();
      return;
    }
    _settleBack();
  }

  void _settleBack() {
    final from = _drag;
    setState(() {
      _dragging = false;
      _pastThreshold = false;
      _settleStart = from;
      _rawDrag = Offset.zero;
      _drag = Offset.zero;
    });
    if (widget.reduceMotion) {
      _settle.value = 1;
      widget.onMotion(_id, false);
    } else {
      _settle.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final isPill = entry.isPill;
    final open = entry.open || isPill;
    final canDrag = open && !_leaving;

    final Widget surface;
    if (isPill) {
      surface = _ToastPill(
        toast: _toast,
        clock: _clock,
        reduceMotion: widget.reduceMotion,
        onTap: _dismiss,
      );
    } else {
      surface = _ToastCard(
        toast: _toast,
        clock: _clock,
        open: open,
        behind: widget.behind,
        frontHeight: widget.frontHeight,
        busy: widget.controller.isBusy(_id),
        reduceMotion: widget.reduceMotion,
        onClose: _dismiss,
        onAction: _runAction,
        onExpand: () => widget.controller.setExpanded(true),
        onMeasured: (h) => widget.onMeasured(_id, h),
      );
    }

    final interactive = Listener(
      onPointerDown: (_) => widget.controller.hold(_id),
      onPointerUp: (_) => widget.controller.release(_id),
      onPointerCancel: (_) => widget.controller.release(_id),
      child: GestureDetector(
        onPanStart: canDrag ? _onPanStart : null,
        onPanUpdate: canDrag ? _onPanUpdate : null,
        onPanEnd: canDrag ? _onPanEnd : null,
        onPanCancel: canDrag ? _settleBack : null,
        child: surface,
      ),
    );

    final moving = AnimatedBuilder(
      animation: Listenable.merge([_presence, _settle]),
      builder: (context, child) {
        final p = _presenceCurve.value;
        // Parado, arrastando, voltando ao lugar ou saindo de onde soltou.
        final rest = (_dragging || _leaving)
            ? _drag
            : _settleStart * (1 - Curves.easeOutCubic.transform(_settle.value));
        var dx = rest.dx;
        var dy = rest.dy;
        var scale = 1.0;
        if (_exitSide != 0) {
          dx = _exitSide + (rest.dx - _exitSide) * p;
        } else if (!widget.reduceMotion) {
          // Entra e sai por trás da barra.
          dy += (1 - p) * (widget.height + 48);
          scale = 0.94 + 0.06 * p;
        }
        return Opacity(
          opacity: (p * 1.6).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(
              scale: (_dragging && !_pastThreshold) ? 0.985 : scale,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: interactive,
    );

    if (isPill) return moving;

    // Lugar na pilha: recuo (dx) e escala (dy) de quem está atrás.
    return TweenAnimationBuilder<Offset>(
      tween: Tween<Offset>(end: Offset(entry.dy, entry.scale)),
      duration: widget.reduceMotion ? Duration.zero : _kEnter,
      curve: _kSpring,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, value.dx),
        child: Transform.scale(
          scale: value.dy,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
      child: moving,
    );
  }
}

class _TonePalette {
  const _TonePalette(this.color, this.glyph);

  final Color color;
  final _Glyph glyph;

  static _TonePalette of(BuildContext context, AppToastTone tone) {
    final colors = context.themeColors;
    return switch (tone) {
      AppToastTone.success => _TonePalette(colors.win, _Glyph.check),
      AppToastTone.error => _TonePalette(colors.live, _Glyph.bang),
      AppToastTone.warning => _TonePalette(colors.pending, _Glyph.triangle),
      AppToastTone.info => _TonePalette(colors.brandText, _Glyph.info),
    };
  }
}

class _Surface {
  const _Surface({
    required this.fill,
    required this.behind1,
    required this.behind2,
    required this.border,
    required this.shadows,
  });

  final Color fill;
  final Color behind1;
  final Color behind2;
  final Color border;
  final List<BoxShadow> shadows;

  Color fillFor(int behind) => switch (behind) {
        0 => fill,
        1 => behind1,
        _ => behind2,
      };

  static _Surface of(BuildContext context) {
    final colors = context.themeColors;
    if (colors.isDark) {
      return _Surface(
        fill: colors.surfaceSheet,
        behind1: const Color(0xFF17171A),
        behind2: colors.surfaceRaised,
        border: colors.onSurface.withValues(alpha: 0.16),
        shadows: const [
          BoxShadow(
            color: Color(0x8F000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      );
    }
    return _Surface(
      fill: colors.white,
      behind1: Color.lerp(colors.white, colors.surfaceSheet, 0.45)!,
      behind2: Color.lerp(colors.white, colors.surfaceSheet, 0.8)!,
      border: colors.onSurface.withValues(alpha: 0.12),
      shadows: const [
        BoxShadow(
          color: Color(0x29000000),
          blurRadius: 28,
          offset: Offset(0, 12),
        ),
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.toast,
    required this.clock,
    required this.open,
    required this.behind,
    required this.frontHeight,
    required this.busy,
    required this.reduceMotion,
    required this.onClose,
    required this.onAction,
    required this.onExpand,
    required this.onMeasured,
  });

  final AppToast toast;
  final Animation<double> clock;
  final bool open;
  final int behind;
  final double frontHeight;
  final bool busy;
  final bool reduceMotion;
  final VoidCallback onClose;
  final VoidCallback onAction;
  final VoidCallback onExpand;
  final ValueChanged<double> onMeasured;

  @override
  Widget build(BuildContext context) {
    final surface = _Surface.of(context);
    final decoration = BoxDecoration(
      color: surface.fillFor(open ? 0 : behind),
      borderRadius: BorderRadius.circular(_kCardRadius),
      border: Border.all(color: surface.border),
      boxShadow: surface.shadows,
    );

    final Widget child;
    if (open) {
      child = _MeasureSize(
        onChange: (size) => onMeasured(size.height + 2),
        child: _content(context),
      );
    } else {
      // Cartão de trás: só a silhueta, com a altura do da frente. Tocar
      // abre a pilha.
      child = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onExpand,
        child: SizedBox(
          height: math.max(0, frontHeight - 2),
          width: double.infinity,
        ),
      );
    }

    final isPolite = toast.tone == AppToastTone.success ||
        toast.tone == AppToastTone.info;
    return Semantics(
      container: true,
      liveRegion: open && isPolite,
      onDismiss: open ? onClose : null,
      child: ExcludeSemantics(
        excluding: !open,
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
          decoration: decoration,
          clipBehavior: Clip.antiAlias,
          child: AnimatedSize(
            duration: reduceMotion ? Duration.zero : _kResize,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final colors = context.themeColors;
    final palette = _TonePalette.of(context, toast.tone);
    final action = toast.action;
    final inline = toast.hasInlineAction;
    final hasBody = toast.body != null;

    final ring = _TimeRing(
      clock: clock,
      color: palette.color,
      glyph: palette.glyph,
      size: 40,
      stroke: 2.5,
      reduceMotion: reduceMotion,
    );

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          toast.title,
          // Mensagem antiga, de uma frase só: pode quebrar em mais linhas.
          maxLines: hasBody ? 1 : 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            height: 18 / 14,
            fontWeight: hasBody ? FontWeight.w700 : FontWeight.w600,
            letterSpacing: -0.2,
            color: colors.onSurface,
          ),
        ),
        if (hasBody) ...[
          const SizedBox(height: 2),
          Text(
            toast.body!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ],
    );

    final row = Row(
      children: [
        // Com a ação na linha não cabe o X: o anel é o botão de fechar.
        if (inline)
          _Tappable(
            label: 'Dispensar aviso',
            onTap: onClose,
            radius: 22,
            child: ring,
          )
        else
          ExcludeSemantics(child: ring),
        const SizedBox(width: 12),
        Expanded(child: text),
        if (inline) ...[
          const SizedBox(width: 8),
          _Tappable(
            label: action!.label,
            onTap: onAction,
            radius: 14,
            fill: colors.onSurface.withValues(alpha: 0.12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: _ActionLabel(
                    action: action,
                    busy: busy,
                    color: colors.onSurface,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ] else ...[
          const SizedBox(width: 4),
          _Tappable(
            label: 'Dispensar aviso',
            onTap: onClose,
            radius: 14,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: _GlyphIcon(
                  glyph: _Glyph.close,
                  color: colors.onSurfaceMuted,
                  size: 18,
                  stroke: 2,
                ),
              ),
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        _kCardPadding,
        _kCardPaddingV,
        inline ? _kCardPadding - 2 : _kCardPadding - 8,
        _kCardPaddingV,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kRowHeight),
            child: row,
          ),
          if (action != null && !inline) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 52, right: 8),
              child: _Tappable(
                label: action.label,
                onTap: onAction,
                radius: 12,
                fill: colors.onSurface,
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: _ActionLabel(
                      action: action,
                      busy: busy,
                      color: colors.canvas,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionLabel extends StatelessWidget {
  const _ActionLabel({
    required this.action,
    required this.busy,
    required this.color,
    required this.fontSize,
  });

  final AppToastAction action;
  final bool busy;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      busy ? (action.busyLabel ?? action.label) : action.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: color,
      ),
    );
    if (!busy) return label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        ),
        const SizedBox(width: 8),
        Flexible(child: label),
      ],
    );
  }
}

class _ToastPill extends StatelessWidget {
  const _ToastPill({
    required this.toast,
    required this.clock,
    required this.reduceMotion,
    required this.onTap,
  });

  final AppToast toast;
  final Animation<double> clock;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final surface = _Surface.of(context);
    final palette = _TonePalette.of(context, toast.tone);
    final isPolite = toast.tone == AppToastTone.success ||
        toast.tone == AppToastTone.info;
    return Semantics(
      container: true,
      liveRegion: isPolite,
      button: true,
      label: '${toast.title}. Toque para dispensar',
      onTap: onTap,
      onDismiss: onTap,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 7, right: 18),
            decoration: BoxDecoration(
              color: surface.fill,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: surface.border),
              boxShadow: surface.shadows,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TimeRing(
                  clock: clock,
                  color: palette.color,
                  glyph: palette.glyph,
                  size: 28,
                  stroke: 2,
                  reduceMotion: reduceMotion,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    toast.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Seletor da pilha: mostra os tons de quem está escondido atrás ("+2") para
/// um erro não sumir, e abre ou recolhe a pilha.
class _StackToggle extends StatelessWidget {
  const _StackToggle({
    required this.hidden,
    required this.expanded,
    required this.total,
    required this.onTap,
  });

  final List<AppToastTone> hidden;
  final bool expanded;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final surface = _Surface.of(context);
    return _Tappable(
      label: expanded
          ? 'Recolher avisos'
          : 'Mostrar todos os avisos, $total',
      onTap: onTap,
      radius: 16,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Container(
            height: 32,
            padding: EdgeInsets.only(left: expanded ? 14 : 8, right: 10),
            decoration: BoxDecoration(
              color: surface.fill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: surface.border),
              boxShadow: surface.shadows,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!expanded) ...[
                  for (final tone in hidden.reversed) ...[
                    _MiniTone(tone: tone),
                    const SizedBox(width: 6),
                  ],
                ],
                Text(
                  expanded ? 'Recolher' : '+${hidden.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: _GlyphIcon(
                    glyph: _Glyph.chevronUp,
                    color: colors.onSurfaceMuted,
                    size: 16,
                    stroke: 2.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniTone extends StatelessWidget {
  const _MiniTone({required this.tone});

  final AppToastTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = _TonePalette.of(context, tone);
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: palette.color.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: _GlyphIcon(
          glyph: palette.glyph,
          color: palette.color,
          size: 12,
          stroke: 3,
        ),
      ),
    );
  }
}

/// Alvo de toque com rótulo para o leitor de tela e leve escurecida ao
/// pressionar. Sem `InkWell`: a camada vive fora do navegador.
class _Tappable extends StatefulWidget {
  const _Tappable({
    required this.label,
    required this.onTap,
    required this.child,
    required this.radius,
    this.fill,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final Color? fill;

  @override
  State<_Tappable> createState() => _TappableState();
}

class _TappableState extends State<_Tappable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    // Nó próprio: sem isso o botão se funde ao texto do cartão e o leitor
    // de tela lê o aviso inteiro como um botão só.
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 100),
            opacity: _pressed ? 0.6 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.fill,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Anel que esvazia com o tempo, em volta do ícone do tom. É o único lugar
/// do aviso com a cor do tom.
class _TimeRing extends StatelessWidget {
  const _TimeRing({
    required this.clock,
    required this.color,
    required this.glyph,
    required this.size,
    required this.stroke,
    required this.reduceMotion,
  });

  final Animation<double> clock;
  final Color color;
  final _Glyph glyph;
  final double size;
  final double stroke;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.75;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: clock,
              builder: (context, _) => CustomPaint(
                painter: _RingPainter(
                  color: color,
                  stroke: stroke,
                  // Com "reduzir movimento" o anel fica cheio e parado.
                  remaining: reduceMotion ? 1 : 1 - clock.value,
                ),
              ),
            ),
          ),
          Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: _GlyphIcon(
                glyph: glyph,
                color: color,
                size: inner * 0.62,
                stroke: 2.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.color,
    required this.stroke,
    required this.remaining,
  });

  final Color color;
  final double stroke;
  final double remaining;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color.withValues(alpha: 0.2);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (remaining <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * remaining.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.remaining != remaining ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}

enum _Glyph { check, bang, triangle, info, close, chevronUp }

class _GlyphIcon extends StatelessWidget {
  const _GlyphIcon({
    required this.glyph,
    required this.color,
    required this.size,
    required this.stroke,
  });

  final _Glyph glyph;
  final Color color;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, color, stroke)),
      );
}

/// Ícones de traço do desenho, numa grade de 24.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.stroke);

  final _Glyph glyph;
  final Color color;

  /// Espessura na grade de 24.
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final path = Path();
    switch (glyph) {
      case _Glyph.check:
        path
          ..moveTo(5.5, 12.5)
          ..lineTo(10, 17)
          ..lineTo(19, 7);
      case _Glyph.bang:
        path
          ..moveTo(12, 5)
          ..lineTo(12, 13.5)
          ..moveTo(12, 18.5)
          ..lineTo(12, 18.51);
      case _Glyph.triangle:
        path
          ..moveTo(12, 3.5)
          ..lineTo(21.5, 20)
          ..lineTo(2.5, 20)
          ..close()
          ..moveTo(12, 10)
          ..lineTo(12, 14)
          ..moveTo(12, 17)
          ..lineTo(12, 17.01);
      case _Glyph.info:
        path
          ..moveTo(12, 10.5)
          ..lineTo(12, 19)
          ..moveTo(12, 5.5)
          ..lineTo(12, 5.51);
      case _Glyph.close:
        path
          ..moveTo(6, 6)
          ..lineTo(18, 18)
          ..moveTo(18, 6)
          ..lineTo(6, 18);
      case _Glyph.chevronUp:
        path
          ..moveTo(6, 15)
          ..lineTo(12, 9)
          ..lineTo(18, 15);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}

/// Avisa o tamanho do filho depois do layout.
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onChange, required super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    final current = size;
    if (_last == current) return;
    _last = current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onChange(current);
    });
  }
}
