import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import 'class_ticket_button.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';

/// Antes da aula, no polegar: "Como chegar" e "Calendário". Na tela baixa, em
/// linha; nas outras, redondos com o nome embaixo.
class ClassTicketShortcuts extends StatelessWidget {
  const ClassTicketShortcuts({
    super.key,
    required this.onDirections,
    required this.onCalendar,
    required this.isCompact,
  });

  /// `null` = a aula não diz a arena (ou a data) e o atalho não aparece.
  final VoidCallback? onDirections;
  final VoidCallback? onCalendar;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final directions = onDirections;
    final calendar = onCalendar;
    final shortcuts = [
      if (directions != null)
        _Shortcut(
          key: const Key('class-ticket-directions'),
          label: 'Como chegar',
          glyph: ClassTicketGlyph.directions,
          onTap: directions,
          isCompact: isCompact,
        ),
      if (calendar != null)
        _Shortcut(
          key: const Key('class-ticket-calendar'),
          label: 'Calendário',
          glyph: ClassTicketGlyph.calendarAdd,
          onTap: calendar,
          isCompact: isCompact,
        ),
    ];
    return Padding(
      padding: isCompact
          ? const EdgeInsets.only(top: 12)
          : const EdgeInsets.symmetric(vertical: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: isCompact ? 12 : 28,
        runSpacing: 8,
        children: shortcuts,
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    super.key,
    required this.label,
    required this.glyph,
    required this.onTap,
    required this.isCompact,
  });

  final String label;
  final ClassTicketGlyph glyph;
  final VoidCallback onTap;
  final bool isCompact;

  static const double _minWidth = 96;
  static const double _disc = 58;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: ClassTicketText.sora(
        12.5,
        weight: FontWeight.w600,
        color: colors.onSurface,
        spacing: -0.2,
        line: 18,
      ),
    );
    final disc = ClassTicketDisc(
      size: isCompact ? ClassTicketLook.minTarget : _disc,
      child: ClassTicketIcon(
        glyph,
        size: isCompact ? 20 : 24,
        color: colors.onSurface,
      ),
    );
    return SumulaPressable(
      label: label,
      radius: ClassTicketLook.radius,
      onTap: onTap,
      child: isCompact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                disc,
                const SizedBox(width: 10),
                Flexible(child: text),
                const SizedBox(width: 12),
              ],
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(minWidth: _minWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [disc, const SizedBox(height: 6), text],
              ),
            ),
    );
  }
}

/// Depois da aula: as estrelas (só quando falta avaliar) e o story.
class ClassTicketAfterwards extends StatelessWidget {
  const ClassTicketAfterwards({
    super.key,
    required this.onReview,
    required this.onStory,
    required this.isCompact,
  });

  /// Recebe as estrelas tocadas; `null` = nada a avaliar.
  final ValueChanged<int?>? onReview;

  /// `null` = a aula não vira story.
  final VoidCallback? onStory;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final review = onReview;
    final story = onStory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: review == null ? 16 : 8),
        if (review != null) _ReviewRow(onReview: review),
        if (review != null && story != null)
          SizedBox(height: isCompact ? 4 : 6),
        if (story != null)
          ClassTicketButton(
            key: const Key('class-detail-story'),
            label: 'Compartilhar no story',
            fill: AppColors.brand,
            ink: ClassTicketLook.onTone,
            glyph: ClassTicketGlyph.story,
            glyphStroke: 2.2,
            height: isCompact ? 50 : 54,
            glow: true,
            onTap: story,
          ),
      ],
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.onReview});

  final ValueChanged<int?> onReview;

  static const int _stars = 5;
  static const double _starSize = 28;
  static const double _height = 48;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: SumulaPressable(
          label: 'Avaliar aula: Aula, Professor e Local',
          radius: ClassTicketLook.controlRadius,
          onTap: () => onReview(null),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _height),
            child: _label(context.themeColors),
          ),
        ),
      ),
      for (var n = 1; n <= _stars; n++)
        SumulaPressable(
          key: Key('class-ticket-star-$n'),
          label: '$n estrela${n == 1 ? '' : 's'}',
          onTap: () => onReview(n),
          child: SizedBox(
            width: ClassTicketLook.minTarget,
            height: _height,
            child: Center(child: _star(context.themeColors)),
          ),
        ),
    ],
  );

  Widget _star(AppThemeColors colors) => ClassTicketIcon(
    ClassTicketGlyph.star,
    size: _starSize,
    color: colors.pending,
    stroke: 1.7,
    fill: colors.pending.withValues(alpha: 0.14),
  );

  Widget _label(AppThemeColors colors) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Avaliar aula',
          style: ClassTicketText.sora(
            14,
            color: colors.onSurface,
            spacing: -0.3,
            line: 20,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Aula, Professor e Local',
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: ClassTicketLook.quiet(colors),
              line: 16,
            ),
          ),
        ),
      ],
    ),
  );
}
