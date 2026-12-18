import '../../../core/sports/scoring_profile.dart';
import '../../../core/sports/scoring_rules.dart';
import 'ladder_group.dart';

/// Placar digitado no app para um jogo de set único: campos em texto para
/// aceitar o vazio enquanto o atleta digita.
class LadderGameDraft {
  const LadderGameDraft({
    this.a = '',
    this.b = '',
    this.tbA = '',
    this.tbB = '',
    this.interrupted = false,
  });

  final String a;
  final String b;
  final String tbA;
  final String tbB;

  /// Acabou o horário da quadra: vale o placar parcial.
  final bool interrupted;

  LadderGameDraft copyWith({
    String? a,
    String? b,
    String? tbA,
    String? tbB,
    bool? interrupted,
  }) =>
      LadderGameDraft(
        a: a ?? this.a,
        b: b ?? this.b,
        tbA: tbA ?? this.tbA,
        tbB: tbB ?? this.tbB,
        interrupted: interrupted ?? this.interrupted,
      );

  static LadderGameDraft fromGame(LadderGame game) {
    if (game.sets.isEmpty) {
      return LadderGameDraft(interrupted: game.interrupted);
    }
    final set = game.sets.first;
    return LadderGameDraft(
      a: '${set.a}',
      b: '${set.b}',
      tbA: set.tb == null ? '' : '${set.tb!.a}',
      tbB: set.tb == null ? '' : '${set.tb!.b}',
      interrupted: game.interrupted,
    );
  }
}

int? _score(String raw) {
  final t = raw.trim();
  if (!RegExp(r'^\d{1,2}$').hasMatch(t)) return null;
  return int.parse(t);
}

/// Que campos o jogo mostra: só games, games + tie-break ou o super tie-break.
QuickSetKind draftKind(LadderGameDraft draft, ScoringProfile profile) {
  if (draft.interrupted) return QuickSetKind.games;
  final a = _score(draft.a) ?? 0;
  final b = _score(draft.b) ?? 0;
  return ScoringRules.quickSetKind(profile, 0, ScoreSetValue(a, b));
}

/// Jogo pronto para a callable, com a mesma validação do servidor
/// (`validateLadderGame`): o set inteiro pelas regras do esporte; o
/// interrompido, só o intervalo do placar parcial.
({List<ScoreSetValue> sets, bool interrupted, String? error}) parseGameDraft(
  LadderGameDraft draft,
  ScoringProfile profile,
) {
  final kind = draftKind(draft, profile);
  final superTb = kind == QuickSetKind.superTiebreak;
  final a = superTb ? 0 : _score(draft.a);
  final b = superTb ? 0 : _score(draft.b);
  if (a == null || b == null) {
    return (
      sets: const [],
      interrupted: draft.interrupted,
      error: 'Informe os games das duas duplas.',
    );
  }
  if (draft.interrupted) {
    final max = profile is SetsGamesProfile ? profile.gamesPerSet + 1 : 99;
    if (a > max || b > max) {
      return (
        sets: const [],
        interrupted: true,
        error: 'Placar parcial fora do intervalo.',
      );
    }
    return (sets: [ScoreSetValue(a, b)], interrupted: true, error: null);
  }

  ScoreSetValue? tb;
  if (kind == QuickSetKind.gamesTiebreak || superTb) {
    final ta = _score(draft.tbA);
    final tbb = _score(draft.tbB);
    if (ta == null || tbb == null) {
      return (
        sets: const [],
        interrupted: false,
        error: 'Informe os pontos do tie-break.',
      );
    }
    tb = ScoreSetValue(ta, tbb);
  }
  final set = ScoringRules.normalizeQuickSet(
    profile,
    0,
    ScoreSetValue(a, b, tb: tb),
  );
  final issues = ScoringRules.validate([set], profile);
  if (issues.isNotEmpty) {
    // Set único: o "Set 1:" da mensagem compartilhada não acrescenta nada.
    final message = issues.first.message.replaceFirst(RegExp(r'^Set 1: '), '');
    return (sets: const [], interrupted: false, error: message);
  }
  return (sets: [set], interrupted: false, error: null);
}

Map<String, Object?> _setToMap(ScoreSetValue s) => {
      'a': s.a,
      'b': s.b,
      if (s.tb != null) 'tb': {'a': s.tb!.a, 'b': s.tb!.b},
    };

/// Os jogos como o `reportResult` espera, ou o primeiro erro com o número
/// do jogo.
({List<Map<String, Object?>> games, String? error}) resultPayload(
  List<LadderGameDraft> drafts,
  ScoringProfile profile,
) {
  final games = <Map<String, Object?>>[];
  for (var i = 0; i < drafts.length; i++) {
    final parsed = parseGameDraft(drafts[i], profile);
    if (parsed.error != null) {
      return (games: const [], error: 'Jogo ${i + 1}: ${parsed.error}');
    }
    games.add({
      'sets': parsed.sets.map(_setToMap).toList(),
      'interrupted': parsed.interrupted,
    });
  }
  return (games: games, error: null);
}

/// "6×4", "7×6 (7-4)", "3×3 · interrompido"; "—" sem placar.
String gameScoreText(LadderGame game) {
  if (game.sets.isEmpty) return '—';
  final text = game.sets
      .map((s) => s.tb == null
          ? '${s.a}×${s.b}'
          : '${s.a}×${s.b} (${s.tb!.a}-${s.tb!.b})')
      .join(' · ');
  return game.interrupted ? '$text · interrompido' : text;
}
