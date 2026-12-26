import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_breakpoints.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../focus_bottom_clearance.dart';
import '../focus_primary_action.dart';
import '../focus_section.dart';
import 'focus_glyph.dart';

/// A barra inferior do Focus: o dock das seções e, flutuando sobre ele, a
/// pílula branca com a ação principal da seção corrente.
///
/// É própria do Focus, e não a `NexaBottomNavBar`: a pílula morde a borda do
/// dock, e isso exige que os dois sejam uma peça só.
class FocusDock extends StatefulWidget {
  const FocusDock({
    super.key,
    required this.sections,
    required this.current,
    required this.onSelect,
    required this.actions,
  });

  final List<FocusSection> sections;
  final FocusSection current;
  final ValueChanged<FocusSection> onSelect;
  final FocusPrimaryActionController actions;

  /// Em tablet a barra continua embaixo, na mesma coluna do conteúdo: 5 ícones
  /// espalhados numa tela de 1000 px viram cinco botões perdidos.
  static const double _maxWidth = NexaBreakpoints.readableContentWidth;

  /// Depois que a ação muda, a pílula nova espera isto para responder: ela
  /// nasce embaixo do dedo de quem tocou duas vezes na anterior.
  static const Duration _tapGuard = Duration(milliseconds: 400);

  @override
  State<FocusDock> createState() => _FocusDockState();
}

class _FocusDockState extends State<FocusDock> {
  Object? _look;
  Timer? _guard;

  @override
  void initState() {
    super.initState();
    widget.actions.addListener(_onActions);
    _look = _currentLook;
  }

  @override
  void didUpdateWidget(FocusDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actions != widget.actions) {
      oldWidget.actions.removeListener(_onActions);
      widget.actions.addListener(_onActions);
    }
    // Trocar de seção é um toque no dock, longe da pílula: não trava.
    _look = _currentLook;
  }

  @override
  void dispose() {
    widget.actions.removeListener(_onActions);
    _guard?.cancel();
    super.dispose();
  }

  Object? get _currentLook => widget.actions.actionOf(widget.current)?.look;

  void _onActions() {
    final look = _currentLook;
    if (look == _look) return;
    if (_look != null) {
      _guard?.cancel();
      _guard = Timer(FocusDock._tapGuard, () {});
    }
    _look = look;
  }

  void _press() {
    if (_guard?.isActive ?? false) return;
    // Lê do controlador na hora do toque: a pílula só redesenha quando muda de
    // cara, e a closure que ela guardou pode ser de uma partida atrás.
    widget.actions.actionOf(widget.current)?.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final FocusDock(:sections, :current, :onSelect, :actions) = widget;
    final safe = FocusDockMetrics.safeBottom(context);

    return ListenableBuilder(
      listenable: actions,
      builder: (context, dock) {
        final action = actions.actionOf(current);
        return SizedBox(
          height: action == null
              ? safe + FocusDockMetrics.dockHeight
              : safe +
                    FocusDockMetrics.pillBottom +
                    FocusDockMetrics.pillHeightEmphasized,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              dock!,
              Positioned(
                left: AppSpacing.screenH,
                right: AppSpacing.screenH,
                bottom: safe + FocusDockMetrics.pillBottom,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: FocusDock._maxWidth - 2 * AppSpacing.screenH,
                    ),
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppMotion.base,
                      switchInCurve: AppMotion.curve,
                      switchOutCurve: AppMotion.curve,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.94,
                            end: 1,
                          ).animate(animation),
                          child: _LeavingPillShield(
                            animation: animation,
                            child: child,
                          ),
                        ),
                      ),
                      child: action == null
                          ? const SizedBox.shrink()
                          : _ActionPill(
                              key: ValueKey((current, action.look)),
                              action: action,
                              onPressed: _press,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: ConstrainedBox(
        key: const Key('focus-dock-surface'),
        constraints: const BoxConstraints(maxWidth: FocusDock._maxWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.xl),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.canvas.withValues(alpha: 0.7),
                blurRadius: 32,
                offset: const Offset(0, -12),
              ),
            ],
          ),
          child: SizedBox(
            width: double.infinity,
            height: safe + FocusDockMetrics.dockHeight,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                safe,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Semantics(
                  container: true,
                  label: 'Seções do Focus',
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      for (final section in sections)
                        Expanded(
                          child: _DockItem(
                            section: section,
                            selected: section == current,
                            onTap: () => onSelect(section),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pílula que está saindo absorve o toque em vez de responder: some em
/// poucos quadros, e o toque nela era para a ação que já passou.
class _LeavingPillShield extends StatelessWidget {
  const _LeavingPillShield({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) => AbsorbPointer(
      absorbing: animation.status == AnimationStatus.reverse,
      child: child,
    ),
  );
}

/// O ícone de cada seção no dock.
FocusGlyph focusSectionGlyph(FocusSection section) => switch (section) {
  FocusSection.agora => FocusGlyph.clock,
  FocusSection.grupo => FocusGlyph.rows,
  FocusSection.chave => FocusGlyph.bracket,
  FocusSection.fases => FocusGlyph.phases,
  FocusSection.arena => FocusGlyph.pin,
  FocusSection.palpites => FocusGlyph.dice,
};

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final FocusSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.onSurface : AppColors.onSurfaceMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: section.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('focus-dock-${section.slug}'),
          onTap: onTap,
          borderRadius: AppRadii.lgAll,
          child: SizedBox(
            height: FocusDockMetrics.itemHeight,
            child: FittedBox(
              // Fonte grande do sistema: o rótulo encolhe junto com o ícone em
              // vez de estourar a coluna, que tem 60 px com 5 seções em 320.
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FocusGlyphIcon(
                    focusSectionGlyph(section),
                    color: color,
                    strokeWidth: selected ? 2.25 : 1.75,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    section.label,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({super.key, required this.action, required this.onPressed});

  final FocusPrimaryAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final big = action.emphasized;
    final height = big
        ? FocusDockMetrics.pillHeightEmphasized
        : FocusDockMetrics.pillHeight;

    return Semantics(
      button: true,
      label: action.semanticLabel ?? action.label,
      excludeSemantics: true,
      onTap: onPressed,
      child: DecoratedBox(
        // O anel é sombra sem desfoque: recorta a pílula do dock e do card que
        // passa por trás sem ocupar espaço no layout.
        decoration: const ShapeDecoration(
          shape: StadiumBorder(),
          shadows: [
            BoxShadow(
              color: AppColors.canvas,
              spreadRadius: FocusDockMetrics.pillRing,
            ),
          ],
        ),
        child: Material(
          color: AppColors.onSurface,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: action.buttonKey,
            onTap: onPressed,
            splashColor: AppColors.canvas.withValues(alpha: 0.10),
            highlightColor: AppColors.canvas.withValues(alpha: 0.06),
            child: SizedBox(
              height: height,
              width: big ? double.infinity : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FocusGlyphIcon(
                        action.icon,
                        color: AppColors.canvas,
                        size: 24,
                        strokeWidth: 2.25,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        action.label,
                        maxLines: 1,
                        style: AppTypography.soraRegular(
                          fontSize: big ? 19 : 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.canvas,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
