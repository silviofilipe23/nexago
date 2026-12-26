import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../professor_mode/domain/professor_availability.dart'
    show LessonRescheduleStatus;
import '../../domain/inbox_sections.dart';
import '../../domain/messages.dart';
import '../reschedule_card.dart' show RescheduleCardActions;
import 'roda_style.dart';

/// Cartão "Pedido de remarcação" na conversa do atleta: o horário de antes
/// riscado, o novo grande e as respostas. Respondido, os botões viram o selo
/// na mesma altura, e a conversa não pula.
class RodaRescheduleCard extends ConsumerStatefulWidget {
  const RodaRescheduleCard({
    super.key,
    required this.messageId,
    required this.card,
    required this.viewerUid,
    required this.professorUid,
  });

  final String messageId;
  final RescheduleCard card;
  final String viewerUid;

  /// Dono dos horários livres ("Sugerir outro").
  final String professorUid;

  @override
  ConsumerState<RodaRescheduleCard> createState() => _RodaRescheduleCardState();
}

class _RodaRescheduleCardState extends ConsumerState<RodaRescheduleCard>
    with RescheduleCardActions {
  @override
  RescheduleCard get card => widget.card;

  @override
  String get viewerUid => widget.viewerUid;

  @override
  String get professorUid => widget.professorUid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final id = widget.messageId;
    final answering = card.canRespond(viewerUid);
    final muted = colors.onSurfaceMuted;
    final status = card.status;
    final accepted = status == LessonRescheduleStatus.accepted;
    final off = status == LessonRescheduleStatus.declined ||
        status == LessonRescheduleStatus.replaced;
    final tone = accepted
        ? colors.win
        : card.isPending
            ? colors.pending
            : colors.rodaSoft;
    final ink = off ? muted : colors.onSurface;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Pedido de remarcação',
      child: Container(
        width: 306,
        padding: EdgeInsets.fromLTRB(16, 16, 16, answering ? 6 : 16),
        decoration: BoxDecoration(
          color: colors.rodaBlock,
          borderRadius: BorderRadius.circular(26),
          border: colors.isDark ? null : Border.all(color: colors.rodaHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 20, color: tone),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Pedido de remarcação',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rodaSora(13.5, 18, FontWeight.w700, tone,
                        spacing: -0.1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              lessonDateTimeLabel(card.fromStartAt),
              key: Key('reschedule-from-$id'),
              semanticsLabel: 'De ${lessonDateTimeLabel(card.fromStartAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: rodaMono(14, 20, FontWeight.w600, muted).copyWith(
                // Recusado, o horário antigo continua valendo.
                decoration: off ? null : TextDecoration.lineThrough,
                decorationColor: muted,
              ),
            ),
            const SizedBox(height: 2),
            MergeSemantics(
              child: Row(
                key: Key('reschedule-to-$id'),
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      lessonDayLabel(card.toStartAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          rodaSora(23, 32, FontWeight.w800, ink, spacing: -0.9),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    messageTimeLabel(card.toStartAt),
                    style:
                        rodaMono(25, 32, FontWeight.w800, ink, spacing: -1.2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              // Duas linhas parecidas, em vez de uma palavra solta embaixo.
              child: Padding(
                padding: const EdgeInsets.only(right: 40),
                child: Text(
                'A particular muda de horário; nada mais é alterado.',
                  style: rodaSora(13, 19, FontWeight.w400, muted, spacing: 0),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (answering)
              _answers(id)
            else
              _seal(colors, id, tone),
          ],
        ),
      ),
    );
  }

  /// Altura dos botões, que o selo de "Remarcada"/"Recusada" repete.
  static const double _answersHeight = 88;

  Widget _answers(String id) => SizedBox(
        // O "Recusar" não tem fundo: entra 10 px no respiro do cartão.
        height: _answersHeight + 10,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: RodaPillButton(
                    key: Key('reschedule-accept-$id'),
                    label: 'Aceitar',
                    primary: true,
                    height: 48,
                    fontSize: 15,
                    padding: 8,
                    loading: busy,
                    onTap: busy ? null : () => respond(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RodaPillButton(
                    key: Key('reschedule-suggest-$id'),
                    label: 'Sugerir outro',
                    height: 48,
                    fontSize: 15,
                    padding: 8,
                    onTap: busy ? null : suggest,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            RodaPillButton(
              key: Key('reschedule-decline-$id'),
              label: 'Recusar',
              quiet: true,
              height: 48,
              fontSize: 14.5,
              onTap: busy ? null : () => respond(false),
            ),
          ],
        ),
      );

  Widget _seal(AppThemeColors colors, String id, Color tone) {
    final status = card.status;
    final answered = status == LessonRescheduleStatus.accepted ||
        status == LessonRescheduleStatus.declined;
    final accepted = status == LessonRescheduleStatus.accepted;
    final label = switch (status) {
      LessonRescheduleStatus.pending => 'Aguardando resposta',
      LessonRescheduleStatus.accepted => 'Remarcada',
      LessonRescheduleStatus.declined => 'Recusada',
      LessonRescheduleStatus.replaced => 'Substituído por outra proposta',
    };
    final size = answered ? 17.0 : 14.0;
    return TweenAnimationBuilder<double>(
      key: ValueKey('seal-${status.name}'),
      tween: Tween(begin: 0, end: 1),
      duration: RodaMotion.of(context, 460),
      curve: RodaMotion.spring,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
      ),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: Key('reschedule-status-$id'),
          height: answered ? _answersHeight : 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: accepted
                ? AppColors.win.withValues(alpha: 0.18)
                : card.isPending
                    ? AppColors.pending.withValues(alpha: 0.18)
                    : colors.rodaIdle,
            borderRadius: BorderRadius.circular(23),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (accepted) ...[
                    Icon(Icons.check_rounded, size: 23, color: tone),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: rodaSora(size, size + 5, FontWeight.w700, tone),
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
