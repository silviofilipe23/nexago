/// Textos, tons e vagas da tela "Torneios e ligas" (Palco). Funções puras; o
/// relógio sempre entra por parâmetro.
library;

import 'package:intl/intl.dart';

import '../../athlete/domain/athlete_profile_options.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_category_spots.dart';
import 'tournament_discovery_helpers.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';

const int _maxCategoryBars = 3;

typedef SpotlightDate = ({String big, String month});
typedef SpotlightStatus = ({String label, SpotlightTone tone});

const SpotlightStatus spotlightEnrolledStatus = (
  label: 'Inscrito',
  tone: SpotlightTone.brand,
);

String joinSpotlightParts(Iterable<String?> parts) => [
      for (final part in parts)
        if (part != null && part.trim().isNotEmpty) part.trim(),
    ].join(' · ');

String? blankToNull(String? raw) {
  final value = raw?.trim() ?? '';
  return value.isEmpty ? null : value;
}

// ── Situação ────────────────────────────────────────────────────────────────

bool isSpotlightLive(DiscoveryTournament t) =>
    !isTournamentTerminal(t.status) &&
    (t.status == TournamentListingStatus.live || t.liveMatchesNow > 0);

/// Já passou: concluído, ou com o último dia para trás. Ao vivo nunca passou.
bool isSpotlightPast(DiscoveryTournament t, DateTime now) =>
    !isSpotlightLive(t) &&
    isPastDiscoveryTournament(t, tournamentEventDateLocal(now));

/// Status aberto, mas com a abertura das inscrições ainda no futuro.
bool isSpotlightOpeningSoon(DiscoveryTournament t, DateTime now) =>
    canRegisterForTournament(t.status) &&
    tournamentRegistrationNotYetOpen(t.registrationOpensAt, now: now);

bool canRegisterOnSpotlight(DiscoveryTournament t, DateTime now) =>
    canRegisterForTournament(t.status) && !isSpotlightOpeningSoon(t, now);

SpotlightTone _statusTone(TournamentListingStatus status) => switch (status) {
      TournamentListingStatus.open => SpotlightTone.win,
      TournamentListingStatus.bracketsReady => SpotlightTone.brand,
      TournamentListingStatus.almostFull => SpotlightTone.pending,
      TournamentListingStatus.live => SpotlightTone.live,
      TournamentListingStatus.scheduled ||
      TournamentListingStatus.completed ||
      TournamentListingStatus.ended =>
        SpotlightTone.muted,
    };

SpotlightStatus tournamentSpotlightStatus(DiscoveryTournament t, DateTime now) {
  final openingSoon = isSpotlightOpeningSoon(t, now);
  return (
    label: tournamentStatusLabelFromRaw(
      status: t.status,
      registrationNotYetOpen: openingSoon,
    ),
    tone: openingSoon ? SpotlightTone.muted : _statusTone(t.status),
  );
}

/// "Abrem em 05/01 às 12:00"; nulo quando as inscrições não são futuras.
String? spotlightOpensNote(DiscoveryTournament t, DateTime now) {
  final opensAt = t.registrationOpensAt;
  if (opensAt == null || !isSpotlightOpeningSoon(t, now)) return null;
  return tournamentRegistrationOpensLabel(
    opensAt,
  ).replaceFirst('Inscrições abrem', 'Abrem');
}

// ── Datas ───────────────────────────────────────────────────────────────────

DateTime _lastDay(DiscoveryTournament t) =>
    tournamentEventDateLocal(t.endDate ?? t.startDate);

/// "17–18" + "JAN"; quando cruza o mês, só o dia de início.
SpotlightDate tournamentSpotlightDate(DiscoveryTournament t) {
  final start = tournamentEventDateLocal(t.startDate);
  final end = _lastDay(t);
  final isRange =
      end.isAfter(start) && end.year == start.year && end.month == start.month;
  return (
    big: isRange ? '${start.day}–${end.day}' : '${start.day}',
    month: tournamentShortMonth(start.month).toUpperCase(),
  );
}

/// Dias de calendário, imune a horário de verão.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
      to.year,
      to.month,
      to.day,
    ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String liveMatchesLabel(int count) =>
    count == 1 ? '1 jogo ao vivo' : '$count jogos ao vivo';

String? tournamentSpotlightCountdown(DiscoveryTournament t, DateTime now) {
  if (isTournamentTerminal(t.status)) return null;
  if (t.liveMatchesNow > 0) return liveMatchesLabel(t.liveMatchesNow);
  final today = tournamentEventDateLocal(now);
  if (_lastDay(t).isBefore(today)) return null;
  final days = _daysBetween(today, tournamentEventDateLocal(t.startDate));
  if (days <= 0) return 'hoje';
  return days == 1 ? 'amanhã' : 'em $days dias';
}

// ── Preço ───────────────────────────────────────────────────────────────────

final NumberFormat _wholeReais = NumberFormat('#,##0', 'pt_BR');
final NumberFormat _reaisWithCents = NumberFormat('#,##0.00', 'pt_BR');

/// "gratuito" ou "[prefix] R$ 120" (centavos só quando existem).
String spotlightPriceLabel(double price, {required String prefix}) {
  if (price <= 0) return 'gratuito';
  final isWhole = price == price.roundToDouble();
  final value = (isWhole ? _wholeReais : _reaisWithCents).format(price);
  return '$prefix R\$ $value';
}

// ── Vagas ───────────────────────────────────────────────────────────────────

typedef SpotlightOccupancy = ({int used, int total});

List<TournamentCategoryOffer> _offersWithCapacity(DiscoveryTournament t) => [
      for (final offer in t.categoryOffers)
        if (categoryMaxTeams(offer) > 0) offer,
    ];

int _enrolledIn(TournamentCategoryOffer offer, Map<String, int>? counts) =>
    categoryEnrolledCount(
      offer,
      inscriptionCount: resolveInscriptionCountForOffer(
        counts ?? const {},
        offer,
        countsResolved: counts != null,
      ),
    );

int _sumCounts(Map<String, int> counts) =>
    counts.values.fold(0, (sum, count) => sum + count);

/// Ocupação do torneio. Com categorias, soma as categorias: o `spotsLeft` do
/// torneio é o da categoria MAIS cheia, não o total.
SpotlightOccupancy tournamentSpotlightOccupancy(
  DiscoveryTournament t, {
  Map<String, int>? inscriptionCounts,
}) {
  final offers = _offersWithCapacity(t);
  if (offers.isNotEmpty) {
    return (
      used: offers.fold(0, (sum, o) => sum + _enrolledIn(o, inscriptionCounts)),
      total: offers.fold(0, (sum, o) => sum + categoryMaxTeams(o)),
    );
  }
  final total = t.spotsTotal < 0 ? 0 : t.spotsTotal;
  final used = switch (inscriptionCounts) {
    final counts? => _sumCounts(counts).clamp(0, total),
    null when t.categoryOffers.isEmpty => categorySpotsEnrolledCount(
        t.spotsLeft,
        total,
      ),
    null => t.enrolledCount.clamp(0, total),
  };
  return (used: used, total: total);
}

double spotlightFill(SpotlightOccupancy o) =>
    o.total <= 0 ? 0 : (o.used / o.total).clamp(0.0, 1.0);

SpotlightTone spotlightFillTone(SpotlightOccupancy o) =>
    switch (categorySpotsVisualStatus(
      spotsLeft: o.total - o.used,
      spotsTotal: o.total,
    )) {
      CategorySpotsVisualStatus.full => SpotlightTone.muted,
      CategorySpotsVisualStatus.almostFull => SpotlightTone.pending,
      CategorySpotsVisualStatus.available => SpotlightTone.win,
    };

String _unitLabel(DiscoveryTournament t, int count) {
  final offers = t.categoryOffers;
  if (offers.isNotEmpty && offers.every((o) => o.isTeamCategory)) {
    return count == 1 ? 'equipe' : 'equipes';
  }
  if (t.format == TournamentFormat.individual) {
    return count == 1 ? 'atleta' : 'atletas';
  }
  return count == 1 ? 'dupla' : 'duplas';
}

/// "Intermediário 1" a partir do rótulo ou do código (`intermediario_1`).
String? _levelLabel(String raw) {
  final value = blankToNull(raw);
  if (value == null) return null;
  final rank =
      value.contains('_') ? AthleteProfileOptions.levelRank(value) : null;
  if (rank != null) return AthleteProfileOptions.levels[rank];
  return value[0].toUpperCase() + value.substring(1);
}

List<SpotlightCapacityBar> _categoryBars(
  List<TournamentCategoryOffer> offers,
  Map<String, int>? counts,
) {
  final titles = [for (final o in offers) categoryOfferDisplayName(o)];
  return [
    for (final (i, offer) in offers.take(_maxCategoryBars).indexed)
      _categoryBar(
        offer,
        counts,
        title: titles[i],
        isTitleRepeated: titles.where((t) => t == titles[i]).length > 1,
      ),
  ];
}

SpotlightCapacityBar _categoryBar(
  TournamentCategoryOffer offer,
  Map<String, int>? counts, {
  required String title,
  required bool isTitleRepeated,
}) {
  final occupancy = (
    used: _enrolledIn(offer, counts),
    total: categoryMaxTeams(offer),
  );
  return SpotlightCapacityBar(
    fill: spotlightFill(occupancy),
    tone: spotlightFillTone(occupancy),
    title: title,
    subtitle: _levelLabel(offer.level) ?? (isTitleRepeated ? offer.name : null),
    valueLabel: '${occupancy.used}/${occupancy.total}',
  );
}

/// Inscritos do torneio concluído; 0 = o dado não veio.
int spotlightEnrolledEntries(
  DiscoveryTournament t, {
  Map<String, int>? inscriptionCounts,
}) {
  final fromOffers = tournamentEnrolledEntries(
    offers: t.categoryOffers,
    counts: inscriptionCounts ?? const {},
    countsResolved: inscriptionCounts != null,
    fallbackEnrolled: _sumCounts(inscriptionCounts ?? const {}),
  );
  return fromOffers > 0 ? fromOffers : t.enrolledCount;
}

/// Bloco de vagas do painel.
///
/// [inscriptionCounts] é a contagem viva por categoria
/// (`tournamentCategoryEnrollmentCountsProvider`). Sem ela valem os contadores
/// do documento, que o servidor não mantém.
SpotlightCapacity tournamentSpotlightCapacity(
  DiscoveryTournament t, {
  required DateTime now,
  Map<String, int>? inscriptionCounts,
}) {
  if (isTournamentTerminal(t.status)) {
    final entries = spotlightEnrolledEntries(
      t,
      inscriptionCounts: inscriptionCounts,
    );
    return SpotlightCapacity(
      label: 'INSCRITOS',
      valueLabel: entries > 0 ? '$entries ${_unitLabel(t, entries)}' : '',
    );
  }
  final occupancy = tournamentSpotlightOccupancy(
    t,
    inscriptionCounts: inscriptionCounts,
  );
  final offers = _offersWithCapacity(t);
  final hidden = offers.length - _maxCategoryBars;
  return SpotlightCapacity(
    label: offers.isEmpty ? 'VAGAS' : 'VAGAS POR CATEGORIA',
    valueLabel: _occupancyLabel(t, occupancy, now),
    bars: offers.isNotEmpty
        ? _categoryBars(offers, inscriptionCounts)
        : [
            if (occupancy.total > 0)
              SpotlightCapacityBar(
                fill: spotlightFill(occupancy),
                tone: spotlightFillTone(occupancy),
              ),
          ],
    moreLabel: hidden > 0
        ? '+$hidden ${hidden == 1 ? 'categoria' : 'categorias'}'
        : null,
  );
}

String _occupancyLabel(
  DiscoveryTournament t,
  SpotlightOccupancy o,
  DateTime now,
) {
  if (o.total <= 0) return '';
  if (o.used == 0 && isSpotlightOpeningSoon(t, now)) {
    return o.total == 1 ? '1 vaga' : '${o.total} vagas';
  }
  return '${o.used}/${o.total} ${_unitLabel(t, o.total)}';
}
