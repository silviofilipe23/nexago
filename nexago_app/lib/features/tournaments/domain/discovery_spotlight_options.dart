/// Opções da folha de filtros e da busca, tiradas dos dados presentes.
library;

import '../../../core/sports/sport_catalog.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_discovery_helpers.dart';
import 'tournament_discovery_models.dart';

const int _dateShortcutCount = 3;
const int _maxPriceStops = 4;
const int _maxSuggestions = 6;
const int _maxSportSuggestions = 3;

/// Texto que o mapper grava quando o torneio não tem local.
const String _unknownVenue = 'Local a confirmar';

const List<String> _monthNames = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

/// Esportes presentes, na ordem do catálogo; os desconhecidos vêm no fim, por
/// ordem alfabética.
List<SpotlightOption<String>> discoverySportOptions({
  required List<DiscoveryTournament> tournaments,
  required List<DiscoveryLeague> leagues,
}) {
  final labels = <String, String>{};
  for (final raw in [
    ...tournaments.map((t) => t.sport),
    ...leagues.map((l) => l.sport),
  ]) {
    final key = discoverySportKey(raw);
    final label = SportCatalog.labelOf(raw);
    if (key.isEmpty || label == null) continue;
    labels.putIfAbsent(key, () => label);
  }
  final known = [
    for (final entry in kSportCatalog) discoverySportKey(entry.code),
  ];
  final unknown = labels.keys.where((k) => !known.contains(k)).toList()..sort();
  return [
    for (final key in [...known, ...unknown])
      if (labels[key] case final label?)
        SpotlightOption(value: key, label: label),
  ];
}

/// Os próximos três meses a partir do seguinte a [now]; valor = dia 1.
List<SpotlightOption<DateTime>> discoveryDateShortcuts(DateTime now) {
  final months = [
    for (var i = 1; i <= _dateShortcutCount; i++)
      DateTime(now.year, now.month + i),
  ];
  return [
    for (final month in months)
      SpotlightOption(value: month, label: _monthNames[month.month - 1]),
  ];
}

int _priceStep(double maxPrice) {
  if (maxPrice <= 200) return 10;
  return maxPrice <= 500 ? 50 : 100;
}

/// Até quatro tetos redondos que repartem os preços reais em partes parecidas.
List<double> discoveryPriceStops(List<DiscoveryTournament> tournaments) {
  final prices = [
    for (final t in tournaments)
      if (t.priceValue > 0) t.priceValue,
  ];
  if (prices.isEmpty) return const [];
  final step = _priceStep(prices.reduce((a, b) => a > b ? a : b));
  final rounded = {
    for (final p in prices) (p / step).ceil() * step.toDouble(),
  }.toList()
    ..sort();
  if (rounded.length <= _maxPriceStops) return rounded;
  return [
    for (var i = 1; i <= _maxPriceStops; i++)
      rounded[(rounded.length * i / _maxPriceStops).ceil() - 1],
  ];
}

/// Esportes presentes e, em seguida, arenas.
List<String> discoverySearchSuggestions({
  required List<DiscoveryTournament> tournaments,
  required List<DiscoveryLeague> leagues,
}) {
  final arenas = <String, String>{};
  for (final t in tournaments) {
    final name = t.location.trim();
    if (name.isEmpty || name == _unknownVenue) continue;
    arenas.putIfAbsent(SportCatalog.normalizeKey(name), () => name);
  }
  final sports = discoverySportOptions(
    tournaments: tournaments,
    leagues: leagues,
  ).map((o) => o.label);
  return {
    ...sports.take(_maxSportSuggestions),
    ...arenas.values,
    ...sports,
  }.take(_maxSuggestions).toList();
}
