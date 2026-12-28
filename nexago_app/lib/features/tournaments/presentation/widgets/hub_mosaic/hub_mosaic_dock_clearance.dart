import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';

/// Quanto a barra de abas ocupa a partir da base da tela.
///
/// O [nexaBottomNavBarHeight] é uma folga de fim de lista, generosa: num
/// iPhone de 390×844 ele soma 139 com a área segura, e a cápsula mede 100.
/// Para lista tanto faz; aqui os 39 pontos empurrariam a doca para cima da
/// última linha de peças. Por isso a doca usa o topo medido da cápsula, o
/// mesmo em que os avisos do app atracam ([AppToastDock]), e fica com a folga
/// só enquanto não há medida.
class HubMosaicDockClearance extends StatefulWidget {
  const HubMosaicDockClearance({
    super.key,
    required this.builder,
    this.toastDock,
  });

  final Widget Function(BuildContext context, double clearance) builder;

  /// Testes podem passar o próprio; no app é o [AppToastDock.instance].
  final AppToastDock? toastDock;

  @override
  State<HubMosaicDockClearance> createState() => _HubMosaicDockClearanceState();
}

class _HubMosaicDockClearanceState extends State<HubMosaicDockClearance> {
  late final AppToastDock _dock = widget.toastDock ?? AppToastDock.instance;
  double? _measured;

  @override
  void initState() {
    super.initState();
    _measured = _dock.barTopFromBottom;
    _dock.addListener(_onMeasured);
  }

  @override
  void dispose() {
    _dock.removeListener(_onMeasured);
    super.dispose();
  }

  void _onMeasured() {
    // Com uma tela ou folha por cima a medida some, mas a barra continua onde
    // estava: vale a última, senão a doca pularia por baixo da folha.
    final next = _dock.barTopFromBottom;
    if (next == null || next == _measured) return;
    setState(() => _measured = next);
  }

  @override
  Widget build(BuildContext context) {
    final bar = nexaBottomNavBarHeight(context);
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    // Zero: a barra está na lateral (tablet) e não há cápsula embaixo.
    final clearance = bar == 0 ? safeBottom : _measured ?? bar + safeBottom;
    return widget.builder(context, clearance);
  }
}
