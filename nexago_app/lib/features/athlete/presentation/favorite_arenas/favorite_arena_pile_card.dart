import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import '../../domain/favorite_arenas/favorite_arena_card_view.dart';
import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import 'favorite_arena_card_metrics.dart';
import 'favorite_arena_card_surface.dart';
import 'favorite_arenas_style.dart';

/// Uma arena da pilha. É sempre o mesmo objeto: a [pose] leva cada texto da
/// faixa ao lugar dele no cartão aberto (a hora da etiqueta vira o número
/// grande, o nome cresce, o preço sobe).
class FavoriteArenaPileCard extends StatefulWidget {
  const FavoriteArenaPileCard({
    super.key,
    required this.view,
    required this.pose,
    required this.width,
    required this.strip,
    required this.isOpen,
    required this.showHandle,
    required this.cover,
    required this.onTap,
    required this.onRemove,
    required this.onOpenArena,
    required this.onReserve,
  });

  final FavoriteArenaCardView view;
  final FavoritePilePose pose;
  final double width;

  /// Altura à vista, fora do cartão seguinte: é o alvo do leitor de tela.
  final double strip;

  /// Aberto de vez (e não só no meio do caminho): os botões respondem.
  final bool isOpen;

  /// O puxador do topo; some com uma favorita só, que não recolhe.
  final bool showHandle;
  final Widget? cover;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final VoidCallback onOpenArena;
  final VoidCallback onReserve;

  @override
  State<FavoriteArenaPileCard> createState() => _FavoriteArenaPileCardState();
}

class _FavoriteArenaPileCardState extends State<FavoriteArenaPileCard> {
  FavoriteArenaCardMetrics? _metrics;
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  FavoriteArenaCardMetrics _measure(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final current = _metrics;
    if (current != null &&
        current.isFor(widget.view, scaler: scaler, width: widget.width)) {
      return current;
    }
    return _metrics = FavoriteArenaCardMetrics(
      widget.view,
      scaler: scaler,
      width: widget.width,
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final pose = widget.pose;
    final m = _measure(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final isDark = context.themeColors.isDark;
    final duration = still ? Duration.zero : AppMotion.fast;

    return AnimatedScale(
      scale: _pressed && !still ? 0.975 : 1,
      duration: duration,
      curve: AppMotion.curve,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.xlAll,
          boxShadow: [
            // Sobre o cartão de trás e no chão. No claro, mais leves.
            BoxShadow(
              color: AppColors.black.withValues(alpha: isDark ? 0.6 : 0.4),
              offset: const Offset(0, -6),
              blurRadius: 14,
              spreadRadius: -4,
            ),
            BoxShadow(
              color: AppColors.black.withValues(alpha: isDark ? 0.9 : 0.35),
              offset: const Offset(0, 20),
              blurRadius: 32,
              spreadRadius: -16,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadii.xlAll,
          child: Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: FavoriteArenaCardSurface(
                          arenaId: view.id,
                          cover: widget.cover,
                          muted: view.isFull,
                          pose: pose,
                          textExtent: m.closedTextEnd / widget.width,
                          headExtent: m.headExtent,
                          footExtent: m.footExtent,
                        ),
                      ),
                      Positioned.fill(
                        child: AnimatedOpacity(
                          opacity: _pressed ? 0.07 : 0,
                          duration: duration,
                          child: const ColoredBox(color: AppColors.white),
                        ),
                      ),
                      const Positioned.fill(
                        child: CustomPaint(painter: FavoriteArenaCardEdge()),
                      ),
                      ..._texts(view, pose, m),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: math.min(pose.height, widget.strip),
                child: _body(view),
              ),
              ..._openControls(view, pose, m),
            ],
          ),
        ),
      ),
    );
  }

  /// O toque no corpo: a faixa abre o cartão, o cartão aberto abre a arena.
  Widget _body(FavoriteArenaCardView view) => Semantics(
        key: Key('favorite-card-body-${view.id}'),
        container: true,
        button: true,
        // Aberto, o toque leva ao perfil; quem recolhe é o puxador.
        expanded: widget.isOpen ? null : false,
        label: view.semanticLabel(isOpen: widget.isOpen),
        onTap: widget.onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.onTap,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          child: const SizedBox.expand(),
        ),
      );

  List<Widget> _texts(
    FavoriteArenaCardView view,
    FavoritePilePose pose,
    FavoriteArenaCardMetrics m,
  ) {
    final o = pose.openness;
    final c = pose.compactness;
    double mix(double closed, double open) => closed + (open - closed) * o;

    final headTop = 20 - 13 * c;
    final nameScale =
        mix(FavoriteArenaCardMetrics.closedNameScale, m.nameScale);
    final nameWidth = mix(m.closedNameWidth, m.openNameWidth);
    // A segunda linha de um nome comprido só entra com o cartão quase aberto.
    final wraps = m.nameLines > 1 && o > 0.85;
    // Faixas do pé: os rótulos de baixo saem antes de serem cobertos.
    final footOpacity = (1 - 2 * c).clamp(0.0, 1.0);
    final tagOpacity = (1 - 2 * o).clamp(0.0, 1.0);
    final tagTop = 26 - 16 * c;

    return [
      Positioned(
        left: 20,
        top: headTop,
        width: nameWidth / nameScale,
        child: Transform.scale(
          scale: nameScale,
          alignment: Alignment.topLeft,
          child: Text(
            view.name,
            maxLines: wraps ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: FavoriteCardText.name,
          ),
        ),
      ),
      Positioned(
        left: 19,
        right: mix(widget.width - 19 - m.closedNameWidth, 20),
        top: headTop + mix(m.closedMetaOffset, m.openMetaOffset),
        child: _meta(view, m, o),
      ),
      if (view.sports.isNotEmpty && footOpacity > 0)
        Positioned(
          left: 20,
          width: mix(m.closedSportsWidth, m.openSportsWidth),
          bottom: mix(14, m.openSportsBottom),
          child: Opacity(
            opacity: footOpacity,
            child: Text(
              view.sports,
              maxLines: o > 0.85 ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: FavoriteCardText.sports,
            ),
          ),
        ),
      if (view.price.isNotEmpty && footOpacity > 0)
        Positioned(
          right: 20,
          bottom: mix(14, 88),
          child: Opacity(
            opacity: footOpacity,
            child: Transform.scale(
              scale:
                  mix(FavoriteArenaCardMetrics.closedPriceScale, m.priceScale),
              alignment: Alignment.bottomRight,
              child: Text(
                view.price,
                key: Key('favorite-card-price-${view.id}'),
                maxLines: 1,
                style: FavoriteCardText.price,
              ),
            ),
          ),
        ),
      if (view.time case final time?) ...[
        Positioned(
          right: 16,
          top: tagTop,
          width: m.tagWidth,
          height: m.tagHeight,
          child: Opacity(
            opacity: tagOpacity,
            child: _TagBox(
              edge: view.status == FavoriteArenaSlotStatus.exact
                  ? AppColors.win.withValues(alpha: 0.5)
                  : AppColors.white.withValues(alpha: 0.14),
            ),
          ),
        ),
        // A mesma hora da faixa desce e cresce até virar o número grande.
        Positioned(
          left: mix(
            widget.width - 16 - (m.tagWidth + m.closedTimeWidth) / 2,
            20 - 2 * m.timeScale,
          ),
          top: mix(
            tagTop + (m.tagHeight - m.closedTimeHeight) / 2,
            pose.height - 80 - m.openTimeHeight,
          ),
          child: Transform.scale(
            scale: mix(FavoriteArenaCardMetrics.closedTimeScale, m.timeScale),
            alignment: Alignment.topLeft,
            child: Text(
              time,
              key: Key('favorite-card-time-${view.id}'),
              maxLines: 1,
              textScaler: m.timeScaler,
              style: FavoriteCardText.time.copyWith(
                color: view.status == FavoriteArenaSlotStatus.exact
                    ? AppColors.win
                    : AppColors.white,
              ),
            ),
          ),
        ),
      ],
      if (view.isFull)
        Positioned(
          right: 16,
          top: tagTop,
          height: m.tagHeight,
          child: Opacity(
            opacity: tagOpacity,
            child: _TagBox(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text('Sem vaga', style: FavoriteCardText.tag),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _meta(
          FavoriteArenaCardView view, FavoriteArenaCardMetrics m, double o) =>
      Row(
        children: [
          const Icon(Icons.star_rounded, size: 16, color: AppColors.pending),
          const SizedBox(width: 4),
          Text(view.rating, style: FavoriteCardText.rating),
          // O número de avaliações entra empurrando o lugar para o lado.
          ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: o,
              child: Opacity(
                opacity: o,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(view.reviews, style: FavoriteCardText.meta),
                ),
              ),
            ),
          ),
          if (view.place.isNotEmpty)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  view.place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FavoriteCardText.meta,
                ),
              ),
            ),
        ],
      );

  /// O que só existe no cartão aberto. Fechado, sai da árvore: não recebe
  /// toque nem foco do leitor de tela.
  List<Widget> _openControls(
    FavoriteArenaCardView view,
    FavoritePilePose pose,
    FavoriteArenaCardMetrics m,
  ) {
    final opacity = (4 * pose.openness - 3).clamp(0.0, 1.0);
    if (opacity == 0) return const [];
    Widget fade(Widget child) => IgnorePointer(
          ignoring: !widget.isOpen,
          child: ExcludeSemantics(
            excluding: !widget.isOpen,
            child: Opacity(opacity: opacity, child: child),
          ),
        );

    return [
      if (widget.showHandle)
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.62 * opacity),
                  borderRadius: AppRadii.pillAll,
                ),
              ),
            ),
          ),
        ),
      Positioned(
        right: 14,
        top: 14,
        child: fade(
          PosterPressable(
            key: Key('favorite-card-remove-${view.id}'),
            semanticLabel: 'Remover ${view.name} das favoritas',
            onTap: widget.onRemove,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: FavoriteCardColors.glass,
                shape: BoxShape.circle,
                border: Border.all(color: FavoriteCardColors.glassEdge),
              ),
              child: const Icon(
                Icons.favorite_rounded,
                size: 24,
                color: FavoriteCardColors.heart,
              ),
            ),
          ),
        ),
      ),
      if (view.hasSlot && m.showsTimeHint)
        Positioned(
          left: m.timeHintLeft,
          bottom: 80 + (m.openTimeHeight - m.timeHintHeight) / 2,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: opacity,
                child: Text(
                  FavoriteArenaCardMetrics.timeHint,
                  style: FavoriteCardText.hint,
                ),
              ),
            ),
          ),
        ),
      if (view.fullLabel case final label?)
        Positioned(
          left: 20,
          width: m.fullLabelWidth,
          bottom: 88,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: opacity,
                child: Text(label, style: FavoriteCardText.full),
              ),
            ),
          ),
        ),
      Positioned(
        left: 16,
        right: 16,
        bottom: 16,
        height: 52,
        child: fade(_actions(view)),
      ),
    ];
  }

  Widget _actions(FavoriteArenaCardView view) {
    final open = Key('favorite-card-open-${view.id}');
    if (!view.hasSlot) {
      return _PillButton(
        key: open,
        label: 'Ver arena',
        semanticLabel: 'Ver arena ${view.name}',
        color: AppColors.onSurface,
        ink: AppColors.surfaceCard,
        trailing: Icons.arrow_forward_rounded,
        onTap: widget.onOpenArena,
      );
    }
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: _PillButton(
            key: open,
            label: 'Ver arena',
            semanticLabel: 'Ver arena ${view.name}',
            color: FavoriteCardColors.quietButton,
            ink: AppColors.onSurface,
            onTap: widget.onOpenArena,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: _PillButton(
            key: Key('favorite-card-reserve-${view.id}'),
            label: 'Reservar',
            semanticLabel: 'Reservar ${view.name} às ${view.time}',
            color: AppColors.brand,
            ink: AppColors.canvas,
            onTap: widget.onReserve,
          ),
        ),
      ],
    );
  }
}

class _TagBox extends StatelessWidget {
  const _TagBox({this.edge, this.child});

  final Color? edge;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: FavoriteCardColors.scrim.withValues(alpha: 0.74),
          borderRadius: AppRadii.mdAll,
          border: edge == null ? null : Border.all(color: edge!),
        ),
        child: child,
      );
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.color,
    required this.ink,
    required this.onTap,
    this.trailing,
  });

  final String label;
  final String semanticLabel;
  final Color color;
  final Color ink;
  final IconData? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: AppRadii.pillAll,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, maxLines: 1, style: FavoriteCardText.button(ink)),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailing, size: 20, color: ink),
                ],
              ],
            ),
          ),
        ),
      );
}
