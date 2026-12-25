import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Deriva um valor da rolagem e só reconstrói quando ele muda: o cabeçalho e a
/// doca não refazem a árvore a cada quadro.
class RankingScrollSelector<T> extends StatefulWidget {
  const RankingScrollSelector({
    super.key,
    required this.listenable,
    required this.selector,
    required this.builder,
  });

  final Listenable listenable;
  final ValueGetter<T> selector;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<RankingScrollSelector<T>> createState() =>
      _RankingScrollSelectorState<T>();
}

class _RankingScrollSelectorState<T> extends State<RankingScrollSelector<T>> {
  T? _built;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_check);
  }

  @override
  void didUpdateWidget(RankingScrollSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable == widget.listenable) return;
    oldWidget.listenable.removeListener(_check);
    widget.listenable.addListener(_check);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (widget.selector() != _built) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.selector();
    _built = value;
    return widget.builder(context, value);
  }
}

/// As camadas se sobrepõem: sem isto o leitor de tela começaria pela folha.
class RankingReadingOrder extends StatelessWidget {
  const RankingReadingOrder(this.order, {super.key, required this.child});

  final double order;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order),
    child: child,
  );
}

/// Faz o alto de [child] nascer transparente.
class RankingTopFade extends StatelessWidget {
  const RankingTopFade({super.key, required this.enabled, required this.child});

  static const double _extent = 40;

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0xFF000000)],
      ).createShader(Rect.fromLTWH(0, 0, bounds.width, _extent)),
      child: child,
    );
  }
}
