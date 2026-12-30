import 'dart:math' as math;

import '../../../core/time/nexago_event_timezone.dart';
import '../../professor_mode/domain/professor_evaluations.dart';
import 'athlete_training.dart';

/// Regras da tela "Minha evolução" (T8): notas e deltas por fundamento, a
/// série de cada um e os textos em pt-BR.

/// Pontos no gráfico do fundamento.
const int kEvolutionSeriesMax = 6;

/// Até quantos treinos a sequência é desenhada um a um.
const int kEvolutionStreakSegmentsMax = 12;

/// Como o fundamento aparece no radar: todo o que caiu é marcado; dos que
/// subiram, só o de maior subida.
enum EvolutionMark { fell, topRise, none }

class EvolutionFundamental {
  const EvolutionFundamental({
    required this.key,
    required this.label,
    required this.score,
    required this.delta,
    required this.mark,
  });

  final String key;
  final String label;
  final double score;

  /// `null` sem nota no mês anterior.
  final double? delta;
  final EvolutionMark mark;
}

/// Fundamentos da avaliação, na ordem dos eixos do radar.
List<EvolutionFundamental> evolutionFundamentals(ProfessorEvaluation e) {
  final axes = evaluationFundamentals(e.sport);
  final deltas = {
    for (final (key, _) in axes)
      key: _delta(e.scores[key] ?? 0, e.previousScores?[key]),
  };
  String? top;
  for (final (key, _) in axes) {
    final d = deltas[key] ?? 0;
    // `>`: no empate fica o primeiro.
    if (d > 0 && (top == null || d > deltas[top]!)) top = key;
  }
  return [
    for (final (key, label) in axes)
      EvolutionFundamental(
        key: key,
        label: label,
        score: e.scores[key] ?? 0,
        delta: deltas[key],
        mark: (deltas[key] ?? 0) < 0
            ? EvolutionMark.fell
            : key == top
                ? EvolutionMark.topRise
                : EvolutionMark.none,
      ),
  ];
}

/// Notas do mês anterior nos eixos do radar, ou `null` quando falta alguma
/// (o mês anterior pode ter sido de outro esporte): polígono pela metade
/// não se compara.
List<double>? evolutionPreviousValues(ProfessorEvaluation e) {
  final previous = e.previousScores;
  if (previous == null) return null;
  final out = <double>[];
  for (final (key, _) in evaluationFundamentals(e.sport)) {
    final v = previous[key];
    if (v == null) return null;
    out.add(v);
  }
  return out;
}

typedef EvolutionPoint = ({String period, double score});

/// Notas de um fundamento com o MESMO professor e esporte, em ordem
/// cronológica e terminando na avaliação selecionada.
List<EvolutionPoint> evolutionSeries(
  List<ProfessorEvaluation> all,
  ProfessorEvaluation selected,
  String fundamental, {
  int max = kEvolutionSeriesMax,
}) {
  final points = <EvolutionPoint>[
    for (final e in all)
      if (e.professorUid == selected.professorUid &&
          e.sport == selected.sport &&
          e.period.compareTo(selected.period) <= 0 &&
          e.scores[fundamental] != null)
        (period: e.period, score: e.scores[fundamental]!),
  ]..sort((a, b) => a.period.compareTo(b.period));
  return points.length <= max ? points : points.sublist(points.length - max);
}

/// Focos que citam o fundamento, sem diferenciar acento nem caixa. Casa do
/// começo da palavra: "saques" cita Saque, "fundamental" não cita Mental.
List<String> evolutionFocusFor(List<String> focus, String label) {
  final word = _citation(label);
  return [
    for (final f in focus)
      if (word.hasMatch(_fold(f))) f,
  ];
}

/// Onde [focus] cita o fundamento, ou −1.
int evolutionFocusPosition(String focus, String label) =>
    _fold(focus).indexOf(_citation(label));

// ── frequência ───────────────────────────────────────────────────────────

typedef EvolutionPresence = ({int percent, int attended, int total});

/// Presença do mês [period] (`YYYY-MM`; `null` = o de [now]), ou `null` sem
/// dado. No mês corrente vale a conta de [TrainingMonthStats.presencePercent],
/// só com aulas que já tiveram chamada: aula futura não derruba o número. Nos
/// meses passados, feitas sobre previstas.
EvolutionPresence? evolutionPresence(
  List<TrainingSession> trainings,
  DateTime now, {
  String? period,
}) {
  final current = nexagoEventDayKey(now).substring(0, 7);
  if (period == null || period == current) {
    final stats = trainingMonthStats(trainings, now);
    final percent = stats.presencePercent;
    if (percent == null) return null;
    return (
      percent: percent,
      attended: stats.present,
      total: stats.present + stats.excused + stats.absent,
    );
  }
  for (final m in trainingMonthlyFrequency(trainings, now)) {
    if (m.monthKey != period || m.planned == 0) continue;
    return (
      percent: (m.attended * 100 / m.planned).round(),
      attended: m.attended,
      total: m.planned,
    );
  }
  return null;
}

/// Barra da sequência. [segments] é `null` quando o recorde não cabe em um
/// segmento por treino: aí a barra é contínua, preenchida em [fraction].
typedef EvolutionStreakBar = ({int? segments, double fraction});

EvolutionStreakBar evolutionStreakBar({
  required int streak,
  required int best,
  int segmentsMax = kEvolutionStreakSegmentsMax,
}) {
  final top = math.max(streak, best);
  return (
    // Sem treino nenhum, um segmento vazio.
    segments: top > segmentsMax ? null : math.max(top, 1),
    fraction: top == 0 ? 0 : streak / top,
  );
}

// ── textos ───────────────────────────────────────────────────────────────

/// "7,5".
String evolutionScoreLabel(double v) =>
    evaluationScoreLabel(v).replaceAll('.', ',');

/// "+0,5", "−0,5" ou "igual".
String evolutionDeltaLabel(double delta) => delta == 0
    ? 'igual'
    : evaluationDeltaLabel(delta).replaceAll('.', ',');

/// "+0,3 vs. nov" ou "igual a nov".
String evolutionOverallDeltaLabel(double delta, String period) {
  final month = evolutionMonthShort(evaluationPreviousPeriod(period));
  return delta == 0
      ? 'igual a ${month.toLowerCase()}'
      : '${evolutionDeltaLabel(delta)} vs. ${month.toLowerCase()}';
}

/// "subiu 0,5", "caiu 0,5" ou "igual à avaliação anterior" (leitor de tela).
String evolutionDeltaSpoken(double delta) {
  if (delta == 0) return 'igual à avaliação anterior';
  final v = evolutionScoreLabel(delta.abs());
  return delta > 0 ? 'subiu $v' : 'caiu $v';
}

/// "Bloqueio, nota 5,5, caiu 0,5".
String evolutionFundamentalSpoken(EvolutionFundamental f) => [
      f.label,
      'nota ${evolutionScoreLabel(f.score)}',
      if (f.delta != null) evolutionDeltaSpoken(f.delta!),
    ].join(', ');

/// "Dezembro".
String evolutionMonthName(String period) =>
    evaluationPeriodLabel(period).split('/').first;

/// "Dez".
String evolutionMonthShort(String period) {
  final name = evolutionMonthName(period);
  // Período inválido volta cru do helper: mostra inteiro.
  return name == period || name.length < 3 ? name : name.substring(0, 3);
}

double? _delta(double score, double? previous) =>
    previous == null ? null : ((score - previous) * 10).round() / 10;

RegExp _citation(String label) =>
    RegExp('(^|[^a-z0-9])${RegExp.escape(_fold(label))}');

String _fold(String value) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final out = StringBuffer();
  for (final c in value.toLowerCase().split('')) {
    final i = from.indexOf(c);
    out.write(i < 0 ? c : to[i]);
  }
  // Acento digitado como marca combinante (iOS).
  return out.toString().replaceAll(RegExp('[\u0300-\u036f]'), '');
}
