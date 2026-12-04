import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_match_card.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/presentation/public_match_live_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/live_stream/tournament_live_stream_player.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/live_stream/youtube_live_video.dart';

TournamentDetail _tournament({TournamentLiveStream? liveStream}) {
  final today = DateTime.now();
  return TournamentDetail(
    liveStream: liveStream,
    id: 't1',
    name: 'Copa Teste',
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
    liveMatchesNow: 1,
    categoryOffers: const [
      TournamentCategoryOffer(id: 'cat-a', name: 'Misto B', entryFee: 90),
    ],
  );
}

TournamentMatchCardViewModel _liveCard({
  String status = 'In Progress',
  String courtId = 'q1',
}) {
  const teamA = TournamentMatchCardTeamViewModel(
    displayName: 'Ana & Bia',
    players: [
      TournamentMatchCardPlayerViewModel(
        initials: 'AB',
        avatarColor: Color(0xFF00FF88),
      ),
    ],
  );
  const teamB = TournamentMatchCardTeamViewModel(
    displayName: 'Carla & Duda',
    players: [
      TournamentMatchCardPlayerViewModel(
        initials: 'CD',
        avatarColor: Color(0xFFFF0088),
      ),
    ],
  );
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: 'm1',
      tournamentId: 't1',
      categoryId: 'cat-a',
      round: 1,
      matchType: 'WB',
      poolId: '',
      teamAId: 'team-a',
      teamBId: 'team-b',
      status: status,
      resultA: '1',
      resultB: '0',
      isGroupMatch: false,
      matchNumber: 3,
      courtName: '3',
      courtId: courtId,
    ),
    teamA: teamA,
    teamB: teamB,
  );
}

const _videoKey = Key('fake-live-video');

Widget _app({
  TournamentLiveStream? liveStream,
  TournamentMatchCardViewModel? card,
}) {
  return ProviderScope(
    overrides: [
      tournamentDetailProvider('t1').overrideWith(
        (ref) => Stream.value(_tournament(liveStream: liveStream)),
      ),
      organizerMatchCardsByIdProvider('t1')
          .overrideWith((ref) => Stream.value({'m1': card ?? _liveCard()})),
      // O player real é uma WebView, que não existe no teste de widget.
      liveStreamVideoBuilderProvider.overrideWithValue(
        (context, {required videoId, required autoplay}) => Text(
          'vídeo $videoId${autoplay ? ' autoplay' : ''}',
          key: _videoKey,
        ),
      ),
    ],
    child: MaterialApp(
      // O ponto do "ao vivo" pulsa em laço infinito; este é o mesmo caminho
      // que o aparelho com "reduzir movimento" percorre.
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: const PublicMatchLivePage(tournamentId: 't1', matchId: 'm1'),
      ),
    ),
  );
}

const _live = TournamentLiveStream(videoId: 'dQw4w9WgXcQ', courtId: 'q1');

void main() {
  testWidgets(
    'mostra o nome do torneio, o card de partida compartilhado e as duplas',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Copa Teste'), findsOneWidget);
      expect(find.byType(FocusMatchCard), findsOneWidget);
      expect(find.textContaining('MISTO B'), findsOneWidget);
      expect(find.text('Ana & Bia'), findsOneWidget);
      expect(find.text('Carla & Duda'), findsOneWidget);
    },
  );

  group('live do YouTube', () {
    testWidgets('sem live: só o placar, sem player nem "Esconder placar"',
        (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.byType(TournamentLiveStreamPlayer), findsNothing);
      expect(find.byKey(_videoKey), findsNothing);
      expect(find.text('Esconder placar'), findsNothing);
      expect(find.byType(FocusMatchCard), findsOneWidget);
    });

    testWidgets(
        'partida ao vivo na quadra da câmera: vídeo com autoplay acima do '
        'placar, selo e "Abrir no YouTube"', (tester) async {
      await tester.pumpWidget(_app(liveStream: _live));
      await tester.pumpAndSettle();

      expect(find.text('vídeo dQw4w9WgXcQ autoplay'), findsOneWidget);
      expect(find.text('AO VIVO'), findsWidgets);
      expect(find.text('Abrir no YouTube'), findsOneWidget);
      expect(find.byType(FocusMatchCard), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(_videoKey)).dy,
        lessThan(tester.getTopLeft(find.byType(FocusMatchCard)).dy),
      );
    });

    testWidgets('"Esconder placar" tira o card e volta com ele',
        (tester) async {
      await tester.pumpWidget(_app(liveStream: _live));
      await tester.pumpAndSettle();

      // A tela de teste é 800×600: o vídeo 16:9 empurra o switch pra baixo.
      await tester.ensureVisible(find.text('Esconder placar'));
      await tester.tap(find.text('Esconder placar'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusMatchCard), findsNothing);
      expect(
        find.text('Placar escondido para não adiantar o vídeo.'),
        findsOneWidget,
      );
      expect(find.byKey(_videoKey), findsOneWidget);

      await tester.ensureVisible(find.text('Esconder placar'));
      await tester.tap(find.text('Esconder placar'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusMatchCard), findsOneWidget);
    });

    testWidgets('live de outra quadra não toca nesta partida', (tester) async {
      await tester.pumpWidget(
        _app(liveStream: _live, card: _liveCard(courtId: 'q2')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(_videoKey), findsNothing);
      expect(find.byType(FocusMatchCard), findsOneWidget);
    });

    testWidgets('partida encerrada não toca a live (a câmera já é outro jogo)',
        (tester) async {
      await tester.pumpWidget(
        _app(liveStream: _live, card: _liveCard(status: 'Completed')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(_videoKey), findsNothing);
    });

    testWidgets('live do torneio inteiro toca em qualquer quadra',
        (tester) async {
      await tester.pumpWidget(
        _app(
          liveStream: const TournamentLiveStream(videoId: 'dQw4w9WgXcQ'),
          card: _liveCard(courtId: 'q7'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(_videoKey), findsOneWidget);
    });
  });
}
