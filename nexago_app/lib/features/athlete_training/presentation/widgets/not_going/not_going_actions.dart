import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/not_going_note.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';
import 'not_going_motion.dart';

/// As saídas da folha, no pé: uma, ou duas lado a lado.
class NotGoingActions extends StatelessWidget {
  const NotGoingActions({
    super.key,
    required this.actions,
    required this.sending,
    required this.onAction,
  });

  final List<NotGoingAction> actions;

  /// A resposta a caminho; com ela, tudo trava.
  final NotGoingActionKind? sending;
  final ValueChanged<NotGoingActionKind> onAction;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final isStacked = ClassTicketLook.isLargeText(context);
    if (actions.length == 1 || isStacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [for (final action in actions) _button(action)],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          for (final action in actions)
            Expanded(flex: _share(action.kind), child: _button(action)),
        ],
      ),
    );
  }

  /// As larguras do desenho.
  static int _share(NotGoingActionKind kind) => switch (kind) {
    NotGoingActionKind.notify => 152,
    NotGoingActionKind.notifyAndMakeup => 198,
    NotGoingActionKind.close => 124,
    NotGoingActionKind.pickMakeup => 226,
  };

  Widget _button(NotGoingAction action) => _ActionButton(
    key: _keyOf(action.kind),
    action: action,
    skin: _skinOf(action.kind),
    isBusy: sending == action.kind,
    onTap: sending == null ? () => onAction(action.kind) : null,
  );

  _Skin _skinOf(NotGoingActionKind kind) => switch (kind) {
    NotGoingActionKind.notifyAndMakeup => _Skin.brand,
    NotGoingActionKind.pickMakeup => _Skin.credit,
    NotGoingActionKind.close => _Skin.glass,
    NotGoingActionKind.notify =>
      actions.length == 1 ? _Skin.brand : _Skin.glass,
  };

  static Key _keyOf(NotGoingActionKind kind) => switch (kind) {
    NotGoingActionKind.notify => const Key('training-not-going-notify'),
    NotGoingActionKind.notifyAndMakeup => const Key(
      'training-not-going-makeup',
    ),
    NotGoingActionKind.close => const Key('training-not-going-done'),
    NotGoingActionKind.pickMakeup => const Key(
      'training-not-going-pick-makeup',
    ),
  };
}

enum _Skin { brand, credit, glass }

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.action,
    required this.skin,
    required this.isBusy,
    required this.onTap,
  });

  final NotGoingAction action;
  final _Skin skin;
  final bool isBusy;

  /// `null` enquanto uma resposta está a caminho.
  final VoidCallback? onTap;

  static const double _height = 64;
  static const double _waiting = 0.45;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = skin == _Skin.glass ? colors.onSurface : NotGoingLook.ink;
    final face = _surface(
      colors,
      isBusy ? _busy(ink) : _labels(ink, _hintInk(colors)),
    );
    final hint = action.hint;
    final label = hint == null ? action.label : '${action.label}. $hint';
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        button: true,
        enabled: false,
        label: isBusy ? action.busyLabel : label,
        excludeSemantics: true,
        child: Opacity(opacity: isBusy ? 1 : _waiting, child: face),
      );
    }
    return SumulaPressable(
      label: label,
      radius: NotGoingLook.actionRadius,
      onTap: tap,
      child: face,
    );
  }

  Color _hintInk(AppThemeColors colors) => switch (skin) {
    _Skin.brand => const Color(0xFF2E1000),
    _Skin.credit => const Color(0xFF0B2036),
    _Skin.glass => NotGoingLook.support(colors),
  };

  Widget _labels(Color ink, Color hintInk) {
    final hint = action.hint;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _fit(
          action.label,
          ClassTicketText.sora(16, color: ink, spacing: -0.5, line: 22),
        ),
        if (hint != null)
          _fit(
            hint,
            ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: hintInk,
              spacing: -0.2,
              line: 17,
            ),
          ),
      ],
    );
  }

  static Widget _fit(String text, TextStyle style) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: style),
  );

  Widget _busy(Color ink) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SizedBox.square(
        dimension: 17,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: ink,
          strokeCap: StrokeCap.round,
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: _fit(
          action.busyLabel,
          ClassTicketText.sora(15.5, color: ink, spacing: -0.4),
        ),
      ),
    ],
  );

  Widget _surface(AppThemeColors colors, Widget child) => CustomPaint(
    foregroundPainter: skin == _Skin.glass
        ? NotGoingLook.edge(colors, radius: NotGoingLook.actionRadius)
        : NotGoingLook.solidEdge(NotGoingLook.actionRadius),
    child: Container(
      constraints: const BoxConstraints(minHeight: _height),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NotGoingLook.actionRadius),
        gradient: NotGoingLook.down(_fill(colors)),
        boxShadow: _glow(colors),
      ),
      child: child,
    ),
  );

  List<Color> _fill(AppThemeColors colors) => switch (skin) {
    _Skin.brand => NotGoingLook.brand,
    _Skin.credit => NotGoingLook.credit,
    _Skin.glass => NotGoingLook.glass(colors),
  };

  /// A luz da ação principal.
  List<BoxShadow>? _glow(AppThemeColors colors) {
    final tone = switch (skin) {
      _Skin.brand => AppColors.brand,
      _Skin.credit => AppColors.invite,
      _Skin.glass => null,
    };
    if (tone == null) return null;
    return [
      BoxShadow(
        color: tone.withValues(alpha: 0.55),
        offset: const Offset(0, 10),
        blurRadius: 24,
        spreadRadius: -8,
      ),
    ];
  }
}

/// O erro do envio, logo acima das ações; some ao tentar de novo.
class NotGoingErrorLine extends StatelessWidget {
  const NotGoingErrorLine(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = NotGoingLook.error(context.themeColors);
    return NotGoingEntrance.rise(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, NotGoingLook.gap, 4, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              NotGoingIcon(NotGoingGlyph.alert, size: 16, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  message,
                  style: ClassTicketText.sora(
                    12.5,
                    weight: FontWeight.w600,
                    color: color,
                    spacing: -0.2,
                    line: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
