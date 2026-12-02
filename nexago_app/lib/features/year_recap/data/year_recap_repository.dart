import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/functions_region.dart';
import '../domain/year_recap.dart';

abstract class YearRecapDataSource {
  Future<YearRecapBundle> fetch(int year);
}

/// Chama a callable `getYearRecap` (`functions/src/year-recap-callable.ts`).
/// O servidor monta e guarda a retrospectiva; aqui só se lê a resposta.
class FirebaseFunctionsYearRecapDataSource implements YearRecapDataSource {
  FirebaseFunctionsYearRecapDataSource({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  })  : _functions = functions ?? nexagoFunctions,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  @override
  Future<YearRecapBundle> fetch(int year) async {
    final result = await _functions
        .httpsCallable('getYearRecap')
        .call<Map<dynamic, dynamic>>({'year': year});
    return YearRecapBundle.fromResponse(
      result.data,
      uid: _auth.currentUser?.uid ?? '',
    );
  }
}

final yearRecapDataSourceProvider = Provider<YearRecapDataSource>((ref) {
  return FirebaseFunctionsYearRecapDataSource();
});

/// A retrospectiva do atleta logado para um ano.
final yearRecapProvider =
    FutureProvider.autoDispose.family<YearRecapBundle, int>((ref, year) {
  return ref.watch(yearRecapDataSourceProvider).fetch(year);
});

/// Ano da retrospectiva no ar, lido de `appConfig/yearRecap` (`enabled` +
/// `year`). Doc ausente, desligado ou sem ano = `null`: a entrada na Início
/// não aparece. É o que deixa ligar a campanha sem publicar versão nova.
int? yearRecapActiveYear(Map<String, dynamic>? config) {
  if (config == null || config['enabled'] != true) return null;
  final year = config['year'];
  return year is num ? year.toInt() : null;
}

final yearRecapConfigProvider =
    StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  return FirebaseFirestore.instance
      .doc('appConfig/yearRecap')
      .snapshots()
      .map((snap) => snap.data());
});

final yearRecapActiveYearProvider = Provider.autoDispose<int?>((ref) {
  return yearRecapActiveYear(ref.watch(yearRecapConfigProvider).valueOrNull);
});
