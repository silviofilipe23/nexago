import 'package:flutter/foundation.dart';

import '../../../athlete_training/domain/athlete_training.dart';
import '../athlete_home_now_logic.dart';
import 'home_pile_card.dart';

/// Uma linha de "Tudo em dia · Próximos". [card] é o compromisso de origem,
/// para a linha abrir o que o cartão abriria.
@immutable
class HomePileUpcomingRow {
  const HomePileUpcomingRow({
    required this.card,
    required this.dayLabel,
    required this.timeLabel,
    required this.title,
    required this.subtitle,
  });

  final HomePileCard card;

  /// "Hoje", "Amanhã", "Terça".
  final String dayLabel;

  /// "19:00"; o próprio dia quando a partida ainda não tem horário.
  final String timeLabel;
  final String title;

  /// "Hoje, Quadra 2", "Amanhã, você vai".
  final String subtitle;

  String get id => card.id;

  @override
  bool operator ==(Object other) =>
      other is HomePileUpcomingRow && other.card == card;

  @override
  int get hashCode => card.hashCode;
}

/// As linhas dos compromissos cientes, do mais cedo ao mais tarde. Sem hora
/// (Focus esperando a mesa) vem primeiro: é hoje. Quem avisou que não vai não
/// tem próximo.
List<HomePileUpcomingRow> buildHomePileUpcoming(
  List<HomePileCard> acknowledged,
) {
  final rows = [for (final card in acknowledged) ?_rowOf(card)];
  return rows..sort((a, b) {
    final (startA, startB) = (a.card.startsAt, b.card.startsAt);
    if (startA == null) return startB == null ? 0 : -1;
    return startB == null ? 1 : startA.compareTo(startB);
  });
}

HomePileUpcomingRow? _rowOf(HomePileCard card) => switch (card) {
  HomePileFocusCard(:final focus) => _focusRow(card, focus.courtLabel),
  HomePileBookingCard(:final booking, :final dayLabel) => HomePileUpcomingRow(
    card: card,
    dayLabel: dayLabel,
    timeLabel: booking.startTime,
    title: booking.arenaName,
    subtitle: _joined([dayLabel, booking.courtName?.trim() ?? '']),
  ),
  HomePileTrainingCard(state: HomeTrainingHeroState.notGoing) => null,
  HomePileTrainingCard(:final training) => _trainingRow(card, training),
  _ => null,
};

HomePileUpcomingRow _focusRow(HomePileFocusCard card, String court) {
  const today = 'Hoje';
  final time = card.timeLabel;
  return HomePileUpcomingRow(
    card: card,
    dayLabel: today,
    timeLabel: time.isEmpty ? today : time,
    title: card.focus.tournamentName,
    subtitle: time.isEmpty
        ? (court.isEmpty ? card.label : court)
        : _joined([today, court]),
  );
}

HomePileUpcomingRow _trainingRow(
  HomePileTrainingCard card,
  TrainingSession training,
) {
  final professor = training.professorName.trim();
  final detail = switch (card.state) {
    HomeTrainingHeroState.going => 'você vai',
    HomeTrainingHeroState.checkedIn => 'presente',
    HomeTrainingHeroState.awaitingConfirmation => 'aguardando confirmação',
    _ => professor.isEmpty ? '' : 'Prof. $professor',
  };
  return HomePileUpcomingRow(
    card: card,
    dayLabel: card.dayLabel,
    timeLabel: training.startTime,
    title: card.title,
    subtitle: _joined([card.dayLabel, detail]),
  );
}

String _joined(List<String> parts) =>
    parts.where((part) => part.isNotEmpty).join(', ');

/// Linha de apoio do "Tudo em dia": "Próximo: hoje, 19:00".
String homePileUpcomingHeadline(List<HomePileUpcomingRow> rows) {
  final next = rows.firstOrNull;
  if (next == null) return 'Nada te esperando agora';
  final day = homePileInSentence(next.dayLabel);
  return next.timeLabel == next.dayLabel
      ? 'Próximo: $day'
      : 'Próximo: $day, ${next.timeLabel}';
}
