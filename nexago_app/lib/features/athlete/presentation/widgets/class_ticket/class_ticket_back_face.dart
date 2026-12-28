import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../class_directory/presentation/widgets/palco/palco_look.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_button.dart';
import 'class_ticket_feedback.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';
import 'class_ticket_plan.dart';
import 'class_ticket_shape.dart';

/// O verso: a prévia do plano ou o feedback da aula e, abaixo do picote, o
/// caminho para a tela inteira. O que não cabe rola por dentro.
class ClassTicketBackFace extends StatelessWidget {
  const ClassTicketBackFace({
    super.key,
    required this.ticket,
    required this.back,
    required this.stubHeight,
    required this.onFlip,
    required this.onOpen,
  });

  final ClassTicket ticket;
  final ClassTicketBack back;
  final double stubHeight;
  final VoidCallback onFlip;

  /// Abre o plano (ou o feedback) inteiro; `null` onde não há como navegar.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClassTicketBody(
            fold: ClassTicketFold.left,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: ClassTicketLook.back(colors),
                ),
              ),
              child: CustomPaint(
                painter: const _GlowPainter(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(back: back, onFlip: onFlip),
                    Expanded(child: _content()),
                  ],
                ),
              ),
            ),
          ),
        ),
        _Foot(
          ticket: ticket,
          back: back,
          height: stubHeight,
          onFlip: onFlip,
          onOpen: onOpen,
        ),
      ],
    );
  }

  Widget _content() => SingleChildScrollView(
    primary: false,
    physics: const ClampingScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(
      ClassTicketLook.backInset,
      14,
      ClassTicketLook.backInset,
      12,
    ),
    child: back.showsFeedback
        ? ClassTicketFeedback(back: back, teacherName: ticket.entry.teacherName)
        : ClassTicketPlan(view: back.view),
  );
}

/// O laranja que entra pelo canto do alto.
class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  static const double _width = 320;
  static const double _height = 220;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..clipRect(Offset.zero & size)
    ..translate(size.width, 0)
    ..scale(1, _height / _width)
    ..drawCircle(
      Offset.zero,
      _width,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.brand.withValues(alpha: 0.13),
            AppColors.brand.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: _width)),
    )
    ..restore();

  @override
  bool shouldRepaint(_GlowPainter old) => false;
}

class _Header extends StatelessWidget {
  const _Header({required this.back, required this.onFlip});

  final ClassTicketBack back;
  final VoidCallback onFlip;

  static const double _height = 48;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: PalcoLook.maxFixedTextScale,
      child: Container(
        height: _height,
        padding: const EdgeInsets.only(right: ClassTicketLook.textInset),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: PalcoLook.divider(colors))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SumulaPressable(
              label: 'Voltar para a frente do ingresso',
              onTap: onFlip,
              child: Container(
                height: _height - 1,
                // O canto dobrado fica livre.
                padding: const EdgeInsets.only(left: 54, right: 16),
                alignment: Alignment.center,
                child: Text(
                  'INGRESSO',
                  style: ClassTicketText.mono(11, color: colors.onSurface),
                ),
              ),
            ),
            Text(
              back.showsFeedback
                  ? 'FEEDBACK'
                  : 'PLANO · ${lessonPlanMinutes(back.view)}′',
              style: ClassTicketText.mono(
                11,
                color: ClassTicketLook.accent(colors),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot({
    required this.ticket,
    required this.back,
    required this.height,
    required this.onFlip,
    required this.onOpen,
  });

  final ClassTicket ticket;
  final ClassTicketBack back;
  final double height;
  final VoidCallback onFlip;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final open = onOpen;
    return ClassTicketStubPaper(
      child: Container(
        color: ClassTicketLook.back(colors).last,
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.symmetric(
          horizontal: ClassTicketLook.blockInset,
          vertical: 16,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _summary(colors),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (open != null) ...[
                  Expanded(
                    child: ClassTicketButton(
                      key: const Key('class-ticket-open-plan'),
                      label: back.openLabel,
                      textSize: 15.5,
                      fill: colors.onSurface,
                      ink: colors.isDark
                          ? ClassTicketLook.onTone
                          : AppColors.white,
                      onTap: open,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ClassTicketIconButton(
                  label: 'Virar o ingresso',
                  glyph: ClassTicketGlyph.flip,
                  onTap: onFlip,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(AppThemeColors colors) => Row(
    children: [
      Expanded(
        child: Text(
          ticket.entry.className,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ClassTicketText.sora(
            14,
            color: colors.onSurface,
            spacing: -0.3,
            line: 20,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        [
          ticket.dateLabel,
          ticket.entry.startTime,
        ].where((s) => s.isNotEmpty).join(' · '),
        style: ClassTicketText.mono(
          11,
          color: ClassTicketLook.quiet(colors),
        ).copyWith(letterSpacing: 0.66),
      ),
    ],
  );
}
