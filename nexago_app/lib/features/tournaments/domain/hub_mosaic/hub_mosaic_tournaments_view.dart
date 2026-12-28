import 'package:flutter/foundation.dart';
import 'package:nexago_app/core/sports/sport_catalog.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_format.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_labels.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_listing_status.dart';

/// Textos que o mapeador do torneio põe no lugar de dado ausente. Repetidos
/// aqui porque lá são literais: na peça, "a confirmar" não ocupa espaço.
const String _unknownDate = 'Data a confirmar';
const String _unknownVenue = 'Local a confirmar';
const String _unknownCity = 'Cidade a confirmar';

/// O que a peça "Torneios e ligas" do Hub mostra. Função pura dos torneios já
/// carregados; o relógio entra por parâmetro.
@immutable
class HubMosaicTournamentsView {
  const HubMosaicTournamentsView({
    required this.isLoading,
    required this.openCount,
    required this.liveMatches,
    required this.message,
    required this.items,
    this.onlyLiveTournamentId,
  });

  /// [tournaments] nulo = a lista ainda não chegou ([isLoading]) ou falhou:
  /// a peça fica com o texto padrão em vez de afirmar "nada aberto".
  factory HubMosaicTournamentsView.from({
    required List<DiscoveryTournament>? tournaments,
    required List<DiscoveryTournament> preview,
    required bool isLoading,
    required DateTime now,
  }) {
    if (tournaments == null) {
      return HubMosaicTournamentsView(
        isLoading: isLoading,
        openCount: 0,
        liveMatches: 0,
        message: competeHubTournamentsFallbackDescription,
        items: const [],
      );
    }
    final stats = computeDiscoveryLiveStats(tournaments);
    final playing = tournaments.where((t) => t.liveMatchesNow > 0).toList();
    return HubMosaicTournamentsView(
      isLoading: false,
      openCount: stats.openRegistrations,
      liveMatches: stats.matchesLiveNow,
      message: competeHubTournamentsIdleDescription,
      items: [
        for (final t in preview) HubMosaicTournamentItem.from(t, now: now),
      ],
      onlyLiveTournamentId: playing.length == 1 ? playing.single.id : null,
    );
  }

  final bool isLoading;

  /// Torneios com inscrições abertas; 0 = a peça mostra [message].
  final int openCount;
  final int liveMatches;

  /// Frase no lugar do número quando não há inscrição aberta.
  final String message;
  final List<HubMosaicTournamentItem> items;

  /// O torneio dos jogos ao vivo, quando é um só: o atalho "Ao vivo agora"
  /// tem para onde ir.
  final String? onlyLiveTournamentId;

  bool get hasOpen => openCount > 0;
  bool get hasLive => liveMatches > 0;

  String get liveLabel => liveMatchesLabel(liveMatches);

  /// "2 ao vivo", onde [liveLabel] não cabe.
  String get liveLabelShort => '$liveMatches ao vivo';

  /// "2 jogos", à direita do atalho "Ao vivo agora".
  String get liveMatchesShort =>
      liveMatches == 1 ? '1 jogo' : '$liveMatches jogos';

  String get semanticsLabel {
    final facts = [
      if (hasOpen) '$openCount com inscrições abertas',
      if (hasLive) liveLabel,
    ];
    final text = facts.isEmpty ? message : facts.join(', ');
    return 'Torneios e ligas. $text';
  }
}

/// Um torneio da faixa que desliza dentro da peça.
@immutable
class HubMosaicTournamentItem {
  const HubMosaicTournamentItem({
    required this.id,
    required this.name,
    required this.eyebrow,
    required this.meta,
    required this.isLive,
  });

  factory HubMosaicTournamentItem.from(
    DiscoveryTournament t, {
    required DateTime now,
  }) {
    final isLive = isSpotlightLive(t);
    final sport = SportCatalog.labelOf(t.sport);
    // A prévia completa com torneios que já passaram: sem dizer, a data
    // antiga leria como a próxima.
    final status = isLive
        ? 'Ao vivo'
        : isSpotlightPast(t, now)
            ? 'Encerrado'
            : null;
    final eyebrow = joinSpotlightParts([status, sport]);
    final meta = joinSpotlightParts([
      hubMosaicTournamentDates(t, now: now),
      _place(t),
    ]);
    return HubMosaicTournamentItem(
      id: t.id,
      name: t.name,
      eyebrow: eyebrow.isEmpty ? 'TORNEIO' : eyebrow.toUpperCase(),
      meta: meta,
      isLive: isLive,
    );
  }

  final String id;
  final String name;

  /// "AO VIVO · VÔLEI DE PRAIA" ou "BEACH TENNIS".
  final String eyebrow;

  /// "19–20 dez · Arena CFC". Só o que o torneio tem.
  final String meta;
  final bool isLive;
}

/// "Hoje", "Hoje e amanhã", "Até 28 dez", "19–20 dez" ou "30 jan – 2 fev".
String hubMosaicTournamentDates(
  DiscoveryTournament t, {
  required DateTime now,
}) {
  // Sem data no documento, `startDate` vem com a hora atual: viraria "Hoje".
  if (t.dateLabel.trim() == _unknownDate) return _unknownDate;

  final start = tournamentEventDateLocal(t.startDate);
  final last = tournamentEventDateLocal(t.endDate ?? t.startDate);
  final end = last.isBefore(start) ? start : last;
  final today = tournamentEventDateLocal(now);

  final isHappening = !isTournamentTerminal(t.status) &&
      !today.isBefore(start) &&
      !today.isAfter(end);
  if (isHappening) {
    if (end == today) return 'Hoje';
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    return end == tomorrow ? 'Hoje e amanhã' : 'Até ${_dayMonth(end)}';
  }

  if (start == end) return _dayMonth(start);
  if (start.year == end.year && start.month == end.month) {
    return '${start.day}–${_dayMonth(end)}';
  }
  return '${_dayMonth(start)} – ${_dayMonth(end)}';
}

String _dayMonth(DateTime day) =>
    '${day.day} ${tournamentShortMonth(day.month)}';

/// O local; sem ele, a cidade.
String? _place(DiscoveryTournament t) {
  final venue = blankToNull(t.location);
  if (venue != null && venue != _unknownVenue) return venue;
  final city = blankToNull(t.city);
  return city == _unknownCity ? null : city;
}
