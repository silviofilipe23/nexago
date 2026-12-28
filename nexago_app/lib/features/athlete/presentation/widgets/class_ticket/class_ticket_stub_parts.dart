import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../class_directory/presentation/widgets/palco/palco_look.dart';
import '../../../domain/agenda/class_story.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';

enum ClassTicketMark { positive, negative }

/// O disco de estado do canhoto: "✓" da presença, "✕" da aula cancelada.
class ClassTicketMarkDisc extends StatelessWidget {
  const ClassTicketMarkDisc(this.mark, {super.key});

  final ClassTicketMark mark;

  static const double _size = 44;

  @override
  Widget build(BuildContext context) {
    final isPositive = mark == ClassTicketMark.positive;
    final colors = context.themeColors;
    final canceled = colors.isDark ? const Color(0xFFFF7A7E) : colors.live;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isPositive ? AppColors.win : canceled.withValues(alpha: 0.16),
      ),
      child: ClassTicketIcon(
        isPositive ? ClassTicketGlyph.check : ClassTicketGlyph.close,
        size: 22,
        color: isPositive ? ClassTicketLook.onWin : canceled,
        stroke: 2.8,
      ),
    );
  }
}

/// Uma frase forte e, embaixo, o que ela implica.
class ClassTicketStatusLine extends StatelessWidget {
  const ClassTicketStatusLine({
    super.key,
    required this.title,
    this.note,
    this.noteColor,
    this.mark,
  });

  final String title;
  final String? note;

  /// `null` = o tom de apoio.
  final Color? noteColor;
  final ClassTicketMark? mark;

  static const double _minHeight = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final detail = note;
    final disc = mark;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Row(
        children: [
          if (disc != null) ...[
            const SizedBox(width: 4),
            ClassTicketMarkDisc(disc),
            const SizedBox(width: 12),
          ] else
            const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: ClassTicketText.sora(
                    17,
                    weight: FontWeight.w800,
                    color: colors.onSurface,
                    spacing: -0.5,
                    line: 24,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail,
                    style: ClassTicketText.sora(
                      12.5,
                      weight: noteColor == null
                          ? FontWeight.w500
                          : FontWeight.w600,
                      color: noteColor ?? ClassTicketLook.support(colors),
                      line: 18,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Não vai? Avise até 17:00 e ganhe 1 crédito de reposição".
class ClassTicketHintText extends StatelessWidget {
  const ClassTicketHintText(this.hint, {super.key, this.isCentered = false});

  final ClassTicketHint hint;

  /// Centralizado, a segunda parte vai para a linha de baixo.
  final bool isCentered;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final strong = hint.strong;
    return Text.rich(
      TextSpan(
        text: hint.lead,
        children: [
          if (strong != null)
            TextSpan(
              text:
                  '${isCentered
                      ? '\n'
                      : hint.isCredit
                      ? ' '
                      : '. '}$strong',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: hint.isCredit
                    ? ClassTicketLook.credit(colors)
                    : colors.pending,
              ),
            ),
        ],
      ),
      textAlign: isCentered ? TextAlign.center : TextAlign.start,
      style: ClassTicketText.sora(
        12,
        weight: FontWeight.w500,
        color: ClassTicketLook.support(colors),
        spacing: -0.1,
        line: 17,
      ),
    );
  }
}

/// Os números do treino: duração, ordem no mês e sequência de semanas.
class ClassTicketNumbers extends StatelessWidget {
  const ClassTicketNumbers({super.key, required this.stats});

  final ClassStoryStats stats;

  static const double _gap = 14;

  List<({int flex, String value, String unit, bool small, String label})>
  _cells() {
    final minutes = stats.minutes;
    return [
      if (minutes != null)
        (
          flex: 20,
          value: '$minutes',
          unit: '′',
          small: false,
          label: 'Duração',
        ),
      (
        flex: 25,
        value: '${stats.monthOrdinal}',
        unit: 'º',
        small: false,
        label: 'Treino do mês',
      ),
      (
        flex: 22,
        value: '${stats.weekStreak}',
        unit: ' sem.',
        small: true,
        label: 'Sequência',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final cells = _cells();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Row(
        children: [
          for (final (i, cell) in cells.indexed) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 60,
                margin: const EdgeInsets.only(right: _gap),
                color: PalcoLook.divider(colors),
              )
            else
              const SizedBox(width: 4),
            Expanded(
              flex: cell.flex,
              child: _Number(
                value: cell.value,
                unit: cell.unit,
                hasSmallUnit: cell.small,
                label: cell.label,
                color: i == cells.length - 1
                    ? ClassTicketLook.accent(colors)
                    : colors.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({
    required this.value,
    required this.unit,
    required this.hasSmallUnit,
    required this.label,
    required this.color,
  });

  final String value;
  final String unit;
  final bool hasSmallUnit;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fit(
          Text.rich(
            TextSpan(
              text: value,
              children: [
                TextSpan(
                  text: unit,
                  style: TextStyle(
                    fontSize: ClassTicketText.size(hasSmallUnit ? 17 : 27),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            style: ClassTicketText.sora(
              34,
              weight: FontWeight.w800,
              color: color,
              spacing: -1.6,
              line: 42,
            ),
          ),
        ),
        const SizedBox(height: 2),
        _fit(
          Text(
            label,
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: ClassTicketLook.support(context.themeColors),
              spacing: -0.1,
              line: 18,
            ),
          ),
        ),
      ],
    ),
  );

  /// Uma linha só, que encolhe antes de cortar.
  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}
