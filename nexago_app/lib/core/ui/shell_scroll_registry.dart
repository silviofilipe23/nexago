import 'package:flutter/material.dart';

import '../layout/shell_tab_bar_collapse.dart';

/// Um [ScrollController] por aba do shell — usado para voltar ao topo no menu.
class ShellScrollRegistry {
  ShellScrollRegistry(int tabCount)
    : _controllers = List.generate(tabCount, (_) => ScrollController()),
      _topRequests = List.generate(tabCount, (_) => _TopRequest()),
      tabBarCollapse = ShellTabBarCollapseController();

  final List<ScrollController> _controllers;
  final List<_TopRequest> _topRequests;
  final ShellTabBarCollapseController tabBarCollapse;

  ScrollController controllerFor(int index) {
    assert(index >= 0 && index < _controllers.length);
    return _controllers[index];
  }

  /// Avisa quando pedem o topo da aba [index]. Para a tela que não rola e
  /// "volta ao topo" do jeito dela (a Início fecha a prateleira e o leque).
  Listenable topRequestsOf(int index) => _topRequests[index];

  void scrollToTop(int index) {
    if (index < 0 || index >= _controllers.length) return;
    tabBarCollapse.expand();
    _topRequests[index].fire();
    final controller = _controllers[index];
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void dispose() {
    tabBarCollapse.dispose();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final request in _topRequests) {
      request.dispose();
    }
  }
}

class _TopRequest extends ChangeNotifier {
  void fire() => notifyListeners();
}
