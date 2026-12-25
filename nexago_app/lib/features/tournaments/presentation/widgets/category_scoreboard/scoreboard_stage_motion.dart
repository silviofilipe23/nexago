import 'package:flutter/widgets.dart';

/// O ponto do ao vivo. Pulsa sem parar, menos com "reduzir movimento".
class ScoreboardStagePulse extends StatefulWidget {
  const ScoreboardStagePulse({super.key, required this.color, this.size = 8});

  final Color color;
  final double size;

  @override
  State<ScoreboardStagePulse> createState() => _ScoreboardStagePulseState();
}

class _ScoreboardStagePulseState extends State<ScoreboardStagePulse>
    with SingleTickerProviderStateMixin {
  static const _halfBeat = Duration(milliseconds: 800);
  static const _faintest = 0.35;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _halfBeat,
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: _faintest,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: FadeTransition(
      opacity: _opacity,
      child: DecoratedBox(
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
        child: SizedBox.square(dimension: widget.size),
      ),
    ),
  );
}

/// Botão do palco: encolhe um pouco sob o dedo. O leitor de tela lê
/// [semanticsLabel], não o conteúdo.
class ScoreboardStagePressable extends StatefulWidget {
  const ScoreboardStagePressable({
    super.key,
    required this.semanticsLabel,
    required this.onTap,
    required this.child,
    this.toggled,
  });

  final String semanticsLabel;
  final VoidCallback onTap;
  final Widget child;

  /// Só em botão que liga e desliga.
  final bool? toggled;

  @override
  State<ScoreboardStagePressable> createState() =>
      _ScoreboardStagePressableState();
}

class _ScoreboardStagePressableState extends State<ScoreboardStagePressable> {
  static const _pressedScale = 0.97;
  static const _duration = Duration(milliseconds: 120);

  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed != value) setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isCalm = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      button: true,
      toggled: widget.toggled,
      label: widget.semanticsLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        child: AnimatedScale(
          scale: _isPressed && !isCalm ? _pressedScale : 1,
          duration: isCalm ? Duration.zero : _duration,
          child: widget.child,
        ),
      ),
    );
  }
}
