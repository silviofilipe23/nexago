import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/athlete_home_now_logic.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../booking_details/booking_details_team_providers.dart';
import 'home_pile_body_court.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_style.dart';

/// Miolos de "Agora" com hora marcada: a reserva e o treino.

/// A reserva: a hora, a arena e a quadra com quem já confirmou. [team] `null`
/// enquanto carrega: a quadra aparece vazia, sem prometer vaga.
HomePileBodyPlan homePileBookingPlan(
  HomePileBookingCard card,
  HomePileBodyContext body, {
  required BookingDetailsTeamState? team,
}) {
  final ink = body.ink;
  final booking = card.booking;
  final end = booking.endTime.trim();
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      _whenSlot(body, dayLabel: card.dayLabel, startsAt: card.startsAt),
      body.number(
        booking.startTime,
        color: ink.text,
        suffix: end.isEmpty ? null : homePileNumberSuffix('até $end', ink),
      ),
      body.line(
        booking.arenaName,
        17,
        ink.text,
        weight: FontWeight.w700,
        gap: 2,
        // Só no celular deitado: cortada ao meio seria pior.
        drop: 5,
      ),
      HomePileSlot(
        height: body.metrics.line(13),
        gap: 1,
        drop: 3,
        child: _BookingLine(card: card, team: team, ink: ink),
      ),
      HomePileSlot(
        height: 104,
        minHeight: 76,
        maxHeight: 132,
        gap: 6,
        drop: 1,
        inset: kHomePileActionInset + 2,
        child: HomePileCourt(
          spots: homePileCourtSpotsOf(team),
          hasNet: homePileCourtHasNet(booking.sport),
          lineColor: ink.text,
          playerColor: AppColors.win,
          viewerColor: ink.text,
        ),
      ),
    ],
  );
}

/// Você primeiro, depois quem confirmou; o resto é vaga.
List<HomePileCourtSpot> homePileCourtSpotsOf(BookingDetailsTeamState? team) {
  if (team == null) return const [];
  final playing = team.members.where((m) => m.isConfirmed && !m.isEmptySlot);
  final spots = [
    for (final member in playing)
      if (member.isViewer) HomePileCourtSpot.viewer(member.initials),
    for (final member in playing)
      if (!member.isViewer) HomePileCourtSpot.player(member.initials),
    // O contador pode saber de gente que a lista ainda não nomeia.
    for (var i = playing.length; i < team.confirmedCount; i++)
      const HomePileCourtSpot.player(),
  ];
  return [
    ...spots,
    for (var i = spots.length; i < team.totalSlots; i++)
      const HomePileCourtSpot.open(),
  ];
}

class _BookingLine extends StatelessWidget {
  const _BookingLine({
    required this.card,
    required this.team,
    required this.ink,
  });

  final HomePileBookingCard card;
  final BookingDetailsTeamState? team;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) {
    final court = card.booking.courtName?.trim() ?? '';
    final status = homeBookingStatusLabel(card.status);
    final team = this.team;
    final place = HomePileLine(
      court.isEmpty ? status : '$court, ${homePileInSentence(status)}',
      style: homePileText(13, ink.muted, weight: FontWeight.w500),
    );
    // Com algo a resolver, a situação inteira importa mais que a conta: a
    // quadra já mostra quem vai.
    if (team == null || card.needsAction) return place;
    return HomePileSplitLine(
      leading: place,
      trailing: Text(
        '${team.confirmedCount} de ${team.totalSlots} jogadores',
        style: homePileText(13, ink.accent, line: 13 * 1.2),
      ),
    );
  }
}

HomePileSlot _whenSlot(
  HomePileBodyContext body, {
  required String dayLabel,
  required DateTime startsAt,
}) => HomePileSlot(
  height: body.metrics.line(15),
  drop: 4,
  child: HomePileCountdown(
    labelOf: (now) => homePileStartsInLabel(dayLabel, startsAt, now),
    style: homePileText(15, body.ink.accent),
  ),
);

/// "até 20:00", ao lado do número.
TextSpan homePileNumberSuffix(String text, HomePileInk ink) =>
    TextSpan(text: text, style: homePileText(20, ink.muted, tracking: -0.6));

// ── Treino ───────────────────────────────────────────────────────────────

HomePileBodyPlan homePileTrainingPlan(
  HomePileTrainingCard card,
  HomePileBodyContext body,
) {
  final ink = body.ink;
  final training = card.training;
  final state = _trainingStateOf(card.state);
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      _whenSlot(body, dayLabel: card.dayLabel, startsAt: card.startsAt),
      body.number(training.startTime, color: ink.text),
      body.line(
        card.title,
        20,
        ink.text,
        weight: FontWeight.w700,
        gap: 2,
        drop: 5,
      ),
      body.line(
        _whoAndWhere(card),
        14,
        ink.muted,
        weight: FontWeight.w500,
        gap: 1,
        drop: 3,
      ),
      if (state != null)
        HomePileSlot(
          height: 60,
          gap: 14,
          drop: 1,
          inset: kHomePileActionInset,
          child: _TrainingStateRow(icon: state.$1, label: state.$2, ink: ink),
        ),
    ],
  );
}

/// "Prof. Renata, CT Maré Alta, Quadra 2".
String _whoAndWhere(HomePileTrainingCard card) {
  final training = card.training;
  final professor = training.professorName.trim();
  final arena = training.arenaName.trim();
  return homePileJoined([
    professor.isEmpty ? null : 'Prof. $professor',
    arena.isEmpty ? training.centerName : arena,
    training.courtName,
  ]);
}

/// O que já foi dito sobre a presença; sem resposta, os botões perguntam.
(IconData, String)? _trainingStateOf(
  HomeTrainingHeroState state,
) => switch (state) {
  HomeTrainingHeroState.checkIn => (
    Icons.where_to_vote_rounded,
    'Check-in aberto',
  ),
  HomeTrainingHeroState.checkedIn => (Icons.check_rounded, 'Check-in feito'),
  HomeTrainingHeroState.going => (Icons.check_rounded, 'Presença confirmada'),
  HomeTrainingHeroState.notGoing => (
    Icons.close_rounded,
    'Você avisou que não vai',
  ),
  HomeTrainingHeroState.awaitingConfirmation => (
    Icons.schedule_rounded,
    'Esperando confirmação',
  ),
  HomeTrainingHeroState.awaitsResponse ||
  HomeTrainingHeroState.scheduled => null,
};

class _TrainingStateRow extends StatelessWidget {
  const _TrainingStateRow({
    required this.icon,
    required this.label,
    required this.ink,
  });

  final IconData icon;
  final String label;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ink.faint(0.07),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, size: 26, color: ink.accent),
          Expanded(
            child: HomePileLine(
              label,
              style: homePileText(16, ink.text, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}
