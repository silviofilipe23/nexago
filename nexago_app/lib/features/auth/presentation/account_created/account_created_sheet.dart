import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../tournaments/presentation/team_profile/widgets/team_profile_sheet_controller.dart';
import 'account_created_entrance.dart';
import 'account_created_metrics.dart';
import 'account_created_sheet_content.dart';
import 'account_created_sheet_surface.dart';

/// A folha de vidro, com os botões fixos no pé.
///
/// O gesto é o da folha do perfil da equipe: uma rolagem só, em que os
/// primeiros pontos levam a folha de um encaixe ao outro e o resto, quando o
/// conteúdo não cabe, rola por dentro dela.
class AccountCreatedSheet extends StatelessWidget {
  const AccountCreatedSheet({
    super.key,
    required this.controller,
    required this.metrics,
    required this.entrance,
    required this.address,
    required this.actions,
  });

  final TeamProfileSheetController controller;
  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;
  final String address;
  final Widget actions;

  /// Folga acima da folha aberta, para o elástico não cortar o conteúdo.
  static const double _lead = 64;

  /// Quanto o vidro continua por baixo da tela.
  static const double _surfaceBleed = 48;

  double get _overflow => metrics.expandedContent - metrics.expandedViewport;

  /// Alto da folha agora. Puxada além de um limite, ela vai junto do dedo; com
  /// conteúdo por rolar, para no alto.
  double _top() {
    final offset = controller.offset;
    final lift = _overflow > 0 ? controller.lift : offset;
    return metrics.collapsedTop - lift;
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([controller.scroll, entrance.clock]),
        builder: (context, _) {
          final top = _top();
          final hidden = metrics.size.height - metrics.collapsedTop + 28;
          return Transform.translate(
            offset: Offset(0, hidden * (1 - entrance.sheet)),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: top,
                  bottom: -_surfaceBleed,
                  child: const AccountCreatedSheetSurface(),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: metrics.expandedTop - _lead,
                  bottom: metrics.footerHeight,
                  child: ClipRect(
                    // Também tira do toque a área da foto acima da folha.
                    clipper: _BelowEdge(
                      top -
                          metrics.expandedTop +
                          _lead +
                          (controller.contentOffset > 0 && _overflow > 0
                              ? _grabHeight
                              : 0),
                    ),
                    child: _fade(_scroll()),
                  ),
                ),
                Positioned(
                  left: metrics.margins.left,
                  right: metrics.margins.right,
                  bottom: metrics.bottomInset - controller.pull,
                  child: _SheetDrag(controller: controller, child: actions),
                ),
              ],
            ),
          );
        },
      );

  static const double _grabHeight = 22;

  Widget _scroll() {
    final height =
        _overflow > 0 ? metrics.expandedContent : metrics.expandedViewport;
    return SingleChildScrollView(
      key: const Key('account-created-sheet'),
      controller: controller.scroll,
      physics: controller.physics,
      clipBehavior: Clip.none,
      child: Padding(
        padding: EdgeInsets.only(top: _lead + metrics.travel),
        child: SizedBox(
          height: height,
          child: AccountCreatedSheetContent(
            metrics: metrics,
            entrance: entrance,
            address: address,
            openness: metrics.travel > 0 ? controller.progress : 1,
            expanded: controller.isExpanded,
            onToggle: controller.toggle,
          ),
        ),
      ),
    );
  }

  /// Com conteúdo por baixo dos botões, ele some suave antes deles.
  Widget _fade(Widget child) {
    if (!metrics.clipsContent) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0x00000000), Color(0xFF000000)],
      ).createShader(
        Rect.fromLTWH(rect.left, rect.bottom - 20, rect.width, 20),
      ),
      child: child,
    );
  }
}

class _BelowEdge extends CustomClipper<Rect> {
  const _BelowEdge(this.top);

  final double top;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, top.clamp(0, size.height), size.width, size.height);

  @override
  bool shouldReclip(_BelowEdge oldClipper) => oldClipper.top != top;
}

/// O dedo que começa em cima dos botões também move a folha.
class _SheetDrag extends StatefulWidget {
  const _SheetDrag({required this.controller, required this.child});

  final TeamProfileSheetController controller;
  final Widget child;

  @override
  State<_SheetDrag> createState() => _SheetDragState();
}

class _SheetDragState extends State<_SheetDrag> {
  Drag? _drag;

  @override
  Widget build(BuildContext context) => GestureDetector(
        excludeFromSemantics: true,
        onVerticalDragStart: (details) {
          final scroll = widget.controller.scroll;
          if (!scroll.hasClients) return;
          _drag = scroll.position.drag(details, () => _drag = null);
        },
        onVerticalDragUpdate: (details) => _drag?.update(details),
        onVerticalDragEnd: (details) => _drag?.end(details),
        onVerticalDragCancel: () => _drag?.cancel(),
        child: widget.child,
      );
}
