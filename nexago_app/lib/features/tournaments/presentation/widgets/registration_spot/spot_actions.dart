import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../friendly_match/presentation/widgets/hub_ticket/ticket_balanced_text.dart';
import 'spot_action_mark.dart';
import 'spot_atoms.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_text.dart';

/// Em que pé está uma saída da tela.
enum SpotActionPhase { ready, busy, locked, failed }

/// Uma saída: o que ela faz e em que pé está.
@immutable
class SpotAction {
  const SpotAction({
    required this.label,
    required this.hint,
    required this.busyHint,
    required this.phase,
    required this.onTap,
    this.error,
  });

  final String label;

  /// O que acontece depois do toque.
  final String hint;
  final String busyHint;
  final SpotActionPhase phase;
  final VoidCallback onTap;

  /// O que deu errado; mora no próprio botão, e tocar de novo tenta de novo.
  final String? error;

  bool get isBusy => phase == SpotActionPhase.busy;
  bool get isFailed => phase == SpotActionPhase.failed;
  bool get isEnabled =>
      phase == SpotActionPhase.ready || phase == SpotActionPhase.failed;

  /// A segunda linha do botão.
  String get note => switch (phase) {
    SpotActionPhase.busy => busyHint,
    SpotActionPhase.failed => error ?? hint,
    SpotActionPhase.ready || SpotActionPhase.locked => hint,
  };
}

/// As saídas, fixas no pé da tela: a principal e, na dupla, guardar a vaga.
class SpotActions extends StatelessWidget {
  const SpotActions({
    super.key,
    required this.main,
    required this.size,
    required this.hold,
    required this.onHoldPeek,
  });

  final SpotAction main;

  /// Lugares da vaga, para a miniatura do botão.
  final int size;

  /// `null` quando não dá para guardar a vaga sem parceiro.
  final SpotAction? hold;

  /// O dedo encostou em "Guardar" (e soltou).
  final ValueChanged<bool> onHoldPeek;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final hold = this.hold;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        _MainButton(action: main, size: size),
        if (hold != null)
          Listener(
            onPointerDown: hold.isEnabled ? (_) => onHoldPeek(true) : null,
            onPointerUp: (_) => onHoldPeek(false),
            onPointerCancel: (_) => onHoldPeek(false),
            child: _HoldButton(action: hold),
          ),
      ],
    );
  }
}

class _MainButton extends StatelessWidget {
  const _MainButton({required this.action, required this.size});

  final SpotAction action;
  final int size;

  static const List<Color> _fill = [Color(0xFFFF7E36), AppColors.brand];

  /// O botão que não foi tocado, enquanto o outro trabalha.
  static const double _waiting = 0.5;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Opacity(
      opacity: action.phase == SpotActionPhase.locked ? _waiting : 1,
      child: _ActionShell(
        key: const Key('spot-main-action'),
        action: action,
        edge: palette.edge(
          SpotLook.actionRadius,
          top: AppColors.white.withValues(alpha: 0.45),
          bottom: AppColors.white.withValues(alpha: 0),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(SpotLook.actionRadius),
          gradient: SpotPalette.down(_fill, stops: const [0, 0.6]),
          boxShadow: [
            BoxShadow(
              color: AppColors.brand.withValues(
                alpha: palette.isDark ? 0.75 : 0.45,
              ),
              offset: const Offset(0, 12),
              blurRadius: 26,
              spreadRadius: -10,
            ),
          ],
        ),
        mark: SpotSeatsMark(size: size, color: SpotLook.ink),
        ink: SpotLook.ink,
        noteInk: SpotLook.ink,
        titlePx: 16,
        titleWeight: FontWeight.w800,
        noteWeight: action.isFailed ? FontWeight.w700 : FontWeight.w600,
        trailing: SpotIcon(
          action.isFailed ? SpotGlyph.alert : SpotGlyph.forward,
          size: 22,
          color: SpotLook.ink,
          stroke: 2.5,
        ),
      ),
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({required this.action});

  final SpotAction action;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final edge = action.isFailed
        ? palette.error.withValues(alpha: 0.7)
        : palette.glassEdge;
    return _ActionShell(
      key: const Key('spot-hold-action'),
      action: action,
      edge: palette.edge(
        SpotLook.actionRadius,
        top: action.isFailed ? edge : palette.plateEdge,
        bottom: edge,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SpotLook.actionRadius),
        gradient: SpotPalette.down(palette.glass),
      ),
      mark: SpotHeldMark(seat: palette.text, held: palette.pending),
      ink: palette.text,
      noteInk: action.isFailed ? palette.error : palette.support,
      titlePx: 14,
      titleWeight: FontWeight.w700,
      noteWeight: FontWeight.w500,
      trailing: null,
    );
  }
}

/// O corpo comum das saídas: miniatura, rótulo, o que vem depois e a ponta.
class _ActionShell extends StatelessWidget {
  const _ActionShell({
    super.key,
    required this.action,
    required this.edge,
    required this.decoration,
    required this.mark,
    required this.ink,
    required this.noteInk,
    required this.titlePx,
    required this.titleWeight,
    required this.noteWeight,
    required this.trailing,
  });

  final SpotAction action;
  final CustomPainter edge;
  final BoxDecoration decoration;
  final Widget mark;
  final Color ink;
  final Color noteInk;
  final double titlePx;
  final FontWeight titleWeight;
  final FontWeight noteWeight;
  final Widget? trailing;

  static const double _minHeight = 60;
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(16, 8, 18, 8);
  static const double _spinner = 20;

  /// Larguras do botão, por ponto de fonte, abaixo das quais as peças se
  /// juntam e a miniatura dá lugar ao texto.
  static const double _snug = 350;
  static const double _tight = 320;

  @override
  Widget build(BuildContext context) {
    final trailing = action.isBusy
        ? SpotSpinner(size: _spinner, stroke: 3, color: ink, sweep: 0.62)
        : this.trailing;
    return Semantics(
      liveRegion: action.isFailed || action.isBusy,
      child: SpotPressable(
        label: '${action.label}. ${action.note}',
        radius: SpotLook.actionRadius,
        onTap: action.isEnabled ? action.onTap : null,
        child: CustomPaint(
          foregroundPainter: edge,
          child: Container(
            constraints: const BoxConstraints(minHeight: _minHeight),
            padding: _padding,
            decoration: decoration,
            child: LayoutBuilder(
              builder: (context, box) {
                final room =
                    (box.maxWidth + _padding.horizontal) /
                    SpotLook.systemScale(context);
                return Row(
                  spacing: room < _snug ? 10 : 14,
                  children: [
                    if (room >= _tight) mark,
                    Expanded(child: _texts()),
                    ?trailing,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      TicketBalancedText(
        action.label,
        style: SpotText.sora(
          titlePx,
          weight: titleWeight,
          color: ink,
          spacing: -0.45,
          line: titlePx + 5,
        ),
      ),
      TicketBalancedText(
        action.note,
        style: SpotText.sora(
          12,
          weight: noteWeight,
          color: noteInk,
          spacing: -0.2,
          line: 16,
        ),
      ),
    ],
  );
}
