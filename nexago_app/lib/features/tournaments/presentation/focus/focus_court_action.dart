import '../../domain/focus/focus_court_label.dart';
import '../../domain/focus/focus_now_state.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_match_card_view_model.dart';
import '../../domain/tournament_match_display.dart';
import 'focus_arena_directions.dart';
import 'focus_primary_action.dart';
import 'widgets/focus_glyph.dart';

/// "Quadra 3": o atalho para chegar à próxima partida do atleta, a mesma do
/// Agora. Sem quadra marcada não há para onde apontar.
FocusPrimaryAction? focusCourtActionOf({
  required TournamentDetail tournament,
  required List<TournamentMatchCardViewModel> cards,
  required Set<String> athleteTeamIds,
}) {
  final next = pickAthleteFocusNextMatch([
    for (final c in cards) c.match,
  ], athleteTeamIds);
  if (next == null) return null;
  final court = focusCourtShortLabelOf(matchCourtLabelForCard(next));
  if (court == null) return null;
  return FocusPrimaryAction(
    label: 'Quadra $court',
    semanticLabel: 'Como chegar na quadra $court',
    icon: FocusGlyph.route,
    onPressed: () => openFocusArenaDirections(tournament),
  );
}
