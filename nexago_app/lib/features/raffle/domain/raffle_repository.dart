import 'raffle.dart';
import 'raffle_entry.dart';

/// Leitura ao vivo: os docs públicos dos sorteios e a entrada do próprio
/// atleta. Escrita só pelas callables ([RaffleService]).
abstract interface class RaffleRepository {
  /// Sorteios visíveis ao atleta (`open`, `closed`, `drawn`).
  Stream<List<Raffle>> watchRaffles();

  /// `null` quando não existe (ou é rascunho, que a regra esconde).
  Stream<Raffle?> watchRaffle(String raffleId);

  /// `null` enquanto o atleta não entrou.
  Stream<RaffleEntry?> watchEntry({
    required String raffleId,
    required String uid,
  });

  /// `users/{uid}.instagramHandle`, gravado pelo `joinRaffle`.
  Future<String?> fetchSavedInstagramHandle(String uid);
}

abstract interface class RaffleService {
  Future<RaffleEligibility> eligibility({
    required String raffleId,
    required String uid,
  });

  /// Lança [RaffleJoinException] nas recusas de regra de negócio.
  Future<JoinRaffleResult> join({
    required String raffleId,
    required String uid,
    List<String> declaredRequirementIds = const [],
    String? instagramHandle,
    String? ref,
  });
}
