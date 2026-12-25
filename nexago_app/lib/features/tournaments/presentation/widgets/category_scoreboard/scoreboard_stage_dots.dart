import 'package:flutter/widgets.dart';

/// Quantas páginas o palco tem e em qual está. Enfeite: quem lê com o leitor
/// de tela tem o botão de próxima.
class ScoreboardStageDots extends StatelessWidget {
  const ScoreboardStageDots({
    super.key,
    required this.count,
    required this.current,
    required this.color,
  });

  static const _size = 6.0;
  static const _currentWidth = 20.0;
  static const _restOpacity = 0.45;
  static const _duration = Duration(milliseconds: 200);

  final int count;
  final int current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration;
    return IgnorePointer(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: _size,
        children: [
          for (var index = 0; index < count; index++)
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOut,
              width: index == current ? _currentWidth : _size,
              height: _size,
              decoration: BoxDecoration(
                color: index == current
                    ? color
                    : color.withValues(alpha: _restOpacity),
                borderRadius: BorderRadius.circular(_size / 2),
              ),
            ),
        ],
      ),
    );
  }
}
