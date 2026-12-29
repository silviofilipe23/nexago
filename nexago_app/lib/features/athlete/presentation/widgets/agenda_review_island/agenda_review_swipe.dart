import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_typography.dart';
import '../arena_review_pulso/pulso_look.dart';
import 'agenda_review_look.dart';

/// Deslizar a ilha para o lado, ou para cima, é o "Agora não".
///
/// O gesto só nasce na `zone` que [builder] recebe e põe embaixo das estrelas e
/// do X: sobre as estrelas, deslizar é dar nota. Para baixo ninguém pega: é o
/// puxar-para-atualizar da Agenda.
class AgendaReviewSwipe extends StatefulWidget {
  const AgendaReviewSwipe({
    super.key,
    required this.enabled,
    required this.allowUp,
    required this.onDismiss,
    required this.builder,
  });

  final bool enabled;

  /// Desligado quando a tela é baixa e rola: aí para cima é rolagem.
  final bool allowUp;
  final VoidCallback onDismiss;
  final Widget Function(BuildContext context, Widget zone) builder;

  @override
  State<AgendaReviewSwipe> createState() => _AgendaReviewSwipeState();
}

class _AgendaReviewSwipeState extends State<AgendaReviewSwipe>
    with SingleTickerProviderStateMixin {
  /// Quanto andar para valer, devagar; ou a velocidade de um peteleco.
  static const double _sideReach = 88;
  static const double _upReach = 32;
  static const double _fling = 700;

  static const double _fadeOver = 500;
  static const double _maxFade = 0.4;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: AgendaReviewLook.leave,
  )..addListener(_followSettle);

  final _offset = ValueNotifier<Offset>(Offset.zero);
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  bool _leaving = false;

  @override
  void dispose() {
    _settle.dispose();
    _offset.dispose();
    super.dispose();
  }

  void _followSettle() => _offset.value = Offset.lerp(
    _from,
    _to,
    Curves.easeOut.transform(_settle.value),
  )!;

  void _drag(Offset delta) {
    if (_leaving) return;
    _settle.stop();
    final next = _offset.value + delta;
    _offset.value = Offset(next.dx, next.dy > 0 ? 0 : next.dy);
  }

  void _end({required bool sideways, required double velocity}) {
    if (_leaving) return;
    final offset = _offset.value;
    final moved = sideways ? offset.dx : offset.dy;
    final reach = sideways ? _sideReach : _upReach;
    // O peteleco só conta no sentido em que a ilha já foi.
    final flung = velocity.abs() > _fling && velocity.sign == moved.sign;
    if (moved.abs() < reach && !flung) {
      _moveTo(Offset.zero);
      return;
    }
    _leaving = true;
    HapticFeedback.selectionClick();
    final size = context.size ?? Size.zero;
    _moveTo(
      sideways
          ? Offset(size.width * 1.1 * moved.sign, 0)
          : Offset(0, -size.height),
      then: widget.onDismiss,
    );
  }

  void _moveTo(Offset target, {VoidCallback? then}) {
    _from = _offset.value;
    _to = target;
    if (PulsoMotion.still(context)) {
      _offset.value = target;
      then?.call();
      return;
    }
    _settle.forward(from: 0).whenComplete(() {
      if (mounted) then?.call();
    });
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: ExcludeSemantics(
          child: ValueListenableBuilder(
            valueListenable: _offset,
            builder: (_, offset, _) => _Trail(offset),
          ),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _offset,
        child: widget.builder(context, _zone()),
        builder: (_, offset, child) => Transform.translate(
          offset: offset,
          child: Opacity(
            opacity: 1 - (offset.distance / _fadeOver).clamp(0, _maxFade),
            child: child,
          ),
        ),
      ),
    ],
  );

  Widget _zone() => RawGestureDetector(
    key: const ValueKey('agenda-review-swipe'),
    behavior: HitTestBehavior.opaque,
    // Para o leitor de tela o "Agora não" é o X.
    excludeFromSemantics: true,
    gestures: {
      if (widget.enabled)
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(
              HorizontalDragGestureRecognizer.new,
              (drag) => drag
                ..onUpdate = ((details) => _drag(Offset(details.delta.dx, 0)))
                ..onEnd = ((details) => _end(
                  sideways: true,
                  velocity: details.primaryVelocity ?? 0,
                ))
                ..onCancel = (() => _end(sideways: true, velocity: 0)),
            ),
      if (widget.enabled && widget.allowUp)
        _UpwardDragRecognizer:
            GestureRecognizerFactoryWithHandlers<_UpwardDragRecognizer>(
              _UpwardDragRecognizer.new,
              (drag) => drag
                ..onUpdate = ((details) => _drag(Offset(0, details.delta.dy)))
                ..onEnd = ((details) => _end(
                  sideways: false,
                  velocity: details.primaryVelocity ?? 0,
                ))
                ..onCancel = (() => _end(sideways: false, velocity: 0)),
            ),
    },
  );
}

/// Arrasto vertical que só aceita subir. Descendo, a página fica com o gesto.
class _UpwardDragRecognizer extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved < 0 &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

/// O que a ilha deixa à mostra ao sair do lugar: para onde ela vai.
class _Trail extends StatelessWidget {
  const _Trail(this.offset);

  final Offset offset;

  @override
  Widget build(BuildContext context) {
    if (offset.dx.abs() < 1) return const SizedBox.shrink();
    return Align(
      alignment: offset.dx > 0 ? Alignment.centerLeft : Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Opacity(
          opacity: (offset.dx.abs() / _AgendaReviewSwipeState._sideReach).clamp(
            0,
            1,
          ),
          child: Text(
            'Agora não',
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
