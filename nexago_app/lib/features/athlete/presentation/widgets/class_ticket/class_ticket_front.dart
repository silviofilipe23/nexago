import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../class_directory/presentation/widgets/palco/palco_look.dart';
import '../../../domain/agenda/athlete_agenda_logic.dart'
    show classAgendaStatusLabel;
import '../../../domain/agenda/class_ticket_models.dart';
import '../../jogar/widgets/jogar_look.dart';
import 'class_ticket_art.dart';
import 'class_ticket_band.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';
import 'class_ticket_metrics.dart';
import 'class_ticket_people.dart';
import 'class_ticket_shape.dart';
import 'class_ticket_stamp.dart';

/// A frente do bilhete, acima do picote: o momento, a hora sobre a foto, a
/// turma, quem e onde, e a linha que chama para o verso. O espaço que sobra
/// (ou falta) sai da foto.
class ClassTicketFront extends StatelessWidget {
  const ClassTicketFront({
    super.key,
    required this.ticket,
    required this.palette,
    required this.metrics,
    required this.onFlip,
  });

  final ClassTicket ticket;
  final ClassTicketPalette palette;
  final ClassTicketMetrics metrics;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    final back = ticket.back;
    return ClassTicketBody(
      fold: back == null ? ClassTicketFold.none : ClassTicketFold.right,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: ClassTicketLook.front(context.themeColors),
          ),
        ),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    label: ticket.spoken,
                    excludeSemantics: true,
                    child: _face(context),
                  ),
                ),
                if (back != null)
                  _Peek(back: back, metrics: metrics, onFlip: onFlip),
                SizedBox(height: metrics.bodyFoot),
              ],
            ),
            if (back != null)
              Positioned(
                top: 0,
                right: 0,
                child: SumulaPressable(
                  label: back.showsFeedback
                      ? 'Ver feedback no verso'
                      : 'Ver plano no verso',
                  onTap: onFlip,
                  child: const SizedBox(width: 148, height: 52),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _face(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: _scene(context)),
      Padding(
        padding: EdgeInsets.fromLTRB(
          ClassTicketLook.textInset,
          0,
          ClassTicketLook.textInset,
          metrics.peopleFoot,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ticket.entry.className,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ClassTicketText.sora(
                23,
                weight: FontWeight.w800,
                color: ticket.isCanceled
                    ? PalcoLook.support(context.themeColors)
                    : context.themeColors.onSurface,
                spacing: -0.8,
                line: 28,
              ),
            ),
            SizedBox(height: metrics.peopleGap),
            ClassTicketPeople(entry: ticket.entry),
          ],
        ),
      ),
    ],
  );

  /// Faixa, foto, data e hora. A foto passa um pouco da turma para baixo, já
  /// se desfazendo; no claro, para antes dela.
  Widget _scene(BuildContext context) {
    final isDark = context.themeColors.isDark;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: ClassTicketLook.bandHeight,
          bottom: isDark ? -_artSpill : _artMargin,
          child: ClassTicketArt(
            sport: ticket.entry.sport,
            mood: switch (ticket.tone) {
              ClassTicketTone.canceled => ClassTicketArtMood.off,
              ClassTicketTone.away => ClassTicketArtMood.faded,
              _ => ClassTicketArtMood.lit,
            },
          ),
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: PalcoLook.maxFixedTextScale,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClassTicketBand(ticket: ticket, palette: palette),
              SizedBox(height: metrics.dateTop),
              _DateLine(ticket: ticket),
              SizedBox(height: metrics.hourTop),
              _Hour(ticket: ticket, metrics: metrics),
              SizedBox(height: metrics.minArt),
            ],
          ),
        ),
        if (ticket.stamped)
          Positioned(
            right: 10,
            bottom: metrics.isCompact ? 8 : 15,
            child: ClassTicketStamp(
              label: classAgendaStatusLabel(ticket.entry),
              date: ticket.dateLabel,
            ),
          ),
      ],
    );
  }

  static const double _artSpill = 36;
  static const double _artMargin = 12;
}

class _DateLine extends StatelessWidget {
  const _DateLine({required this.ticket});

  final ClassTicket ticket;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ClassTicketLook.textInset),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Text(
            ticket.dateLabel,
            style: ClassTicketText.mono(
              13,
              color: ClassTicketLook.onPhoto,
              line: 20,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.42),
              ),
            ),
            child: Text(
              ticket.typeLabel.toUpperCase(),
              style: ClassTicketText.mono(
                10.5,
                color: ClassTicketLook.onPhoto,
                line: 18,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A hora de início, enorme, e a do fim logo abaixo. Cancelada, vai riscada.
class _Hour extends StatelessWidget {
  const _Hour({required this.ticket, required this.metrics});

  final ClassTicket ticket;
  final ClassTicketMetrics metrics;

  /// A letra enorme tem respiro próprio: entra 4 antes do texto.
  static const double _inset = 16;
  static const double _tracking = -0.045;

  @override
  Widget build(BuildContext context) {
    final entry = ticket.entry;
    final canceled = ticket.isCanceled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entry.startTime.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: _inset, right: _inset),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: CustomPaint(
                foregroundPainter: canceled ? const _StrikePainter() : null,
                child: Text(
                  entry.startTime,
                  style: ClassTicketText.sora(
                    metrics.hourSize,
                    weight: FontWeight.w800,
                    color: canceled
                        ? ClassTicketLook.onPhotoOff
                        : ClassTicketLook.onPhoto,
                    spacing: metrics.hourSize * _tracking,
                    line: metrics.hourSize,
                  ),
                ),
              ),
            ),
          ),
        if (entry.endTime.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(
              left: ClassTicketLook.textInset,
              top: metrics.endTop,
            ),
            child: Text(
              'às ${entry.endTime}',
              style: ClassTicketText.sora(
                15,
                weight: FontWeight.w600,
                color: ClassTicketLook.onPhotoSoft,
                spacing: -0.2,
                line: 20,
              ),
            ),
          ),
      ],
    );
  }
}

class _StrikePainter extends CustomPainter {
  const _StrikePainter();

  static const Color _color = Color(0xFFFF5A5F);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromLTRBR(
      -2,
      size.height * 0.54,
      size.width + 4,
      size.height * 0.54 + 5,
      const Radius.circular(3),
    ),
    Paint()..color = _color,
  );

  @override
  bool shouldRepaint(_StrikePainter old) => false;
}

/// A linha que espia o verso: o foco do atleta ou o feedback que chegou.
class _Peek extends StatelessWidget {
  const _Peek({
    required this.back,
    required this.metrics,
    required this.onFlip,
  });

  final ClassTicketBack back;
  final ClassTicketMetrics metrics;
  final VoidCallback onFlip;

  static const double _radius = 16;
  static const double _disc = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SumulaPressable(
        label: '${back.peekLabel}: ${back.peekText}. Virar o ingresso',
        radius: _radius,
        onTap: onFlip,
        child: CustomPaint(
          foregroundPainter: JogarEdgeLight(
            radius: BorderRadius.circular(_radius),
            top: colors.onSurface.withValues(alpha: colors.isDark ? .17 : .06),
            bottom: colors.onSurface.withValues(alpha: 0.06),
            reach: _radius,
          ),
          child: Container(
            constraints: BoxConstraints(minHeight: metrics.peekHeight),
            padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
            decoration: BoxDecoration(
              color: ClassTicketLook.panel(colors),
              borderRadius: BorderRadius.circular(_radius),
            ),
            child: Row(
              children: [
                Expanded(child: _text(context)),
                const SizedBox(width: 12),
                Container(
                  width: _disc,
                  height: _disc,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: ClassTicketIcon(
                    ClassTicketGlyph.flip,
                    size: 20,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _text(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        back.peekLabel,
        style: ClassTicketText.mono(
          10.5,
          color: ClassTicketLook.accent(context.themeColors),
          line: 16,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        back.peekText,
        maxLines: ClassTicketLook.isLargeText(context) ? 4 : 2,
        overflow: TextOverflow.ellipsis,
        style: ClassTicketText.sora(
          13.5,
          weight: FontWeight.w600,
          color: context.themeColors.onSurface,
          spacing: -0.2,
          line: 18,
        ),
      ),
    ],
  );
}
