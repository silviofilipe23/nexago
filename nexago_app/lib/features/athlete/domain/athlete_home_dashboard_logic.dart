import 'package:intl/intl.dart';

import '../../tournaments/domain/compete_hub_models.dart';
import 'gamification_models.dart';
import 'match_history/athlete_match_history_models.dart';

/// KPIs da Home do atleta (paridade com o painel web: Jogos no mês ·
/// Vitórias · Sequência · Ranking) e a escala de gráfico.
/// Módulo puro — sem Flutter, sem Firestore.

enum AthleteHomeKpiTone { green, orange }

class AthleteHomeKpi {
  const AthleteHomeKpi({
    required this.label,
    required this.value,
    required this.delta,
    required this.note,
    required this.tone,
    this.arrow = false,
    this.flame = false,
  });

  final String label;
  final String value;

  /// Texto colorido ao lado da nota ("+2", "3V · 1D", "em jogo").
  final String delta;
  final String note;
  final AthleteHomeKpiTone tone;

  /// Delta é comparação com o mês anterior — mostra seta (pra baixo no tone
  /// laranja).
  final bool arrow;
  final bool flame;
}

/// Chave ano*12+mês pra agrupar partidas por mês (rolling 12 meses).
int monthKeyOf(DateTime date) => date.year * 12 + (date.month - 1);

List<AthleteHomeKpi> buildAthleteHomeKpis({
  required List<AthleteMatchHistoryItem> matches,
  required GamificationSummary gamification,
  CompeteHubUserRanking? ranking,
  required DateTime now,
}) {
  final currentKey = monthKeyOf(now);
  int inMonth(int key) =>
      matches.where((m) => monthKeyOf(m.playedAt) == key).length;
  final gamesThisMonth = inMonth(currentKey);
  final monthDiff = gamesThisMonth - inMonth(currentKey - 1);

  final wins = matches.where((m) => m.isWin).length;
  final losses = matches.length - wins;
  final winPct =
      matches.isNotEmpty ? (wins / matches.length * 100).round() : null;

  final streak = gamification.streak;

  final ranked = ranking != null && !ranking.isUnranked && ranking.rank > 0;
  final points = ranking?.points ?? 0;
  final tournamentsCount = ranking?.tournamentsCount ?? 0;

  return [
    AthleteHomeKpi(
      label: 'Jogos',
      value: '$gamesThisMonth',
      delta: '${monthDiff >= 0 ? '+' : ''}$monthDiff',
      note: 'vs mês anterior',
      tone:
          monthDiff >= 0 ? AthleteHomeKpiTone.green : AthleteHomeKpiTone.orange,
      arrow: true,
    ),
    AthleteHomeKpi(
      label: 'Vitórias',
      value: winPct != null ? '$winPct%' : '—',
      delta: '${wins}V · ${losses}D',
      note: 'partidas de torneio',
      tone: AthleteHomeKpiTone.green,
    ),
    AthleteHomeKpi(
      label: 'Sequência',
      value: '$streak ${streak == 1 ? 'dia' : 'dias'}',
      delta: 'em jogo',
      note: 'dias ativos',
      tone: AthleteHomeKpiTone.orange,
      flame: true,
    ),
    AthleteHomeKpi(
      label: 'Ranking',
      value: ranked ? '#${ranking.rank}' : '—',
      delta: ranked && points > 0
          ? '${NumberFormat.decimalPattern('pt_BR').format(points)} pts'
          : 'sem pontos',
      note: ranked && tournamentsCount > 0
          ? '$tournamentsCount ${tournamentsCount == 1 ? 'torneio' : 'torneios'}'
          : 'temporada',
      tone: AthleteHomeKpiTone.green,
    ),
  ];
}

/// Escala do gráfico com folga no topo (15%) e na base (25%). Série constante
/// (ex.: tudo zero) abre 1 de folga pra não dividir por zero.
({double min, double max}) chartScale(List<num> data) {
  if (data.isEmpty) return (min: 0, max: 1);
  var maxValue = data.first.toDouble();
  var minValue = data.first.toDouble();
  for (final value in data) {
    if (value > maxValue) maxValue = value.toDouble();
    if (value < minValue) minValue = value.toDouble();
  }
  final max = maxValue * 1.15;
  final min = minValue * 0.75;
  if (max == min) {
    return (min: min - (min > 0 ? 1 : 0), max: max + 1);
  }
  return (min: min, max: max);
}

/// Valores normalizados 0..1 (0 = base do gráfico, 1 = topo) pro painter.
List<double> chartNormalizedValues(List<num> data) {
  final scale = chartScale(data);
  final range = scale.max - scale.min;
  return [for (final value in data) (value.toDouble() - scale.min) / range];
}
