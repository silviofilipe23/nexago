import 'package:cloud_firestore/cloud_firestore.dart';

/// Live do YouTube do torneio, como o app lê: o espelho `tournaments/{id}.liveStream` que a CF
/// `onTournamentLiveStreamWritten` grava quando a mídia põe a live no ar no painel (tela
/// Transmissão). Ausente = sem live. Só o id do vídeo chega aqui — o player monta o embed, então
/// nenhum endereço vindo do banco vira página dentro do app.
///
/// Mesmo contrato de `frontend/shared/live-stream/tournament-live-stream.ts`.
class TournamentLiveStream {
  const TournamentLiveStream({
    required this.videoId,
    this.courtId,
    this.startedAt,
  });

  final String videoId;

  /// Quadra transmitida. `null` = a live vale pro torneio inteiro.
  final String? courtId;
  final DateTime? startedAt;

  static final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static bool isVideoId(String value) => _videoIdPattern.hasMatch(value);

  /// Lê `liveStream` do doc do torneio; qualquer coisa fora do contrato vira "sem live".
  static TournamentLiveStream? fromTournamentData(Map<String, dynamic> data) {
    final raw = data['liveStream'];
    if (raw is! Map) return null;
    if (raw['provider'] != 'youtube') return null;
    final videoId = raw['videoId'];
    if (videoId is! String || !isVideoId(videoId)) return null;
    final court = raw['courtId'];
    final courtId =
        court is String && court.trim().isNotEmpty ? court.trim() : null;
    final started = raw['startedAt'];
    return TournamentLiveStream(
      videoId: videoId,
      courtId: courtId,
      startedAt: started is Timestamp ? started.toDate() : null,
    );
  }

  /// A live mostra esta partida? Sem quadra vale pra qualquer uma; com quadra, só pras dela —
  /// senão o jogo da Quadra 2 tocaria o vídeo da Quadra 1.
  bool showsCourt(String? matchCourtId) {
    final court = courtId;
    if (court == null) return true;
    return (matchCourtId ?? '').trim() == court;
  }

  /// Legenda "Quadra 1" ao lado do selo. O nome sai das partidas daquela
  /// quadra (o doc do torneio não lista as quadras com nome). Live do torneio
  /// inteiro, ou quadra sem partida ainda, fica sem legenda.
  String courtLabel(Iterable<({String courtId, String? courtName})> matches) {
    final court = courtId;
    if (court == null) return '';
    for (final m in matches) {
      final name = m.courtName?.trim() ?? '';
      if (m.courtId == court && name.isNotEmpty) return name;
    }
    return '';
  }

  /// "Abrir no YouTube": o fallback quando o player embutido não carrega.
  Uri get watchUri => Uri.https('www.youtube.com', '/watch', {'v': videoId});

  @override
  bool operator ==(Object other) =>
      other is TournamentLiveStream &&
      other.videoId == videoId &&
      other.courtId == courtId &&
      other.startedAt == startedAt;

  @override
  int get hashCode => Object.hash(videoId, courtId, startedAt);
}
