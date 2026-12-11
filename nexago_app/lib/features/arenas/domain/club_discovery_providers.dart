import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/user_location_providers.dart';
import 'arenas_providers.dart';
import 'club_discovery_filters.dart';

/// Distância até cada arena parceira, para o filtro de distância dos
/// clubinhos. Nulo enquanto o aparelho não tem posição (sem permissão de
/// localização, ou ainda carregando). Nunca pede permissão: quem pede é o
/// botão "Usar minha localização" do painel de filtros.
final clubArenaDistancesProvider =
    Provider.autoDispose<Map<String, double>?>((ref) {
  final user = ref.watch(userLocationProvider).valueOrNull;
  final arenas = ref.watch(partnerArenasStreamProvider).valueOrNull;
  if (arenas == null) return null;
  return clubArenaDistancesKm(arenas, user);
});
