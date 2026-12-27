import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'hub_glass.dart';
import 'hub_metrics.dart';
import 'hub_motion.dart';
import 'hub_next_pill.dart';
import 'hub_palette.dart';
import 'hub_scroll.dart';
import 'hub_segmented.dart';
import 'hub_text.dart';

/// Cabeçalho por cima das listas: voltar, "N esperam você", o título que
/// condensa para o lado do voltar e o controle dos grupos.
class HubHeader extends StatelessWidget {
  const HubHeader({
    super.key,
    required this.scroll,
    required this.tabs,
    required this.pendingCount,
    required this.onBack,
    required this.onNext,
    required this.onSelect,
  });

  final HubScroll scroll;
  final List<HubTab> tabs;

  /// Itens que esperam quem olha; zero esconde a pílula.
  final int pendingCount;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final ValueChanged<InviteHubGroup> onSelect;

  static const _titleText = 'Convites';

  /// Entre o título condensado e a pílula.
  static const double _clearance = 8;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final crowded = _crowded(context, box.maxWidth);
          return BackdropGroup(
            child: HubScrollBuilder(
              scroll: scroll,
              builder: (context, collapse, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: HubMetrics.side,
                    top: HubMetrics.barTop,
                    child: _BackButton(onTap: onBack),
                  ),
                  _title(context, collapse),
                  Positioned(
                    right: HubMetrics.side,
                    top: HubMetrics.barTop,
                    child: _pill(context, crowded ? collapse : 0),
                  ),
                  Positioned(
                    left: HubMetrics.side,
                    right: HubMetrics.side,
                    top: HubMetrics.tabsTop - collapse * HubMetrics.collapse,
                    child: HubSegmented(
                      scroll: scroll,
                      tabs: tabs,
                      onSelect: onSelect,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _title(BuildContext context, double collapse) {
    final shift = math.min(1, collapse * HubMetrics.titleShiftRate);
    return Positioned(
      left: HubMetrics.titleLeft,
      top: HubMetrics.titleTop,
      child: IgnorePointer(
        child: Transform.translate(
          offset: Offset(
            shift * HubMetrics.titleShift,
            collapse * -HubMetrics.titleRise,
          ),
          child: Transform.scale(
            scale: 1 - collapse * HubMetrics.titleShrink,
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: Text(
                _titleText,
                key: const Key('hub-title'),
                maxLines: 1,
                softWrap: false,
                style: _titleStyle(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, double tuck) => AnimatedSwitcher(
        duration: HubMotion.of(context, HubMotion.press),
        child: pendingCount == 0
            ? const SizedBox.shrink()
            : HubNextPill(count: pendingCount, tuck: tuck, onTap: onNext),
      );

  /// A linha tem sempre a mesma altura, qualquer que seja a fonte do
  /// sistema: é ela que alinha o título condensado ao voltar.
  TextStyle _titleStyle(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(HubMetrics.titleSize);
    return hubSora(
      HubMetrics.titleSize,
      FontWeight.w800,
      context.themeColors.hubInk,
      spacing: -1.5,
      line: HubMetrics.titleHeight * HubMetrics.titleSize / scaled,
    );
  }

  /// Condensado, o título encostaria na pílula (tela estreita, fonte
  /// grande): aí ela se recolhe na bola conforme o título chega.
  bool _crowded(BuildContext context, double width) {
    if (pendingCount == 0) return false;
    final title = hubTextWidth(context, _titleText, _titleStyle(context)) *
        (1 - HubMetrics.titleShrink);
    final titleRight = HubMetrics.titleLeft + HubMetrics.titleShift + title;
    final pillLeft =
        width - HubMetrics.side - HubNextPill.widthOf(context, pendingCount);
    return titleRight + _clearance > pillLeft;
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  static const double _iconSize = 30;

  @override
  Widget build(BuildContext context) => Semantics(
        key: const Key('hub-back'),
        container: true,
        button: true,
        label: 'Voltar',
        onTap: onTap,
        excludeSemantics: true,
        child: HubPressable(
          onTap: onTap,
          child: SizedBox.square(
            dimension: HubMetrics.control,
            child: Icon(
              Icons.chevron_left_rounded,
              size: _iconSize,
              color: context.themeColors.hubInk,
            ),
          ),
        ),
      );
}
