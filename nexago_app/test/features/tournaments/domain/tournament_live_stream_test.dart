import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';

void main() {
  const id = 'dQw4w9WgXcQ';

  group('TournamentLiveStream.fromTournamentData', () {
    test('lê o espelho da live com quadra e início', () {
      final started = DateTime.utc(2026, 12, 3, 17, 5);
      final stream = TournamentLiveStream.fromTournamentData({
        'liveStream': {
          'provider': 'youtube',
          'videoId': id,
          'courtId': ' q1 ',
          'startedAt': Timestamp.fromDate(started),
        },
      });
      expect(stream?.videoId, id);
      expect(stream?.courtId, 'q1');
      // `Timestamp.toDate()` devolve hora local: compara o instante.
      expect(stream?.startedAt?.isAtSameMomentAs(started), isTrue);
    });

    test('sem quadra vale pro torneio inteiro', () {
      final stream = TournamentLiveStream.fromTournamentData({
        'liveStream': {'provider': 'youtube', 'videoId': id, 'courtId': null},
      });
      expect(stream?.courtId, isNull);
      expect(stream?.startedAt, isNull);
    });

    test('sem live ou fora do contrato vira null', () {
      expect(TournamentLiveStream.fromTournamentData({}), isNull);
      expect(
        TournamentLiveStream.fromTournamentData({'liveStream': 'x'}),
        isNull,
      );
      expect(
        TournamentLiveStream.fromTournamentData({
          'liveStream': {'provider': 'twitch', 'videoId': id},
        }),
        isNull,
      );
      expect(
        TournamentLiveStream.fromTournamentData({
          'liveStream': {
            'provider': 'youtube',
            'videoId': 'https://youtu.be/$id',
          },
        }),
        isNull,
      );
    });
  });

  group('showsCourt', () {
    test('live sem quadra mostra qualquer partida', () {
      const stream = TournamentLiveStream(videoId: id);
      expect(stream.showsCourt('q2'), isTrue);
      expect(stream.showsCourt(null), isTrue);
    });

    test('live presa a uma quadra só mostra as partidas dela', () {
      const stream = TournamentLiveStream(videoId: id, courtId: 'q1');
      expect(stream.showsCourt('q1'), isTrue);
      expect(stream.showsCourt('q2'), isFalse);
      expect(stream.showsCourt(''), isFalse);
    });
  });

  group('courtLabel', () {
    const matches = [
      (courtId: 'q1', courtName: null),
      (courtId: 'q1', courtName: 'Quadra Central'),
      (courtId: 'q2', courtName: 'Quadra 2'),
    ];

    test('nome da quadra da live pela primeira partida que o traz', () {
      const stream = TournamentLiveStream(videoId: id, courtId: 'q1');
      expect(stream.courtLabel(matches), 'Quadra Central');
    });

    test('torneio inteiro ou quadra sem partida: sem legenda', () {
      expect(const TournamentLiveStream(videoId: id).courtLabel(matches), '');
      expect(
        const TournamentLiveStream(videoId: id, courtId: 'q9')
            .courtLabel(matches),
        '',
      );
    });
  });

  test('abrir no YouTube aponta pro vídeo', () {
    expect(
      const TournamentLiveStream(videoId: id).watchUri.toString(),
      'https://www.youtube.com/watch?v=$id',
    );
  });

  test('isVideoId', () {
    expect(TournamentLiveStream.isVideoId(id), isTrue);
    expect(TournamentLiveStream.isVideoId('curto'), isFalse);
    expect(TournamentLiveStream.isVideoId('dQw4w9WgXc"'), isFalse);
  });
}
