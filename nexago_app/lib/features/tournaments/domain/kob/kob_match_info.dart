import '../tournament_match_type.dart';

/// Elenco de uma partida do Rei/Rainha da Praia.
///
/// O atleta se inscreve sozinho e as duplas mudam a cada rodada, então os ids
/// aqui são os da EQUIPE SOLO de cada atleta (a inscrição). `teamAId`/`teamBId`
/// da partida guardam só uma chave de lado sintética, sem doc em `teams`: tudo
/// que é sobre pessoas lê este elenco.
///
/// "kob" é nome de código e nunca aparece em tela.
class KobMatchInfo {
  const KobMatchInfo({
    required this.stage,
    required this.groupId,
    required this.isFinal,
    this.sideA = const [],
    this.sideB = const [],
    this.sitsOut = const [],
    this.slotsA = const [],
    this.slotsB = const [],
    this.finalistA = '',
    this.finalistB = '',
  });

  /// 1 = classificatória, 2 = segunda fase, e assim por diante; `null` = final.
  final int? stage;

  /// "A".."Z" quando a fase tem letras, o número da fase ("2", "3") quando ela é
  /// um grupo só, "F" na final. A mesma letra existe em fases diferentes:
  /// grupo se identifica por fase + letra.
  final String groupId;
  final bool isFinal;

  /// Os dois atletas de cada lado; vazios enquanto a partida é vaga.
  final List<String> sideA;
  final List<String> sideB;

  /// Quem folga nesta rodada.
  final List<String> sitsOut;

  /// Rótulos de quem vai ocupar cada lado ("1º classificado", "parceiro"),
  /// só enquanto a partida é vaga.
  final List<String> slotsA;
  final List<String> slotsB;

  /// Finalista de cada lado, só na final montada. O outro atleta do lado é o
  /// parceiro escolhido, que não sobe ao pódio por ela.
  final String finalistA;
  final String finalistB;

  static const _playersPerSide = 2;

  /// Fase ainda não montada: sem atletas, não vai à quadra nem recebe placar.
  bool get isVacant =>
      sideA.length < _playersPerSide || sideB.length < _playersPerSide;

  /// Os quatro atletas do jogo.
  List<String> get teamIds => [...sideA, ...sideB];

  /// De que lado o atleta joga: `'A'`, `'B'` ou `null` se não está no jogo.
  String? sideOf(String teamId) {
    final id = teamId.trim();
    if (id.isEmpty) return null;
    if (sideA.contains(id)) return 'A';
    if (sideB.contains(id)) return 'B';
    return null;
  }

  /// Quem joga ao lado do atleta nesta rodada.
  String? partnerOf(String teamId) {
    final side = sideOf(teamId);
    if (side == null) return null;
    final roster = side == 'A' ? sideA : sideB;
    for (final id in roster) {
      if (id != teamId.trim()) return id;
    }
    return null;
  }

  /// A dupla do outro lado.
  List<String> opponentsOf(String teamId) {
    final side = sideOf(teamId);
    if (side == null) return const [];
    return side == 'A' ? sideB : sideA;
  }

  bool sitsOutThisRound(String teamId) => sitsOut.contains(teamId.trim());

  /// `null` em toda partida que não é do Rei/Rainha da Praia.
  static KobMatchInfo? fromMatchData(
    String matchType,
    Map<String, dynamic> data,
  ) {
    if (!TournamentMatchType.isKingOfBeach(matchType)) return null;
    final slots = data['kobSlots'];
    final finalists = data['kobFinalists'];
    final stage = data['kobStage'];
    return KobMatchInfo(
      stage: stage is num && stage >= 1 ? stage.toInt() : null,
      groupId: _text(data['kobGroupId']),
      isFinal: TournamentMatchType.isKingOfBeachFinal(matchType),
      sideA: _ids(data['kobSideA']),
      sideB: _ids(data['kobSideB']),
      sitsOut: _ids(data['kobSitsOut']),
      slotsA: slots is Map ? _ids(slots['A']) : const [],
      slotsB: slots is Map ? _ids(slots['B']) : const [],
      finalistA: finalists is Map ? _text(finalists['A']) : '',
      finalistB: finalists is Map ? _text(finalists['B']) : '',
    );
  }

  static String _text(dynamic raw) => raw is String ? raw.trim() : '';

  static List<String> _ids(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map(_text).where((id) => id.isNotEmpty).toList(growable: false);
  }
}
