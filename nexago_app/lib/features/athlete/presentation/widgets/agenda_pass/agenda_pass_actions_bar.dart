import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/data/pelada_live_draft_store.dart';
import '../../../../arenas/domain/booking_story.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_pass_action_runner.dart';
import 'agenda_pendency_surface.dart';

const _height = 56.0;
const _gap = 8.0;

/// As ações do passe da frente, no alcance do polegar: a laranja, que muda
/// com o tipo e o momento, e até dois botões redondos.
class AgendaPassActionsBar extends ConsumerWidget {
  const AgendaPassActionsBar({
    super.key,
    required this.item,
    required this.now,
  });

  final AthleteAgendaItem item;
  final DateTime now;

  /// Só pergunta pela marcação guardada quando o jogo já começou.
  bool _hasScoreDraft(WidgetRef ref) {
    final rental = item.rental;
    if (rental == null ||
        !isBookingStoryShareable(rental.rawStatus) ||
        agendaPassMoment(item, now: now) == AgendaPassMoment.upcoming) {
      return false;
    }
    return ref.watch(peladaLiveDraftProvider(rental.bookingId)).valueOrNull !=
        null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = agendaPassActions(
      item,
      now: now,
      hasScoreDraft: _hasScoreDraft(ref),
    );
    final primary = actions.primary;
    if (primary == null && actions.secondary.isEmpty) {
      return const SizedBox.shrink();
    }
    void run(AgendaPassAction action) =>
        unawaited(runAgendaPassAction(context, ref, item, action.kind));

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: _height,
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        reverseDuration: Duration.zero,
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: _riseIn,
        child: Row(
          // Trocou o passe ou o momento: a barra entra de novo.
          key: ValueKey(
            [
              item.id,
              primary?.label,
              for (final action in actions.secondary) action.label,
            ].join('|'),
          ),
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (primary != null)
              Expanded(
                child: _PrimaryButton(
                  action: primary,
                  onPressed: () => run(primary),
                ),
              ),
            for (final (index, action) in actions.secondary.indexed) ...[
              if (index > 0 || primary != null) const SizedBox(width: _gap),
              _RoundButton(action: action, onPressed: () => run(action)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A barra nova sobe um pouco enquanto aparece, sem mudar de altura.
Widget _riseIn(Widget child, Animation<double> animation) => FadeTransition(
  opacity: animation,
  child: SlideTransition(
    position: animation.drive(
      Tween(begin: const Offset(0, 0.16), end: Offset.zero),
    ),
    child: child,
  ),
);

IconData _iconOf(AgendaPassActionKind kind) => switch (kind) {
  AgendaPassActionKind.openDetail => Icons.info_outline_rounded,
  AgendaPassActionKind.pay => Icons.pix,
  AgendaPassActionKind.directions => Icons.directions_outlined,
  AgendaPassActionKind.addToCalendar => Icons.calendar_today_outlined,
  AgendaPassActionKind.postBookingStory ||
  AgendaPassActionKind.postResultStory ||
  AgendaPassActionKind.postClassStory => Icons.ios_share_rounded,
  AgendaPassActionKind.scoreLive ||
  AgendaPassActionKind.launchScore => Icons.scoreboard_outlined,
  AgendaPassActionKind.continueScoring => Icons.play_arrow_rounded,
  AgendaPassActionKind.scoreTyped => Icons.dialpad_rounded,
  AgendaPassActionKind.tournamentBracket => Icons.account_tree_outlined,
  AgendaPassActionKind.tournamentDetail => Icons.emoji_events_outlined,
};

class _ActionIcon extends StatelessWidget {
  const _ActionIcon(this.kind, {required this.size, required this.color});

  final AgendaPassActionKind kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(_iconOf(kind), size: size, color: color);
    if (kind != AgendaPassActionKind.addToCalendar) return icon;
    // O Material não tem calendário com "+"; o de "✓" diria que já está lá.
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          icon,
          Align(
            alignment: const Alignment(0, 0.52),
            child: Icon(
              Icons.add_rounded,
              size: size * 0.56,
              weight: 700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.action, required this.onPressed});

  final AgendaPassAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.brand,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('agenda-pass-action-${action.kind.name}'),
          onTap: onPressed,
          child: SizedBox(
            height: _height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              // Rótulo comprido em tela estreita encolhe, não corta.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ActionIcon(action.kind, size: 22, color: AppColors.black),
                    const SizedBox(width: 9),
                    Text(
                      action.label,
                      maxLines: 1,
                      style: AppTypography.soraRegular(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.45,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.action, required this.onPressed});

  final AgendaPassAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Tooltip(
      message: action.label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: action.label,
        child: Material(
          color: AgendaPassSurface.fill(colors),
          shape: CircleBorder(side: AgendaPassSurface.border(colors)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('agenda-pass-action-${action.kind.name}'),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: _height,
              child: Center(
                child: _ActionIcon(
                  action.kind,
                  size: 23,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
