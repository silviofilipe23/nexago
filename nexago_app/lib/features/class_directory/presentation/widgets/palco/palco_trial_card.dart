import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import 'palco_glyph.dart';
import 'palco_look.dart';

/// A aula experimental: valor, observação e o toque que abre o agendamento.
class PalcoTrialCard extends StatelessWidget {
  const PalcoTrialCard({super.key, required this.trial, required this.onTap});

  final DirectoryTrial trial;
  final VoidCallback onTap;

  static const String _fallbackNote = 'Escolha a turma e o dia para agendar.';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final title = directoryTrialLabel(trial);
    final note = trial.note.isEmpty ? _fallbackNote : trial.note;
    final radius = BorderRadius.circular(PalcoLook.cardRadius);
    Color win(double alpha) => AppColors.win.withValues(alpha: alpha);
    // No escuro deixa passar a folha; no claro tem corpo, como os outros.
    Color ground(double alpha) => colors.isDark
        ? win(alpha)
        : Color.alphaBlend(win(alpha), colors.surfaceCard);

    return SumulaPressable(
      label: '$title. $note',
      radius: PalcoLook.cardRadius,
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: JogarEdgeLight(
          radius: radius,
          top: win(colors.isDark ? 0.50 : 0.55),
          bottom: win(colors.isDark ? 0.16 : 0.45),
          reach: PalcoLook.cardRadius,
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: const Alignment(-0.35, -2.6),
              end: const Alignment(0.35, 2.6),
              colors: [ground(0.18), ground(0.07)],
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: PalcoMarked(
                  mark: const _Mark(),
                  child: _Texts(title: title, note: note),
                ),
              ),
              const SizedBox(width: 14),
              PalcoIcon(
                PalcoGlyph.chevron,
                size: 18,
                color: PalcoLook.quiet(colors),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.win,
          shape: BoxShape.circle,
        ),
        child: const PalcoIcon(
          PalcoGlyph.calendarCheck,
          size: 22,
          stroke: 2.1,
          color: PalcoLook.onWin,
        ),
      );
}

class _Texts extends StatelessWidget {
  const _Texts({required this.title, required this.note});

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: SumulaType.sora(
            15,
            line: 20,
            weight: FontWeight.w700,
            spacing: -0.3,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          note,
          style: SumulaType.sora(
            12,
            line: 17,
            color: PalcoLook.support(colors),
          ),
        ),
      ],
    );
  }
}
