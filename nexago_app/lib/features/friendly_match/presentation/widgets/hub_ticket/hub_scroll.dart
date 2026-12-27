import 'package:flutter/widgets.dart';

import '../../../domain/hub/invite_ticket_view.dart';
import 'hub_metrics.dart';
import 'hub_motion.dart';

/// A rolagem do hub inteiro: em que grupo o dedo está e quanto cada lista já
/// rolou. O cabeçalho, a luz do topo e os véus saem todos daqui, por isso
/// andam juntos.
class HubScroll extends ChangeNotifier {
  HubScroll() {
    pages.addListener(notifyListeners);
    for (final list in _lists) {
      list.addListener(notifyListeners);
    }
  }

  final PageController pages = PageController();
  final List<ScrollController> _lists = List.unmodifiable([
    for (final _ in InviteHubGroup.values) ScrollController(),
  ]);

  ScrollController listOf(InviteHubGroup group) => _lists[group.index];

  /// Posição entre os grupos, de 0 (Recebidos) a 3 (Histórico).
  double get page {
    if (!pages.hasClients) return 0;
    final last = InviteHubGroup.values.length - 1;
    return (pages.page ?? 0).clamp(0, last).toDouble();
  }

  InviteHubGroup get selected => InviteHubGroup.values[page.round()];

  /// Quanto o cabeçalho condensou, de 0 a 1.
  double get collapse => _between((offset) => offset / HubMetrics.collapse);

  /// Quanto o véu de baixo do controle fechou, de 0 a 1.
  double get fade => _between(
        (offset) => (offset - HubMetrics.collapse) / HubMetrics.fadeRange,
      );

  /// Entre dois grupos, mistura o valor do que sai com o do que entra.
  double _between(double Function(double offset) progress) {
    double at(int index) => progress(_offset(index)).clamp(0, 1).toDouble();
    final from = page.floor();
    final to = page.ceil();
    return at(from) + (at(to) - at(from)) * (page - from);
  }

  double _offset(int index) {
    final list = _lists[index];
    return list.hasClients && list.position.hasPixels ? list.offset : 0;
  }

  /// A lista encurtou sem rolar (um bilhete saiu): a posição mudou calada.
  void refresh() => notifyListeners();

  Future<void> goTo(InviteHubGroup group, {required bool animate}) async {
    if (!pages.hasClients) return;
    final distance = (page - group.index).abs();
    if (distance == 0) return;
    if (!animate) return pages.jumpToPage(group.index);
    await pages.animateToPage(
      group.index,
      duration: HubMotion.pageTurn(distance),
      curve: HubMotion.pageCurve,
    );
  }

  @override
  void dispose() {
    pages.dispose();
    for (final list in _lists) {
      list.dispose();
    }
    super.dispose();
  }
}

/// Refaz [builder] a cada passo da rolagem, com o quanto o cabeçalho
/// condensou. Com movimento reduzido só há aberto e condensado.
class HubScrollBuilder extends StatelessWidget {
  const HubScrollBuilder({
    super.key,
    required this.scroll,
    required this.builder,
    this.child,
  });

  final HubScroll scroll;
  final Widget Function(BuildContext context, double collapse, Widget? child)
      builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: scroll,
        child: child,
        builder: (context, child) {
          final collapse = scroll.collapse;
          return builder(
            context,
            HubMotion.reduced(context) ? collapse.roundToDouble() : collapse,
            child,
          );
        },
      );
}
