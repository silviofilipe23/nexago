import '../../tournaments/domain/tournament_match.dart';
import '../../tournaments/domain/tournament_match_card_row.dart';
import '../../tournaments/domain/tournament_match_display.dart';

/// A linha de cima do card de "Acompanhando" na Início.
///
/// Ao vivo: "AO VIVO · Quadra 1 · 2º set". Agendada: "Hoje 15:10 · Quadra 3"
/// (ou "24/10 · 15:10 · Quadra 3" em outro dia). Sem horário: "Horário a
/// definir · Quadra 3". Só o que existir entra; nada vira "· ·".
String followedMatchStatusLine(
  TournamentMatch match,
  TournamentMatchRowState state, {
  DateTime? now,
}) {
  final court = matchCourtLabelForCard(match);
  final parts = switch (state) {
    TournamentMatchRowState.live => [
        'AO VIVO',
        court,
        _liveSetLabel(match),
      ],
    TournamentMatchRowState.scheduled => [
        _scheduleLabel(match, now),
        court,
      ],
    _ => ['Horário a definir', court],
  };
  return parts.where((p) => p.isNotEmpty).join(' · ');
}

String _liveSetLabel(TournamentMatch match) {
  final live = matchLiveCurrentSet(match);
  if (live == null || live.setNumber <= 0) return '';
  return '${live.setNumber}º set';
}

/// O rótulo do card só traz a hora quando é hoje; aí vira "Hoje 15:10".
String _scheduleLabel(TournamentMatch match, DateTime? now) {
  final label = matchTimeLabelForCard(match, reference: now);
  if (label.isEmpty) return 'Horário a definir';
  return label.contains('/') ? label : 'Hoje $label';
}
