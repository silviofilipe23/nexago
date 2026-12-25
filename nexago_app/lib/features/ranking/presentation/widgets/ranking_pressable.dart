import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/theme/app_motion.dart';

/// Toque das peças da tela do ranking: encolhe e apaga um pouco enquanto
/// pressionada; com "reduzir movimento", só apaga. Lida como um botão só.
class RankingPressable extends StatefulWidget {
  const RankingPressable({
    super.key,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.order,
  });

  final String semanticLabel;

  /// Nulo: a peça é lida, mas não é botão.
  final VoidCallback? onTap;

  /// Ordem de leitura entre as irmãs (o 1º é lido antes do 2º).
  final double? order;
  final Widget child;

  @override
  State<RankingPressable> createState() => _RankingPressableState();
}

class _RankingPressableState extends State<RankingPressable> {
  static const _pressedScale = 0.96;
  static const _pressedOpacity = 0.8;

  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final order = widget.order;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      button: onTap != null,
      label: widget.semanticLabel,
      sortKey: order == null ? null : OrdinalSortKey(order),
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onTapDown: onTap == null ? null : (_) => _setPressed(true),
        onTapUp: onTap == null ? null : (_) => _setPressed(false),
        onTapCancel: onTap == null ? null : () => _setPressed(false),
        child: AnimatedScale(
          scale: _pressed && !still ? _pressedScale : 1,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: AnimatedOpacity(
            opacity: _pressed ? _pressedOpacity : 1,
            duration: still ? Duration.zero : AppMotion.fast,
            curve: AppMotion.curve,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
