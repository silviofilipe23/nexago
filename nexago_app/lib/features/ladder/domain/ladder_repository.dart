import 'ladder.dart';
import 'ladder_group.dart';

/// Leitura ao vivo do Ranking Escada (leitura pública nas rules). Escrita só
/// pelas callables ([LadderService]).
abstract interface class LadderRepository {
  /// Rankings em rascunho ou rodando (são poucos: um por organizador).
  Stream<List<Ladder>> watchActiveLadders();

  Stream<Ladder?> watchLadder(String ladderId);

  /// A ficha do atleta (`ladderEntries/{uid}`); `null` = não está no ranking.
  Stream<LadderEntry?> watchEntry({
    required String ladderId,
    required String uid,
  });

  Stream<List<LadderEntry>> watchDivisionEntries({
    required String ladderId,
    required String divisionId,
  });

  /// Todos os grupos de uma rodada (as divisões vêm juntas).
  Stream<List<LadderGroup>> watchRoundGroups({
    required String ladderId,
    required int round,
  });

  /// Os grupos do atleta, de todas as rodadas.
  Stream<List<LadderGroup>> watchAthleteGroups({
    required String ladderId,
    required String uid,
  });

  Stream<LadderGroup?> watchGroup({
    required String ladderId,
    required String groupId,
  });

  Stream<LadderRound?> watchRound({
    required String ladderId,
    required int round,
  });
}

/// WhatsApp de um colega de grupo (só dígitos, com DDI).
class LadderContact {
  const LadderContact({required this.uid, required this.whatsapp});

  final String uid;
  final String whatsapp;
}

/// Ações do atleta na callable `ladderAthleteAction`.
abstract interface class LadderService {
  /// Entra no ranking, no fim da lista da divisão.
  Future<void> join({required String ladderId, required String divisionId});

  Future<void> proposeDate({
    required String ladderId,
    required String groupId,
    required DateTime startsAt,
    required String place,
  });

  Future<void> answerProposal({
    required String ladderId,
    required String groupId,
    required String proposalId,
    required LadderAnswer answer,
  });

  Future<void> fixDate({
    required String ladderId,
    required String groupId,
    required String proposalId,
  });

  /// [games]: um mapa por jogo do rodízio, na ordem (`sets`, `interrupted`).
  Future<void> reportResult({
    required String ladderId,
    required String groupId,
    required List<Map<String, Object?>> games,
  });

  Future<void> contestResult({
    required String ladderId,
    required String groupId,
    required String reason,
  });

  /// [order]: os empatados, de quem ficou na frente para trás.
  Future<void> reportTiebreak({
    required String ladderId,
    required String groupId,
    required List<String> order,
  });

  Future<List<LadderContact>> groupContacts({
    required String ladderId,
    required String groupId,
  });
}
