import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_motion.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_tournaments_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

const double _padH = 12;
const double _arrowSize = 44;
const double _dotSize = 6;
const double _activeDotWidth = 16;
const double _dotGap = 4;

double _dotsWidth(int count) =>
    _activeDotWidth + (count - 1) * (_dotSize + _dotGap);

/// Bloco interno da peça de torneios: a faixa, ou o lugar dela enquanto a
/// lista carrega.
class HubMosaicTournamentsStripFrame extends StatelessWidget {
  const HubMosaicTournamentsStripFrame({super.key, this.child});

  static const double height = 80;

  /// Nulo = ainda carregando: o bloco vazio segura o desenho da peça.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final radius = BorderRadius.circular(HubMosaicMetrics.innerRadius);
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: palette.inner, borderRadius: radius),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: palette.hairline),
      ),
      child: child ?? const _StripPlaceholder(),
    );
  }
}

class _StripPlaceholder extends StatelessWidget {
  const _StripPlaceholder();

  @override
  Widget build(BuildContext context) {
    final color = HubMosaicPalette.of(context).hairline;
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _padH),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(96, 8),
          const SizedBox(height: 11),
          bar(180, 12),
          const SizedBox(height: 11),
          bar(136, 9),
        ],
      ),
    );
  }
}

/// Os torneios da prévia, um por vez: arrasto na horizontal ou setas. Tocar
/// abre o torneio à vista.
class HubMosaicTournamentsStrip extends StatefulWidget {
  const HubMosaicTournamentsStrip({
    super.key,
    required this.items,
    required this.onOpen,
  });

  final List<HubMosaicTournamentItem> items;
  final ValueChanged<HubMosaicTournamentItem> onOpen;

  @override
  State<HubMosaicTournamentsStrip> createState() =>
      _HubMosaicTournamentsStripState();
}

class _HubMosaicTournamentsStripState extends State<HubMosaicTournamentsStrip> {
  final PageController _controller = PageController();
  int _page = 0;

  /// A lista é ao vivo: se a ordem mudar, a faixa continua no torneio que
  /// estava à vista em vez de trocar de assunto sozinha.
  @override
  void didUpdateWidget(HubMosaicTournamentsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.isEmpty || widget.items.isEmpty) return;
    final currentId =
        oldWidget.items[math.min(_page, oldWidget.items.length - 1)].id;
    final moved = widget.items.indexWhere((item) => item.id == currentId);
    final next = moved >= 0 ? moved : math.min(_page, widget.items.length - 1);
    if (next == _page) return;
    _page = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _controller.jumpToPage(next);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (page < 0 || page >= widget.items.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
      return;
    }
    _controller.animateToPage(
      page,
      duration: AppMotion.base,
      curve: AppMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final hasPages = items.length > 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        // A rolagem da faixa é assunto dela: quem escuta a rolagem da aba
        // (título, doca) não pode confundir as duas.
        NotificationListener<ScrollNotification>(
          onNotification: (_) => true,
          child: PageView.builder(
            controller: _controller,
            itemCount: items.length,
            physics: hasPages
                ? const BouncingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (_, index) => _StripItem(
              key: ValueKey(items[index].id),
              item: items[index],
              dotsWidth: hasPages ? _dotsWidth(items.length) : 0,
              arrowsWidth: hasPages ? 2 * _arrowSize : 0,
              onTap: () => widget.onOpen(items[index]),
            ),
          ),
        ),
        if (hasPages) ...[
          Positioned(
            right: _padH,
            top: 14,
            child: IgnorePointer(
              child: _PageDots(count: items.length, current: _page),
            ),
          ),
          Positioned(
            right: _arrowSize,
            bottom: 0,
            child: _StripArrow(
              icon: Icons.chevron_left_rounded,
              onTap: _page > 0 ? () => _goTo(_page - 1) : null,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: _StripArrow(
              icon: Icons.chevron_right_rounded,
              onTap: _page < items.length - 1 ? () => _goTo(_page + 1) : null,
            ),
          ),
        ],
      ],
    );
  }
}

class _StripItem extends StatelessWidget {
  const _StripItem({
    super.key,
    required this.item,
    required this.dotsWidth,
    required this.arrowsWidth,
    required this.onTap,
  });

  final HubMosaicTournamentItem item;
  final double dotsWidth;
  final double arrowsWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _padH),
        // Centrado, sem recuo vertical fixo: a folga absorve o texto maior.
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(right: dotsWidth + 8),
              child: _line(
                item.eyebrow,
                AppTypography.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: item.isLive ? palette.live : palette.orange,
                  letterSpacing: 0.8,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 3),
            _line(
              item.name,
              AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.ink,
                letterSpacing: -0.35,
                height: 20 / 14,
              ),
            ),
            const SizedBox(height: 3),
            Padding(
              padding: EdgeInsets.only(right: math.max(0, arrowsWidth - 8)),
              child: _line(
                item.meta,
                AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: palette.inkMuted,
                  letterSpacing: -0.2,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String text, TextStyle style) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.base;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: _dotGap),
          AnimatedContainer(
            duration: duration,
            curve: AppMotion.curve,
            width: i == current ? _activeDotWidth : _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(
              color: i == current
                  ? palette.ink
                  : palette.ink.withValues(alpha: .3),
              borderRadius: BorderRadius.circular(_dotSize / 2),
            ),
          ),
        ],
      ],
    );
  }
}

class _StripArrow extends StatelessWidget {
  const _StripArrow({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;

  /// Nulo na ponta: a seta apaga, mas segue engolindo o toque (senão ele
  /// abriria o torneio por baixo).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? () {},
      child: SizedBox.square(
        dimension: _arrowSize,
        child: Icon(
          icon,
          size: 22,
          color: onTap == null ? palette.inkFaint : palette.ink,
        ),
      ),
    );
  }
}
