import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_announcements_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/followed_matches_providers.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_shell_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/live_stream/youtube_live_video.dart';

import 'focus_passe_fixtures.dart';

/// A arena do canvas "Passe": três quadras ao vivo, uma com câmera, e a fila.

const arenaStream = TournamentLiveStream(
  videoId: 'dQw4w9WgXcQ',
  courtId: 'central',
);
const arenaVideoKey = Key('video');

TournamentDetail arenaTournament({TournamentLiveStream? stream}) {
  final today = DateTime.now();
  return TournamentDetail(
    id: 't1',
    name: 'Open Goiânia Beach',
    location: 'Arena X',
    city: 'Goiânia',
    dateLabel: '',
    startDate: today,
    endDate: today,
    categories: const [TournamentGenderCat.m],
    format: TournamentFormat.dupla,
    priceLabel: r'R$ 90',
    priceValue: 90,
    spotsLeft: 10,
    spotsTotal: 32,
    status: TournamentListingStatus.live,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: 0,
    liveStream: stream,
    categoryOffers: const [
      TournamentCategoryOffer(id: 'cat', name: 'Masculino C', entryFee: 90),
      TournamentCategoryOffer(id: 'mix', name: 'Misto A', entryFee: 90),
      TournamentCategoryOffer(id: 'fem', name: 'Feminino B', entryFee: 90),
    ],
  );
}

/// Jogo de outras duplas; [a] vazio é lado a definir.
TournamentMatchCardViewModel arenaMatch(
  String id, {
  List<String> a = const ['Bruno', 'Dudu'],
  List<String> b = const ['Téo', 'Guga'],
  String? aTeamId,
  String category = 'cat',
  String matchType = 'Group',
  String poolId = 'A',
  String status = 'Scheduled',
  int number = 15,
  String? court,
  String courtId = '',
  DateTime? at,
  List<(int, int)> sets = const [],
  String? aDescription,
  List<String> kocTeamIds = const [],
}) => TournamentMatchCardViewModel(
  match: TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: category,
    round: 1,
    matchType: matchType,
    poolId: poolId,
    teamAId: a.isEmpty ? '' : aTeamId ?? 'a-$id',
    teamBId: b.isEmpty ? '' : 'b-$id',
    teamADescription: aDescription,
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: poolId.isNotEmpty,
    matchNumber: number,
    sets: [for (final s in sets) TournamentMatchSet(a: s.$1, b: s.$2)],
    currentSetIndex: sets.isEmpty ? null : sets.length - 1,
    scheduleTime: at?.toUtc(),
    courtName: court,
    courtId: courtId,
    kocTeamIds: kocTeamIds,
  ),
  teamA: duo(a),
  teamB: duo(b),
);

final liveCentral = arenaMatch(
  'central',
  a: const ['Duda', 'Theo'],
  b: const ['Mel', 'Raul'],
  category: 'mix',
  status: 'In Progress',
  court: 'Quadra Central',
  courtId: 'central',
  number: 11,
  sets: const [(21, 19), (7, 5)],
);
final liveCourt1 = arenaMatch(
  'q1',
  a: const ['Bia', 'Lara'],
  b: const ['Nina', 'Ju'],
  category: 'fem',
  status: 'In Progress',
  court: '1',
  courtId: 'q1',
  number: 10,
  sets: const [(18, 16)],
);
final liveCourt4 = arenaMatch(
  'q4',
  a: const ['Pedro', 'Iago'],
  b: const ['Vini', 'Otto'],
  status: 'In Progress',
  court: '4',
  courtId: 'q4',
  number: 12,
  sets: const [(21, 17), (9, 12)],
);

/// A fila do canvas: a do atleta, a de duplas definidas e a sem confronto.
List<TournamentMatchCardViewModel> arenaQueue() {
  final today = DateTime.now();
  final at = DateTime(today.year, today.month, today.day, 12, 10);
  return [
    passeMatch('mine', at: at, court: 'Quadra 3'),
    arenaMatch('s15', at: at, court: '1'),
    arenaMatch(
      's16',
      a: const [],
      b: const [],
      category: 'fem',
      matchType: 'knockout',
      poolId: '',
      number: 16,
      at: at.add(const Duration(minutes: 40)),
      court: '4',
    ),
  ];
}

Widget arenaApp(
  List<TournamentMatchCardViewModel> cards, {
  TournamentLiveStream? stream,
  Set<String> following = const {},
  Map<String, String> myTeams = const {'cat': myTeam},
  double textScale = 1,
  Widget Function(bool autoplay)? video,
  Stream<List<TournamentMatchCardViewModel>>? updates,
}) => ProviderScope(
  overrides: [
    tournamentDetailProvider(
      't1',
    ).overrideWith((ref) => Stream.value(arenaTournament(stream: stream))),
    tournamentMatchCardsProvider(
      't1',
    ).overrideWith((ref) => updates ?? Stream.value(cards)),
    tournamentUserTeamIdsByCategoryProvider(
      't1',
    ).overrideWith((ref) => Stream.value(myTeams)),
    tournamentAnnouncementsProvider(
      't1',
    ).overrideWith((ref) => Stream.value(const [])),
    myTournamentPredictionEntryProvider('t1').overrideWith((ref) async => null),
    for (final id in following)
      isFollowingMatchProvider(id).overrideWith((ref) => true),
    // O player real é uma WebView, que não existe no teste de widget.
    liveStreamVideoBuilderProvider.overrideWithValue(
      (context, {required videoId, required autoplay}) =>
          video?.call(autoplay) ??
          ColoredBox(
            key: arenaVideoKey,
            color: Colors.black,
            child: Text('vídeo${autoplay ? ' autoplay' : ''}'),
          ),
    ),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: true,
      ),
      child: child!,
    ),
    home: const FocusShellPage(
      tournamentId: 't1',
      initialSection: FocusSection.arena,
    ),
  ),
);

/// As fontes do app no teste de widget.
Future<void> loadArenaFonts() async {
  for (final (family, file) in const [
    ('Sora', 'Sora/Sora-Variable'),
    ('JetBrains Mono', 'JetBrainsMono/JetBrainsMono-ExtraBold'),
  ]) {
    final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
