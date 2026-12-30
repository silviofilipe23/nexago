import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/makeup_stack.dart';
import '../not_going/not_going_glyph.dart';
import '../not_going/not_going_look.dart';
import '../not_going/not_going_motion.dart';
import 'makeup_look.dart';

enum _Skin { brand, queue, glass, solid }

/// O botão da tela, no polegar: diz o que acontece e com qual aula.
class MakeupButton extends StatelessWidget {
  const MakeupButton({
    super.key,
    required this.action,
    required this.onTap,
    this.isBusy = false,
    this.isSolid = false,
  });

  final MakeupAction action;
  final VoidCallback onTap;

  /// A resposta a caminho; com ela, o botão trava.
  final bool isBusy;

  /// Cheio, na cor do texto: a saída da reposição marcada.
  final bool isSolid;

  static const double _height = 64;

  _Skin get _skin => switch (action.kind) {
    MakeupActionKind.book => _Skin.brand,
    MakeupActionKind.joinQueue => _Skin.queue,
    _ => isSolid ? _Skin.solid : _Skin.glass,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = switch (_skin) {
      _Skin.brand => MakeupLook.ink,
      _Skin.queue => colors.pending,
      _Skin.glass => colors.onSurface,
      _Skin.solid => colors.canvas,
    };
    final hint = action.hint;
    final face = _surface(
      colors,
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isBusy) ...[
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: ink,
                strokeCap: StrokeCap.round,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(child: _labels(colors, ink)),
        ],
      ),
    );
    if (isBusy) {
      return Semantics(
        button: true,
        enabled: false,
        liveRegion: true,
        label: action.busyLabel,
        excludeSemantics: true,
        child: face,
      );
    }
    return SumulaPressable(
      label: hint == null ? action.label : '${action.label}. $hint',
      radius: MakeupLook.radius,
      onTap: onTap,
      child: face,
    );
  }

  Widget _labels(AppThemeColors colors, Color ink) {
    final hint = action.hint;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            isBusy ? action.busyLabel : action.label,
            style: ClassTicketText.sora(
              17,
              color: ink,
              spacing: -0.34,
              line: 22,
            ),
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w600,
              color: switch (_skin) {
                _Skin.brand => MakeupLook.ink,
                _Skin.queue => colors.onSurface,
                _ => NotGoingLook.support(colors),
              },
              line: 16,
            ),
          ),
        ],
      ],
    );
  }

  Widget _surface(AppThemeColors colors, Widget child) => CustomPaint(
    foregroundPainter: switch (_skin) {
      _Skin.brand => NotGoingLook.solidEdge(MakeupLook.radius),
      _Skin.glass => NotGoingLook.edge(colors, radius: MakeupLook.radius),
      _ => null,
    },
    child: Container(
      constraints: const BoxConstraints(minHeight: _height),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MakeupLook.radius),
        gradient: switch (_skin) {
          _Skin.brand => MakeupLook.down(NotGoingLook.brand),
          _Skin.glass => MakeupLook.down(NotGoingLook.glass(colors)),
          _ => null,
        },
        color: switch (_skin) {
          _Skin.queue => MakeupLook.queueFill(colors),
          _Skin.solid => colors.onSurface,
          _ => null,
        },
        border: _skin == _Skin.queue
            ? Border.all(width: 2, color: colors.pending)
            : null,
        boxShadow: _skin == _Skin.brand
            ? [
                BoxShadow(
                  color: AppColors.brand.withValues(alpha: 0.28),
                  offset: const Offset(0, 10),
                  blurRadius: 26,
                ),
              ]
            : null,
      ),
      child: child,
    ),
  );
}

/// O que deu errado, colado no botão.
class MakeupErrorBand extends StatelessWidget {
  const MakeupErrorBand(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = NotGoingLook.error(colors);
    return NotGoingEntrance.rise(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          key: const Key('training-makeup-error'),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MakeupLook.dateRadius),
            border: Border.all(color: AppColors.live.withValues(alpha: 0.5)),
            color: Color.alphaBlend(
              AppColors.live.withValues(alpha: 0.12),
              colors.surfaceCard,
            ),
          ),
          child: Row(
            children: [
              NotGoingIcon(NotGoingGlyph.alert, size: 18, color: ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: ClassTicketText.sora(
                    13,
                    weight: FontWeight.w600,
                    color: ink,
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
