import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../arenas/domain/arena_club_session.dart';
import '../domain/arena_club.dart';
import '../../../core/firebase/functions_region.dart';

class ArenaClubAdminException implements Exception {
  ArenaClubAdminException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Resultado de `upsertArenaClub` / `setArenaClubStatus` (datas materializadas).
class ArenaClubUpsertResult {
  const ArenaClubUpsertResult({
    required this.clubId,
    required this.createdDates,
    required this.skippedDates,
    this.sessionId,
    this.timeUpdatedDates = const [],
    this.timeConflictDates = const [],
  });

  final String clubId;
  final List<String> createdDates;
  final List<String> skippedDates;

  /// Presente quando a criação de um clubinho de dia específico já abriu a
  /// sessão daquele dia.
  final String? sessionId;

  /// Sessões já criadas que passaram para o horário novo (só na edição).
  final List<String> timeUpdatedDates;

  /// Sessões que ficaram no horário antigo: o novo bate com outra reserva.
  final List<String> timeConflictDates;
}

/// Resultado de `addArenaClubParticipant` (gestor adiciona à lista).
class ArenaClubAddParticipantResult {
  const ArenaClubAddParticipantResult({
    required this.sessionId,
    required this.participantId,
    required this.converted,
  });

  final String sessionId;

  /// Uid do atleta ou `guest_*` para convidado sem conta.
  final String participantId;

  /// O atleta tinha PIX pendente e foi convertido para pagar na arena.
  final bool converted;
}

/// Resultado de `removeArenaClubParticipant` (gestor remove da lista).
class ArenaClubRemoveParticipantResult {
  const ArenaClubRemoveParticipantResult({
    required this.sessionId,
    required this.participantId,
    required this.refunded,
  });

  final String sessionId;
  final String participantId;

  /// PIX confirmado estornado automaticamente (com débito na carteira).
  final bool refunded;
}

/// Resultado de `cancelArenaClubSession` (estorno em massa automático).
class ArenaClubCancelSessionResult {
  const ArenaClubCancelSessionResult({
    required this.sessionId,
    required this.refunded,
    required this.refundFailed,
    required this.canceledPending,
  });

  final String sessionId;
  final int refunded;
  final int refundFailed;
  final int canceledPending;
}

/// Clubinho (lado gestor): leitura direta de `arenaClubs` /
/// `arenaClubSessions` e escrita via callables (`upsertArenaClub`,
/// `setArenaClubStatus`, `createArenaClubSession`, `cancelArenaClubSession`).
class ArenaClubService {
  ArenaClubService(
    this._firestore, {
    FirebaseFunctions? functions,
  }) : _functions = functions ?? nexagoFunctions;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  static const String clubsCollection = 'arenaClubs';
  static const String sessionsCollection = 'arenaClubSessions';
  static const String participantsCollection = 'clubParticipants';

  /// Clubinhos da arena (ativos primeiro, arquivados por último).
  Stream<List<ArenaClub>> watchClubs(String arenaId) {
    final id = arenaId.trim();
    if (id.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(clubsCollection)
        .where('arenaId', isEqualTo: id)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(ArenaClub.fromFirestore).toList();
      list.sort((a, b) {
        final rank = _statusRank(a.status).compareTo(_statusRank(b.status));
        if (rank != 0) return rank;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list;
    });
  }

  /// Um clubinho em tempo real.
  Stream<ArenaClub?> watchClub(String clubId) {
    final id = clubId.trim();
    if (id.isEmpty) return Stream.value(null);
    return _firestore.collection(clubsCollection).doc(id).snapshots().map(
          (doc) => doc.exists ? ArenaClub.fromFirestore(doc) : null,
        );
  }

  /// Próximas sessões do clubinho a partir de hoje (índice `clubId,date`).
  Stream<List<ArenaClubSession>> watchClubSessions(String clubId) {
    final id = clubId.trim();
    if (id.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(sessionsCollection)
        .where('clubId', isEqualTo: id)
        .where('date', isGreaterThanOrEqualTo: _todayKey())
        .orderBy('date')
        .snapshots()
        .map(
          (snap) => sortClubSessionsByStart(
            snap.docs.map(ArenaClubSession.fromFirestore),
          ),
        );
  }

  /// Participantes de uma sessão (ordem de entrada).
  Stream<List<ClubParticipant>> watchClubParticipants(String sessionId) {
    final id = sessionId.trim();
    if (id.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(sessionsCollection)
        .doc(id)
        .collection(participantsCollection)
        .orderBy('joinedAt')
        .snapshots()
        .map((snap) => snap.docs.map(ClubParticipant.fromFirestore).toList());
  }

  /// Cria ([clubId] nulo) ou edita um clubinho. Preço, vagas e prazo valem
  /// só para sessões ainda não geradas; o horário novo vale também para as
  /// sessões futuras já criadas.
  Future<ArenaClubUpsertResult> upsertClub({
    String? clubId,
    required String arenaId,
    required String name,
    String? description,
    int? weekday,
    required String startTime,
    required String endTime,
    required List<String> courtIds,
    required int capacity,
    required double priceReais,
    required int cancelWindowHours,
    bool allowOnsitePayment = true,
    String? startDate,
    String? endDate,
    String? sessionDate,
  }) async {
    try {
      final result = await _functions.httpsCallable('upsertArenaClub').call({
        if (clubId != null && clubId.trim().isNotEmpty) 'clubId': clubId.trim(),
        'arenaId': arenaId,
        'name': name,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'weekday': weekday,
        'startTime': startTime,
        'endTime': endTime,
        'courtIds': courtIds,
        'capacity': capacity,
        'priceReais': priceReais,
        'cancelWindowHours': cancelWindowHours,
        'allowOnsitePayment': allowOnsitePayment,
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
        if (sessionDate != null) 'sessionDate': sessionDate,
      });
      return _parseUpsertResult(result.data);
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Ativa/pausa/arquiva. Arquivar com sessões futuras com gente inscrita
  /// gera erro pedindo para cancelar as sessões antes.
  Future<ArenaClubUpsertResult> setClubStatus({
    required String clubId,
    required String status,
  }) async {
    try {
      final result = await _functions.httpsCallable('setArenaClubStatus').call({
        'clubId': clubId,
        'status': status,
      });
      return _parseUpsertResult(result.data);
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Sessão avulsa em [date] (`YYYY-MM-DD`), opcionalmente com horário
  /// próprio ([startTime]/[endTime] `HH:mm`, os dois juntos; ausente = horário
  /// do clubinho) e vagas próprias ([capacity]; ausente = vagas do clubinho).
  /// Retorna quadras puladas por conflito de agenda.
  Future<({String sessionId, List<String> skippedCourtIds})> createSession({
    required String clubId,
    required String date,
    String? startTime,
    String? endTime,
    int? capacity,
  }) async {
    try {
      final result =
          await _functions.httpsCallable('createArenaClubSession').call({
        'clubId': clubId,
        'date': date,
        if (startTime != null && endTime != null) ...{
          'startTime': startTime,
          'endTime': endTime,
        },
        if (capacity != null) 'capacity': capacity,
      });
      final data = result.data;
      if (data is! Map) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      final map = Map<String, dynamic>.from(data);
      final sessionId = (map['sessionId'] as String?)?.trim();
      if (sessionId == null || sessionId.isEmpty) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      return (
        sessionId: sessionId,
        skippedCourtIds: _stringList(map['skippedCourtIds']),
      );
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Adiciona alguém à lista pela mão do gestor: atleta da plataforma
  /// ([athleteId]) OU convidado sem conta ([customerName]) — exatamente um.
  /// Entra direto como `confirmed` pagando na arena, mesmo em clubinho
  /// só-PIX; PIX pendente do atleta é convertido pelo backend.
  Future<ArenaClubAddParticipantResult> addParticipant({
    required String sessionId,
    String? athleteId,
    String? customerName,
  }) async {
    final id = sessionId.trim();
    final uid = athleteId?.trim() ?? '';
    final guestName = customerName?.trim() ?? '';
    if (id.isEmpty) {
      throw ArenaClubAdminException('Sessão inválida.');
    }
    if (uid.isEmpty == guestName.isEmpty) {
      throw ArenaClubAdminException(
        'Informe o atleta OU o nome do convidado (apenas um).',
      );
    }
    try {
      final result =
          await _functions.httpsCallable('addArenaClubParticipant').call({
        'sessionId': id,
        if (uid.isNotEmpty) 'athleteId': uid,
        if (guestName.isNotEmpty) 'customerName': guestName,
      });
      final data = result.data;
      if (data is! Map) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      final map = Map<String, dynamic>.from(data);
      final participantId = (map['participantId'] as String?)?.trim();
      if (participantId == null || participantId.isEmpty) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      return ArenaClubAddParticipantResult(
        sessionId: (map['sessionId'] as String?)?.trim() ?? id,
        participantId: participantId,
        converted: map['converted'] == true,
      );
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Remove um participante pela mão do gestor. PIX confirmado → estorno
  /// automático + débito na carteira (`refunded` true); onsite/convidado/
  /// pendente → só cancela. A vaga reabre.
  Future<ArenaClubRemoveParticipantResult> removeParticipant({
    required String sessionId,
    required String participantId,
  }) async {
    final id = sessionId.trim();
    final pid = participantId.trim();
    if (id.isEmpty || pid.isEmpty) {
      throw ArenaClubAdminException('Sessão ou participante inválido.');
    }
    try {
      final result =
          await _functions.httpsCallable('removeArenaClubParticipant').call({
        'sessionId': id,
        'participantId': pid,
      });
      final data = result.data;
      if (data is! Map) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      final map = Map<String, dynamic>.from(data);
      return ArenaClubRemoveParticipantResult(
        sessionId: (map['sessionId'] as String?)?.trim() ?? id,
        participantId: (map['participantId'] as String?)?.trim() ?? pid,
        refunded: map['refunded'] == true,
      );
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Vagas próprias de uma sessão agendada (o servidor recusa abaixo de
  /// confirmados + aguardando PIX).
  Future<void> updateSessionCapacity({
    required String sessionId,
    required int capacity,
  }) async {
    try {
      await _functions.httpsCallable('updateArenaClubSessionCapacity').call({
        'sessionId': sessionId,
        'capacity': capacity,
      });
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Reativa uma sessão cancelada: abre outra no mesmo dia/horário com a
  /// configuração dela e avisa quem estava na lista. Devolve o id da nova.
  Future<String> reopenSession({required String sessionId}) async {
    try {
      final result =
          await _functions.httpsCallable('reopenArenaClubSession').call({
        'sessionId': sessionId,
      });
      final data = result.data;
      final newId =
          data is Map ? (data['sessionId'] as String?)?.trim() ?? '' : '';
      if (newId.isEmpty) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      return newId;
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  /// Cancela a sessão com estorno em massa automático dos confirmados.
  Future<ArenaClubCancelSessionResult> cancelSession({
    required String sessionId,
    String? reason,
  }) async {
    try {
      final result =
          await _functions.httpsCallable('cancelArenaClubSession').call({
        'sessionId': sessionId,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
      final data = result.data;
      if (data is! Map) {
        throw ArenaClubAdminException('Resposta inválida do servidor.');
      }
      final map = Map<String, dynamic>.from(data);
      return ArenaClubCancelSessionResult(
        sessionId: (map['sessionId'] as String?)?.trim() ?? sessionId,
        refunded: (map['refunded'] as num?)?.toInt() ?? 0,
        refundFailed: (map['refundFailed'] as num?)?.toInt() ?? 0,
        canceledPending: (map['canceledPending'] as num?)?.toInt() ?? 0,
      );
    } on FirebaseFunctionsException catch (e) {
      throw ArenaClubAdminException(_mapMessage(e), code: e.code);
    }
  }

  static ArenaClubUpsertResult _parseUpsertResult(dynamic data) {
    if (data is! Map) {
      throw ArenaClubAdminException('Resposta inválida do servidor.');
    }
    final map = Map<String, dynamic>.from(data);
    final clubId = (map['clubId'] as String?)?.trim();
    if (clubId == null || clubId.isEmpty) {
      throw ArenaClubAdminException('Resposta inválida do servidor.');
    }
    return ArenaClubUpsertResult(
      clubId: clubId,
      createdDates: _stringList(map['createdDates']),
      skippedDates: _stringList(map['skippedDates']),
      sessionId: (map['sessionId'] as String?)?.trim().isNotEmpty == true
          ? (map['sessionId'] as String).trim()
          : null,
      timeUpdatedDates: _stringList(map['timeUpdatedDates']),
      timeConflictDates: _stringList(map['timeConflictDates']),
    );
  }

  static int _statusRank(String status) => switch (status) {
        'active' => 0,
        'paused' => 1,
        'archived' => 2,
        _ => 3,
      };

  static List<String> _stringList(dynamic v) {
    if (v is! List) return const [];
    return [
      for (final item in v)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }

  static String _todayKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// As callables já devolvem mensagens PT; prioriza o texto do servidor.
  static String _mapMessage(FirebaseFunctionsException e) {
    final message = e.message?.trim();
    if (message != null && message.isNotEmpty) return message;
    switch (e.code) {
      case 'unauthenticated':
        return 'Faça login para continuar.';
      case 'permission-denied':
        return 'Sem permissão para gerenciar esta arena.';
      case 'already-exists':
        return 'Já existe uma sessão deste clubinho nessa data.';
      case 'internal':
      case 'unknown':
      case 'unavailable':
        return 'Erro no servidor. Tente novamente em instantes.';
      default:
        return 'Não foi possível concluir a operação. Tente novamente.';
    }
  }
}
