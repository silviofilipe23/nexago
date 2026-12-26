import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/athlete_training.dart';
import '../../domain/class_presence.dart';
import '../../domain/training_agenda_month.dart';
import 'class_presence_widgets.dart';
import 'training_agenda_atoms.dart';
import 'training_widgets.dart';

/// Cards da folha do dia na Agenda "Mês vivo": treino, treino já feito e o
/// atalho para o próximo dia com treino. O próximo treino em destaque fica em
/// `training_agenda_hero.dart`; o dia livre, em `training_agenda_free_day.dart`.

/// "ARENA" com a forma da origem.
class _OriginLabel extends StatelessWidget {
  const _OriginLabel(this.origin);

  final TrainingOrigin origin;

  @override
  Widget build(BuildContext context) {
    final tone = agendaOriginTone(origin, context.themeColors);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AgendaGlyph(agendaOriginShape(origin), color: tone),
        const SizedBox(width: 6),
        Text(
          trainingOriginLabel(origin).toUpperCase(),
          style: ProfessorLinksStyle.mono(
            11,
            color: tone,
          ).copyWith(letterSpacing: 0.4),
        ),
      ],
    );
  }
}

/// Pílula do estado: forma, rótulo e cor.
class _StatePill extends StatelessWidget {
  const _StatePill(this.training);

  final TrainingSession training;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = trainingStateLabel(training);
    final (
      AgendaGlyphShape shape,
      Color tone,
      Color text,
    ) = switch (trainingAgendaMark(training)) {
      TrainingAgendaMark.done => (
        AgendaGlyphShape.check,
        colors.win,
        colors.win,
      ),
      TrainingAgendaMark.absent => (
        AgendaGlyphShape.cross,
        colors.live,
        agendaAbsentText(colors),
      ),
      TrainingAgendaMark.excused => (
        AgendaGlyphShape.ring,
        colors.pending,
        colors.pending,
      ),
      TrainingAgendaMark.awaiting => (
        AgendaGlyphShape.clock,
        colors.pending,
        colors.pending,
      ),
      TrainingAgendaMark.ahead when label == 'CONFIRMADA' => (
        AgendaGlyphShape.check,
        colors.win,
        colors.win,
      ),
      TrainingAgendaMark.ahead => (
        AgendaGlyphShape.clock,
        colors.onSurface,
        colors.onSurface,
      ),
    };
    return _TintedPill(
      tone: tone,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AgendaGlyph(shape, size: 11, color: text),
          const SizedBox(width: 6),
          Text(
            label,
            maxLines: 1,
            style: ProfessorLinksStyle.mono(
              10.5,
              color: text,
            ).copyWith(letterSpacing: 0.4),
          ),
        ],
      ),
    );
  }
}

class _TintedPill extends StatelessWidget {
  const _TintedPill({
    required this.tone,
    required this.child,
    this.tag = false,
  });

  final Color tone;
  final Widget child;

  /// Etiqueta (Reposição, Experimental): menor que a pílula de estado.
  final bool tag;

  @override
  Widget build(BuildContext context) => Container(
    padding: tag
        ? const EdgeInsets.symmetric(horizontal: 7, vertical: 3)
        : const EdgeInsets.fromLTRB(8, 6, 10, 6),
    decoration: BoxDecoration(
      color: tone.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(13),
    ),
    child: child,
  );
}

/// Card de um treino do dia. Toque expande no lugar: detalhes, presença
/// quando dá para responder e o caminho para a tela do treino.
class TrainingAgendaCard extends ConsumerStatefulWidget {
  const TrainingAgendaCard({
    super.key,
    required this.training,
    required this.now,
    required this.expanded,
    required this.onToggle,
  });

  final TrainingSession training;
  final DateTime now;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  ConsumerState<TrainingAgendaCard> createState() => _TrainingAgendaCardState();
}

class _TrainingAgendaCardState extends ConsumerState<TrainingAgendaCard> {
  bool _busy = false;

  Future<void> _going() async {
    setState(() => _busy = true);
    await confirmTrainingPresence(context, ref, widget.training);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = widget.training;
    final upcoming = t.endAt.isAfter(widget.now);
    final end = trainingEndLabel(t);
    final type = trainingTypeLabel(t);
    final tagged = type == 'Reposição' || type == 'Experimental';
    final tagTone = type == 'Experimental' ? colors.pending : colors.onSurface;
    final title = trainingAgendaTitle(t);
    final place = _place(t);
    final meta = [
      // "Particular com Paula" sem local: o nome já está no título.
      if (t.origin != TrainingOrigin.private || place.isNotEmpty)
        trainingFirstName(t.professorName),
      place,
    ].where((s) => s.isNotEmpty).join(' · ');
    return AnimatedContainer(
      duration: agendaMotion(context),
      decoration: BoxDecoration(
        color: upcoming
            ? agendaOriginSurface(t.origin, colors)
            : agendaCardColor(colors),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AgendaTap(
            key: Key('training-agenda-toggle-${t.id}'),
            label: [
              title,
              trainingOriginLabel(t.origin),
              if (tagged) type,
              end == null ? 'às ${t.startTime}' : '${t.startTime} às $end',
              trainingStateLabel(t).toLowerCase(),
              meta,
              if (t.locationChanged) 'local diferente nesta aula',
            ].where((s) => s.isNotEmpty).join(', '),
            expanded: widget.expanded,
            onTap: widget.onToggle,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                t.startTime,
                                style: ProfessorLinksStyle.mono(
                                  30,
                                  color: upcoming
                                      ? colors.onSurface
                                      : agendaMute(colors),
                                ).copyWith(letterSpacing: -1.2, height: 1.05),
                              ),
                              if (end != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  'ATÉ $end',
                                  style: ProfessorLinksStyle.mono(
                                    11,
                                    color: colors.onSurfaceMuted,
                                  ).copyWith(letterSpacing: 0.4),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatePill(t),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _OriginLabel(t.origin),
                                if (tagged)
                                  _TintedPill(
                                    tone: tagTone,
                                    tag: true,
                                    child: Text(
                                      type.toUpperCase(),
                                      style: ProfessorLinksStyle.mono(
                                        10,
                                        color: tagTone,
                                      ).copyWith(letterSpacing: 0.4),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ProfessorLinksStyle.display(
                                19,
                                color: colors.onSurface,
                              ),
                            ),
                            if (meta.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.ui(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: agendaMute(colors),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: widget.expanded ? 0.5 : 0,
                        duration: agendaMotion(context),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 24,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ),
                  if (t.locationChanged) ...[
                    const SizedBox(height: 11),
                    const _LocationNotice(),
                  ],
                ],
              ),
            ),
          ),
          // Altura por fator (e não AnimatedSize): a folha mede o conteúdo
          // pela altura intrínseca para preencher a tela.
          TweenAnimationBuilder<double>(
            tween: Tween(end: widget.expanded ? 1 : 0),
            duration: agendaMotion(context),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => v == 0
                ? const SizedBox.shrink()
                : ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: v,
                      child: _details(context, colors),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, AppThemeColors colors) {
    final t = widget.training;
    final end = trainingEndLabel(t);
    final place = _place(t);
    final soft = colors.onSurface.withValues(alpha: 0.12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 1, color: soft),
          const SizedBox(height: 10),
          if (t.professorName.trim().isNotEmpty)
            _InfoLine('Professor', t.professorName.trim()),
          if (place.isNotEmpty) _InfoLine('Local', place),
          _InfoLine(
            'Horário',
            end == null ? t.startTime : '${t.startTime} às $end',
          ),
          ..._presence(context, colors, soft),
          const SizedBox(height: 8),
          AgendaPillButton(
            key: Key('training-agenda-open-${t.id}'),
            label: 'Ver detalhes',
            height: 46,
            background: soft,
            foreground: colors.onSurface,
            onTap: () => openTraining(context, t),
          ),
        ],
      ),
    );
  }

  /// O que dá para fazer com a presença desta aula (as mesmas regras do resto
  /// do app: só turma de arena responde por aqui).
  List<Widget> _presence(
    BuildContext context,
    AppThemeColors colors,
    Color soft,
  ) {
    final t = widget.training;
    Widget solid(String key, String label, VoidCallback onTap) =>
        AgendaPillButton(
          key: Key('$key-${t.id}'),
          label: label,
          height: 46,
          loading: _busy,
          background: colors.onSurface,
          foreground: colors.canvas,
          onTap: onTap,
        );
    Widget quiet(String label) => AgendaPillButton(
      key: Key('training-row-not-going-${t.id}'),
      label: label,
      height: 46,
      background: soft,
      foreground: colors.onSurface,
      onTap: _busy ? null : () => showTrainingNotGoingSheet(context, t),
    );
    final Widget action;
    if (trainingCanCheckIn(t, widget.now)) {
      action = solid(
        'training-row-checkin',
        'Fazer check-in',
        () => openTrainingCheckIn(context, t),
      );
    } else if (trainingCanRespond(t, widget.now)) {
      action = switch (trainingRsvp(t)) {
        null => Row(
          children: [
            Expanded(
              flex: 3,
              child: solid('training-row-going', 'Vou', _going),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: quiet('Não vou')),
          ],
        ),
        ClassRsvp.going => quiet('Não vou mais'),
        ClassRsvp.notGoing => solid('training-row-going', 'Vou', _going),
      };
    } else {
      return const [];
    }
    return [const SizedBox(height: 10), action];
  }
}

/// Onde é a aula; sem local, o nome do centro.
String _place(TrainingSession t) =>
    t.placeLabel.isNotEmpty ? t.placeLabel : t.centerName;

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.ui(fontSize: 14, color: agendaMute(colors)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.ui(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso âmbar: esta aula não é no lugar de sempre.
class _LocationNotice extends StatelessWidget {
  const _LocationNotice();

  @override
  Widget build(BuildContext context) {
    final tone = context.themeColors.pending;
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.wrong_location_outlined, size: 16, color: tone),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'LOCAL DIFERENTE NESTA AULA',
              style: ProfessorLinksStyle.mono(
                11,
                color: tone,
              ).copyWith(letterSpacing: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Treino já feito hoje: uma linha, com check. Toque abre o treino.
class TrainingAgendaDoneCard extends StatelessWidget {
  const TrainingAgendaDoneCard({super.key, required this.training});

  final TrainingSession training;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = training;
    final title = trainingAgendaTitle(t);
    final state = trainingStateLabel(t);
    final origin = trainingOriginLabel(t.origin);
    final meta = ProfessorLinksStyle.mono(
      11,
      color: colors.onSurfaceMuted,
    ).copyWith(letterSpacing: 0.4, height: 1.45);
    return AgendaTap(
      label:
          '$title, $origin, às ${t.startTime}, ${state.toLowerCase()}. '
          'Ver detalhes',
      onTap: () => openTraining(context, t),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        decoration: BoxDecoration(
          color: agendaCardColor(colors),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.win.withValues(alpha: 0.16),
              ),
              child: AgendaGlyph(
                AgendaGlyphShape.check,
                size: 18,
                color: colors.win,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.ui(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: origin.toUpperCase(),
                          style: TextStyle(
                            color: agendaOriginTone(t.origin, colors),
                          ),
                        ),
                        const TextSpan(text: ' · '),
                        TextSpan(
                          text: state,
                          style: TextStyle(color: colors.win),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: meta,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              t.startTime,
              style: ProfessorLinksStyle.mono(17, color: agendaMute(colors)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Próximo: sábado 09:00" — leva ao dia do próximo treino.
class TrainingAgendaNextCard extends StatelessWidget {
  const TrainingAgendaNextCard({
    super.key,
    required this.training,
    required this.todayKey,
    required this.onTap,
  });

  final TrainingSession training;
  final String todayKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = training;
    final tone = agendaOriginTone(t.origin, colors);
    final parts = trainingWeekdayDay(t.dateKey).split(' ');
    final title = trainingAgendaTitle(t);
    final when = switch (agendaDaysBetween(todayKey, t.dateKey)) {
      0 => 'hoje',
      1 => 'amanhã',
      _ => agendaWeekdayName(t.dateKey),
    };
    return AgendaTap(
      label:
          'Próximo: $when, dia ${parts.last}, ${t.startTime}, $title. '
          'Ir para o dia',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ProfessorLinksStyle.line2(colors)),
        ),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
              alignment: Alignment.center,
              width: 44,
              decoration: BoxDecoration(
                color: agendaOriginSurface(t.origin, colors),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    parts.first,
                    style: ProfessorLinksStyle.mono(
                      10,
                      color: tone,
                    ).copyWith(letterSpacing: 0.4),
                  ),
                  Text(
                    parts.last,
                    style: ProfessorLinksStyle.display(19, color: tone),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Próximo: $when ${t.startTime}',
                    style: AppTypography.ui(
                      fontSize: 13,
                      color: agendaMute(colors),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.ui(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 24,
              color: colors.onSurfaceMuted,
            ),
          ],
        ),
      ),
    );
  }
}
