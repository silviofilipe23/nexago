import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../tournaments/domain/tournament_discovery_labels.dart';
import '../../../../tournaments/domain/tournament_discovery_models.dart';
import '../../../../tournaments/domain/tournament_listing_status.dart';
import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_row.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../../../domain/athlete_home_competitions_logic.dart';
import 'home_pile_shelf_data.dart';

/// Textos da prateleira: rótulos das abas, a linha de quando ela está
/// recolhida e o que cada torneio ou liga diz no cartão.

/// Sem jogo rolando, "Ao vivo" seria mentira: a aba diz só que ele segue.
String homePileShelfTabLabel(HomePileShelfTab tab, {required bool hasLive}) =>
    switch (tab) {
      HomePileShelfTab.live => hasLive ? 'Ao vivo' : 'Seguindo',
      HomePileShelfTab.tournaments => 'Torneios',
      HomePileShelfTab.forYou => 'Pra você',
      HomePileShelfTab.read => 'Ler',
    };

enum HomePileShelfTone { live, open, scarce, neutral }

/// O placar da linha recolhida; os nomes encolhem, os pontos nunca.
typedef HomePileShelfScore = ({
  String a,
  String pointsA,
  String pointsB,
  String b,
});

/// A linha da prateleira recolhida.
@immutable
class HomePileShelfPeekLine {
  const HomePileShelfPeekLine({
    required this.eyebrow,
    required this.title,
    this.tone = HomePileShelfTone.neutral,
    this.score,
    this.isLoading = false,
  });

  final String eyebrow;
  final String title;
  final HomePileShelfTone tone;
  final HomePileShelfScore? score;
  final bool isLoading;

  String get spoken => isLoading ? eyebrow : '$eyebrow, $title';
}

/// O que mais interessa agora: jogo ao vivo, inscrições abertas e, na falta
/// dos dois, o começo da primeira aba.
HomePileShelfPeekLine homePileShelfPeekLine(HomePileShelfContent content) {
  final live = content.matches.where((m) => m.isLive).firstOrNull;
  if (live != null) return _livePeek(live);

  final open = content.competitions.where(_isOpen).toList();
  if (open.isNotEmpty) {
    return HomePileShelfPeekLine(
      eyebrow: 'Inscrições abertas',
      title: _andMore(open.first.title, open.length - 1),
      tone: HomePileShelfTone.open,
    );
  }
  return _firstTabPeek(content);
}

HomePileShelfPeekLine _livePeek(HomePileShelfMatch match) {
  final row = buildTournamentMatchRow(viewModel: match.viewModel);
  final a = homePileShelfSideName(row.sideA);
  final b = homePileShelfSideName(row.sideB);
  return HomePileShelfPeekLine(
    eyebrow: [
      'Ao vivo',
      match.tournamentName,
      homePileShelfSetLabel(match.viewModel.match),
    ].where((part) => part.isNotEmpty).join(', '),
    title: '$a ${row.sideA.score}, $b ${row.sideB.score}',
    tone: HomePileShelfTone.live,
    score: (a: a, pointsA: row.sideA.score, pointsB: row.sideB.score, b: b),
  );
}

HomePileShelfPeekLine _firstTabPeek(HomePileShelfContent content) {
  final match = content.matches.firstOrNull;
  if (match != null) {
    final row = buildTournamentMatchRow(viewModel: match.viewModel);
    final when = homePileShelfMatchWhen(match.viewModel.match);
    return HomePileShelfPeekLine(
      eyebrow: [
        'Seguindo',
        when.day,
        when.time,
      ].where((part) => part.isNotEmpty).join(', '),
      title:
          '${homePileShelfSideName(row.sideA)} × '
          '${homePileShelfSideName(row.sideB)}',
    );
  }
  final competitions = content.competitions;
  if (competitions.isNotEmpty) {
    return HomePileShelfPeekLine(
      eyebrow: 'Torneios e ligas',
      title: _andMore(competitions.first.title, competitions.length - 1),
    );
  }
  final forYou = _forYouTitle(content);
  if (forYou != null) {
    return HomePileShelfPeekLine(eyebrow: 'Pra você', title: forYou);
  }
  final post = content.posts.firstOrNull;
  if (post != null) {
    return HomePileShelfPeekLine(eyebrow: 'Do blog', title: post.title);
  }
  return HomePileShelfPeekLine(
    eyebrow: 'Torneios e ligas',
    title: 'Não deu para carregar',
    isLoading: content.competitionsLoad == HomePileShelfLoad.loading,
  );
}

String? _forYouTitle(HomePileShelfContent content) {
  final gift = content.gift;
  if (gift != null) return homePileShelfGiftTitle(gift.title);
  final year = content.recapYear;
  if (year != null) return 'Seu $year na areia';
  if (content.news.isNotEmpty) return content.news.first.title;
  return content.showsPlus ? 'nexaGO+' : null;
}

String homePileShelfGiftTitle(String title) =>
    title.isEmpty ? 'Feliz aniversário!' : title;

String _andMore(String first, int others) =>
    others <= 0 ? first : '$first e mais $others';

bool _isOpen(AthleteHomeCompetitionItem item) =>
    item is AthleteHomeTournamentItem &&
    canRegisterForTournament(item.tournament.status) &&
    !tournamentRegistrationNotYetOpen(item.tournament.registrationOpensAt);

/// O resto do que há dentro, à direita da linha recolhida, em até duas
/// linhas. O ao vivo sai quando já é a linha.
List<String> homePileShelfPeekLabels(HomePileShelfContent content) {
  final labels = [
    for (final tab in content.tabs)
      if (tab != HomePileShelfTab.live || !content.hasLive)
        homePileShelfTabLabel(tab, hasLive: content.hasLive),
  ];
  if (labels.length < 2) return labels;
  final first = labels.length ~/ 2;
  return [labels.take(first).join(' · '), labels.skip(first).join(' · ')];
}

String homePileShelfSideName(TournamentMatchRowSide side) {
  final name = side.name.trim();
  return name.isEmpty ? 'A definir' : name;
}

/// "2º set", ou vazio entre um set e outro.
String homePileShelfSetLabel(TournamentMatch match) {
  final live = matchLiveCurrentSet(match);
  return live == null || live.setNumber <= 0 ? '' : '${live.setNumber}º set';
}

/// Dia e hora do jogo agendado: ("Hoje", "15:10"), ("24/10", "15:10") ou
/// ("Horário a definir", "").
({String day, String time}) homePileShelfMatchWhen(TournamentMatch match) {
  final label = matchTimeLabelForCard(match);
  if (label.isEmpty) return (day: 'Horário a definir', time: '');
  final parts = label.split(' · ');
  return parts.length < 2
      ? (day: 'Hoje', time: label)
      : (day: parts.first, time: parts.last);
}

/// O que o cartão de torneio ou liga diz sobre a capa.
typedef HomePileShelfCompetitionCopy = ({
  String status,
  HomePileShelfTone tone,
  String when,
  String where,
});

HomePileShelfCompetitionCopy homePileShelfCompetitionCopy(
  AthleteHomeCompetitionItem item,
) => switch (item) {
  AthleteHomeTournamentItem() => _tournamentCopy(item),
  AthleteHomeLeagueItem() => _leagueCopy(item),
};

HomePileShelfCompetitionCopy _tournamentCopy(AthleteHomeTournamentItem item) {
  final t = item.tournament;
  final spots = _isOpen(item) ? item.spotsBadge : null;
  final label = tournamentStatusLabelFromRaw(
    status: t.status,
    registrationNotYetOpen: tournamentRegistrationNotYetOpen(
      t.registrationOpensAt,
    ),
  );
  final price = item.priceLabel;
  return (
    status: switch (spots) {
      null => label,
      AthleteHomeSpotsBadge(scarce: true) => '${spots.label} vagas',
      _ => '$label, ${spots.label}',
    },
    tone: switch (t.status) {
      TournamentListingStatus.live => HomePileShelfTone.live,
      _ when spots?.scarce ?? false => HomePileShelfTone.scarce,
      _ when _isOpen(item) => HomePileShelfTone.open,
      _ => HomePileShelfTone.neutral,
    },
    when: _join([
      SportCatalog.labelOf(t.sport),
      homePileShelfDates(t.startDate, t.endDate),
    ]),
    where: _join([t.city, price == null ? null : '$price${item.priceUnit}']),
  );
}

HomePileShelfCompetitionCopy _leagueCopy(AthleteHomeLeagueItem item) {
  final league = item.league;
  final today = tournamentEventDateLocal(DateTime.now());
  final next = tournamentEventDateLocal(item.sortDate);
  return (
    status: league.isLadder ? 'Liga em escada' : 'Liga',
    tone: HomePileShelfTone.neutral,
    // Temporada já em curso sem próxima etapa: a data passada só confundiria.
    when: _join([
      SportCatalog.labelOf(league.sport),
      next.isBefore(today)
          ? league.seasonLabel
          : homePileShelfDates(item.sortDate, null),
    ]),
    where: league.city?.trim() ?? '',
  );
}

String _join(List<String?> parts) =>
    parts.map((p) => p?.trim() ?? '').where((p) => p.isNotEmpty).join(', ');

/// "30 jan", "23 e 24 jan", "23 a 26 jan" ou "30 jan a 2 fev".
String homePileShelfDates(DateTime start, DateTime? end) {
  final first = tournamentEventDateLocal(start);
  final last = end == null ? first : tournamentEventDateLocal(end);
  final month = DateFormat('MMM', 'pt_BR');
  String full(DateTime d) => '${d.day} ${month.format(d).replaceAll('.', '')}';

  final days = DateTime.utc(
    last.year,
    last.month,
    last.day,
  ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
  if (days <= 0) return full(first);
  if (first.month != last.month) return '${full(first)} a ${full(last)}';
  return '${first.day} ${days == 1 ? 'e' : 'a'} ${full(last)}';
}
