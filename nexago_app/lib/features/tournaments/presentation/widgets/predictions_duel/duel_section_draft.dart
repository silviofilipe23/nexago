import '../../../domain/predictions/duel/prediction_duel_source.dart';
import '../../../domain/predictions/tournament_predictions_logic.dart';
import '../../../domain/tournament_match.dart';

/// Envia o rascunho ao servidor.
typedef DuelSubmit =
    Future<void> Function(Map<String, String> picks, String? championPick);

/// O rascunho dos palpites, que grava a cada toque.
///
/// As gravações andam em fila: toques rápidos em vários jogos não correm em
/// paralelo e o último rascunho sempre vence. A que o servidor recusa desfaz o
/// palpite dela, que volta ao que estava gravado (outro lado, ou nada).
class DuelSectionDraft {
  DuelSectionDraft({
    required Map<String, String> saved,
    required this.onSaved,
    required this.onRefused,
  }) : _saved = Map.unmodifiable(saved),
       _picks = Map.unmodifiable(saved);

  final void Function() onSaved;

  /// O rascunho já voltou atrás quando isto é chamado.
  final void Function(String matchId, Object error) onRefused;

  /// O que o servidor confirmou.
  Map<String, String> _saved;
  Map<String, String> _picks;

  /// O último toque em cada jogo: só ele pode desfazer o palpite.
  final Map<String, int> _touches = {};
  Future<void> _queue = Future<void>.value();

  /// `matchId` → `teamId`.
  Map<String, String> get picks => _picks;

  /// Muda o palpite e põe a gravação na fila. Toda troca grava, mesmo a que
  /// volta ao palpite com que a tela abriu: o servidor ficou com a troca do
  /// meio, e é ele quem pontua.
  void choose({
    required String matchId,
    required String teamId,
    required List<TournamentMatch> matches,
    required DuelSubmit submit,
  }) {
    final touch = (_touches[matchId] ?? 0) + 1;
    _touches[matchId] = touch;
    _picks = Map.unmodifiable({..._picks, matchId: teamId});
    _queue = _queue
        .catchError((_) {})
        .then((_) => _persist(matchId, touch, matches, submit));
  }

  Future<void> _persist(
    String matchId,
    int touch,
    List<TournamentMatch> matches,
    DuelSubmit submit,
  ) async {
    final draft = _withoutLeftTeams(matches);
    final picks = openMatchPicksToSubmit(draft, matches);
    final championPick = deriveChampionPickFromDraft(draft, matches);
    if (picks.isEmpty && championPick == null) return;
    try {
      await submit(picks, championPick);
    } catch (error) {
      // Já houve outro toque neste jogo: é a gravação dele que responde.
      if (_touches[matchId] != touch) return;
      _undo(matchId);
      onRefused(matchId, error);
      return;
    }
    _saved = Map.unmodifiable({..._saved, ...picks});
    onSaved();
  }

  /// Sem os palpites em equipe que saiu da partida: o servidor recusaria o
  /// envio inteiro, e nenhum outro palpite gravaria.
  Map<String, String> _withoutLeftTeams(List<TournamentMatch> matches) {
    final left = {
      for (final match in matches)
        if (duelSideOfTeam(match, _picks[match.id]) == null) match.id,
    };
    return {
      for (final MapEntry(:key, :value) in _picks.entries)
        if (!left.contains(key)) key: value,
    };
  }

  void _undo(String matchId) {
    final before = _saved[matchId];
    _picks = Map.unmodifiable({
      for (final MapEntry(:key, :value) in _picks.entries)
        if (key != matchId) key: value,
      matchId: ?before,
    });
  }
}
