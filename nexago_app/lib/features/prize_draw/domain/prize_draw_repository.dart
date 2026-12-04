import 'prize_draw.dart';
import 'prize_draw_entry.dart';

/// Leitura ao vivo: o doc público do sorteio e a entrada do próprio atleta.
/// Escrita só pelas callables ([PrizeDrawService]).
abstract interface class PrizeDrawRepository {
  /// `null` quando o torneio não tem sorteio.
  Stream<PrizeDraw?> watchDraw(String tournamentId);

  /// `null` enquanto o atleta não entrou em nenhum brinde.
  Stream<PrizeDrawEntry?> watchEntry({
    required String tournamentId,
    required String uid,
  });

  /// `users/{uid}.instagramHandle`, gravado pelo `joinPrizeDraw`.
  Future<String?> fetchSavedInstagramHandle(String uid);
}

abstract interface class PrizeDrawService {
  /// [declaredRequirementIds]: `prizeId` → requisitos declarados.
  Future<JoinPrizeDrawResult> join({
    required String tournamentId,
    required List<String> prizeIds,
    Map<String, List<String>> declaredRequirementIds = const {},
    String? instagramHandle,
  });

  Future<void> leave({required String tournamentId, required String prizeId});
}
