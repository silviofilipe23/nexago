import '../../professor_mode/domain/professor_evaluations.dart';
import 'training_evolution.dart';

/// Regras do desenho "Treino do mês" da tela "Minha evolução": as avaliações
/// de um professor num esporte, e a pilha de cartas de cada mês.

/// O que a cor da carta diz.
enum EvolutionTone { focus, rise, same, fall }

/// As avaliações do MESMO professor e esporte: notas de grupos diferentes não
/// se comparam.
class EvolutionGroup {
  const EvolutionGroup({required this.key, required this.evaluations});

  final String key;

  /// Do mês mais antigo ao mais novo; nunca vazia.
  final List<ProfessorEvaluation> evaluations;

  ProfessorEvaluation get latest => evaluations.last;

  /// A avaliação anterior a [e] no grupo.
  ProfessorEvaluation? before(ProfessorEvaluation e) {
    final at = evaluations.indexWhere((x) => x.id == e.id);
    return at > 0 ? evaluations[at - 1] : null;
  }

  /// A avaliação do mês [period].
  ProfessorEvaluation? of(String period) =>
      evaluations.where((e) => e.period == period).firstOrNull;
}

/// Os grupos, o da avaliação mais recente primeiro. [received] vem do mês
/// mais novo ao mais antigo.
List<EvolutionGroup> evolutionGroups(List<ProfessorEvaluation> received) {
  final byKey = <String, List<ProfessorEvaluation>>{};
  for (final e in received) {
    byKey.putIfAbsent('${e.professorUid}|${e.sport}', () => []).add(e);
  }
  return [
    for (final MapEntry(:key, :value) in byKey.entries)
      EvolutionGroup(
        key: key,
        evaluations: List.unmodifiable(
          [...value]..sort((a, b) => a.period.compareTo(b.period)),
        ),
      ),
  ];
}

/// Uma carta da pilha: um fundamento ou, sem nota, um foco que não cita
/// nenhum.
class EvolutionCard {
  const EvolutionCard({
    required this.id,
    required this.name,
    required this.points,
    this.before,
    this.focuses = const [],
    this.focusNumber,
    this.isTopRise = false,
  });

  final String id;

  /// O fundamento; na carta solta, o próprio foco.
  final String name;

  /// As notas até o mês da pilha; vazia na carta solta.
  final List<EvolutionPoint> points;

  /// A nota logo antes de [points], quando o histórico é mais longo que ela.
  final EvolutionPoint? before;

  /// Os focos do mês que citam este fundamento.
  final List<String> focuses;

  /// A posição do primeiro foco dela na lista do professor, a partir de 1.
  final int? focusNumber;

  /// A única que mais subiu no mês.
  final bool isTopRise;

  /// Um foco geral, sem nota.
  bool get isLoose => points.isEmpty;
  bool get isFocus => focuses.isNotEmpty;

  double? get score => points.lastOrNull?.score;
  double? get delta => deltaAt(points.length - 1);

  /// A nota anterior à do mês [index]; `null` na primeira de todas.
  EvolutionPoint? previousOf(int index) =>
      index > 0 ? points[index - 1] : before;

  /// Quanto a nota do mês [index] mudou desde a anterior.
  double? deltaAt(int index) {
    if (index < 0 || index >= points.length) return null;
    final previous = previousOf(index);
    return previous == null
        ? null
        : _tenth(points[index].score - previous.score);
  }

  EvolutionTone get tone {
    if (isFocus) return EvolutionTone.focus;
    final d = delta ?? 0;
    return d > 0
        ? EvolutionTone.rise
        : d < 0
        ? EvolutionTone.fall
        : EvolutionTone.same;
  }
}

/// Quanto a nota geral mudou desde a avaliação anterior do grupo.
double? evolutionOverallDelta(EvolutionGroup group, ProfessorEvaluation e) {
  final before = group.before(e);
  return before == null ? null : _tenth(e.overall - before.overall);
}

/// A pilha do mês: primeiro os focos do professor, na ordem dele; depois quem
/// caiu ou menos subiu, e a menor nota.
List<EvolutionCard> evolutionPile(EvolutionGroup group, ProfessorEvaluation e) {
  final deltas = <String, double>{};
  final graded = <EvolutionCard>[];
  for (final (key, label) in evaluationFundamentals(e.sport)) {
    if (e.scores[key] == null) continue;
    final series = evolutionSeries(
      group.evaluations,
      e,
      key,
      max: kEvolutionSeriesMax + 1,
    );
    final hasBefore = series.length > kEvolutionSeriesMax;
    final card = EvolutionCard(
      id: key,
      name: label,
      points: hasBefore ? series.sublist(1) : series,
      before: hasBefore ? series.first : null,
      focuses: evolutionFocusFor(e.focus, label),
    );
    graded.add(card);
    if (card.delta case final delta?) deltas[key] = delta;
  }
  final top = _topRise(deltas);

  EvolutionCard finish(EvolutionCard c, [int? number]) => EvolutionCard(
    id: c.id,
    name: c.name,
    points: c.points,
    before: c.before,
    focuses: c.focuses,
    focusNumber: number,
    isTopRise: c.id == top,
  );

  final pile = <EvolutionCard>[];
  for (final (i, focus) in e.focus.indexed) {
    final cited =
        [
          for (final c in graded)
            if (c.focuses.contains(focus)) c,
        ]..sort(
          (a, b) => evolutionFocusPosition(
            focus,
            a.name,
          ).compareTo(evolutionFocusPosition(focus, b.name)),
        );
    if (cited.isEmpty) {
      pile.add(
        EvolutionCard(
          id: 'focus-$i',
          name: focus,
          points: const [],
          focuses: [focus],
          focusNumber: i + 1,
        ),
      );
    }
    for (final c in cited) {
      if (pile.every((p) => p.id != c.id)) pile.add(finish(c, i + 1));
    }
  }
  final rest = [
    for (final c in graded)
      if (!c.isFocus) finish(c),
  ];
  // A ordem dos fundamentos desempata: o `sort` do Dart não é estável.
  final axis = {for (final (i, c) in rest.indexed) c.id: i};
  rest.sort((a, b) {
    final byDelta = (a.delta ?? 0).compareTo(b.delta ?? 0);
    if (byDelta != 0) return byDelta;
    final byScore = (a.score ?? 0).compareTo(b.score ?? 0);
    return byScore != 0 ? byScore : axis[a.id]!.compareTo(axis[b.id]!);
  });
  return List.unmodifiable([...pile, ...rest]);
}

String? _topRise(Map<String, double> deltas) {
  final best = deltas.values.fold(0.0, (a, b) => b > a ? b : a);
  if (best <= 0) return null;
  final keys = [
    for (final MapEntry(:key, :value) in deltas.entries)
      if (value == best) key,
  ];
  return keys.length == 1 ? keys.single : null;
}

double _tenth(double v) => (v * 10).round() / 10;

// ── textos ───────────────────────────────────────────────────────────────

/// O que a carta mostra no mês [step] da série dela.
class EvolutionCardFace {
  const EvolutionCardFace({
    required this.label,
    required this.title,
    required this.isFocus,
    this.score,
    this.delta,
    this.since = '',
  });

  /// "Foco do próximo mês · 1 de 3", "Caiu em dezembro".
  final String label;

  /// O foco escrito pelo professor ou, sem ele, o fundamento.
  final String title;

  /// Foi foco no mês mostrado.
  final bool isFocus;
  final double? score;
  final double? delta;

  /// "desde nov", "a nov" ou, na primeira nota, "primeira avaliação".
  final String since;
}

EvolutionCardFace evolutionCardFace(
  EvolutionCard card, {
  required EvolutionGroup group,
  required ProfessorEvaluation evaluation,
  int? step,
}) {
  final last = card.points.length - 1;
  if (card.isLoose) {
    return EvolutionCardFace(
      label: _focusLabel(card, evaluation),
      title: card.name,
      isFocus: true,
    );
  }
  final at = (step ?? last).clamp(0, last);
  final point = card.points[at];
  final isPast = at != last;
  final focuses = isPast
      ? evolutionFocusFor(group.of(point.period)?.focus ?? const [], card.name)
      : card.focuses;
  final month = evolutionMonthName(point.period).toLowerCase();
  final delta = card.deltaAt(at);
  final previous = card.previousOf(at);
  return EvolutionCardFace(
    label: isPast
        ? focuses.isEmpty
              ? 'Nota de $month'
              : 'Foco dado em $month'
        : card.isFocus
        ? _focusLabel(card, evaluation)
        : _changeLabel(card, month),
    title: focuses.isEmpty ? card.name : focuses.join(' · '),
    isFocus: focuses.isNotEmpty,
    score: point.score,
    delta: delta,
    since: previous == null
        ? last > 0
              ? 'primeira nota'
              : 'primeira avaliação'
        : '${delta == 0 ? 'a' : 'desde'} '
              '${evolutionMonthShort(previous.period).toLowerCase()}',
  );
}

String _focusLabel(EvolutionCard card, ProfessorEvaluation e) =>
    'Foco do próximo mês'
    '${e.focus.length > 1 ? ' · ${card.focusNumber} de ${e.focus.length}' : ''}';

String _changeLabel(EvolutionCard card, String month) {
  final delta = card.delta;
  final before = card.previousOf(card.points.length - 1);
  if (delta == null || before == null) return 'Nota de $month';
  if (delta == 0) {
    return 'Igual a ${evolutionMonthName(before.period).toLowerCase()}';
  }
  if (delta < 0) return 'Caiu em $month';
  return card.isTopRise ? 'Mais subiu em $month' : 'Subiu em $month';
}

/// Nome comprido não deixa lugar para a palavra na borda.
const int _wordNameMax = 12;

/// "mais subiu", "caiu" ou "sem nota", na borda da carta; `null` sem palavra.
String? evolutionEdgeWord(EvolutionCard card) {
  if (card.isLoose) return 'sem nota';
  if (card.name.length > _wordNameMax) return null;
  if (card.isTopRise) return 'mais subiu';
  return (card.delta ?? 0) < 0 ? 'caiu' : null;
}

/// "Bloqueio, nota 5,5, caiu 0,5, foco do próximo mês".
String evolutionCardSpoken(EvolutionCard card) {
  final score = card.score;
  if (score == null) return '${card.name}, foco sem nota';
  final delta = card.delta;
  return [
    card.name,
    'nota ${evolutionScoreLabel(score)}',
    if (delta != null) evolutionDeltaSpoken(delta),
    if (card.isFocus) 'foco do próximo mês',
  ].join(', ');
}

/// "Dezembro, nota 5,5, caiu 0,5, foco do mês".
String evolutionPointSpoken(
  EvolutionCard card,
  int index, {
  required bool wasFocus,
}) {
  final point = card.points[index];
  final delta = card.deltaAt(index);
  return [
    evolutionMonthName(point.period),
    'nota ${evolutionScoreLabel(point.score)}',
    if (delta != null) evolutionDeltaSpoken(delta),
    if (wasFocus) 'foco do mês',
  ].join(', ');
}

/// O começo do comentário, sem palavra partida nem solta no fim. Volta
/// inteiro quando cabe em [max].
String evolutionCommentPreview(String comment, int max) {
  final text = comment.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.length <= max) return text;
  final cut = text
      .substring(0, max)
      .replaceFirst(RegExp(r'\s\S*$'), '')
      // Palavra curta no fim ("e o", "no") só confunde.
      .replaceFirst(RegExp(r'( \S{1,3})+$'), '')
      .replaceFirst(RegExp(r'[.,:;]$'), '');
  return '$cut…';
}
