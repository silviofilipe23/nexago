import '../../../core/location/geo_distance.dart';
import '../../../core/location/user_location_snapshot.dart';
import 'arena_club_session.dart';
import 'arena_list_item.dart';

/// Filtros da tela "Clubinhos abertos" além do dia: arena, distância,
/// período, preço, vagas e pagamento na arena.

/// Raios do filtro de distância (km).
const List<double> clubDistanceOptionsKm = [5, 10, 25];

/// Tetos do filtro de preço por atleta (R$).
const List<double> clubPriceOptionsReais = [10, 20, 30];

/// Fronteiras dos períodos, em minutos do dia.
const int _afternoonStartsAt = 12 * 60;
const int _eveningStartsAt = 18 * 60;

/// Parte do dia em que o clubinho começa.
enum ClubDayPeriod {
  morning('Manhã', 'até 12h'),
  afternoon('Tarde', '12h às 18h'),
  evening('Noite', 'a partir das 18h');

  const ClubDayPeriod(this.label, this.hint);

  final String label;
  final String hint;
}

/// Período pelo horário de início; sem horário legível, nulo.
ClubDayPeriod? clubSessionPeriod(ArenaClubSession session) {
  final parts = session.startTime.trim().split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  final minutes = h * 60 + m;
  if (minutes < _afternoonStartsAt) return ClubDayPeriod.morning;
  if (minutes < _eveningStartsAt) return ClubDayPeriod.afternoon;
  return ClubDayPeriod.evening;
}

/// "Até 5 km".
String clubDistanceLabel(double km) => 'Até ${_trim(km)} km';

/// "Até R$ 10".
String clubPriceCapLabel(double reais) => 'Até R\$ ${_trim(reais)}';

String _trim(double v) =>
    v % 1 == 0 ? v.toInt().toString() : v.toString().replaceAll('.', ',');

/// Distância (km) até cada arena com coordenadas. Nulo quando o aparelho não
/// tem posição: sem ela, o filtro de distância não tem como valer.
Map<String, double>? clubArenaDistancesKm(
  Iterable<ArenaListItem> arenas,
  UserLocationSnapshot? user,
) {
  if (user == null || !user.hasCoordinates) return null;
  return {
    for (final a in arenas)
      if (a.latitude != null && a.longitude != null)
        a.id: haversineDistanceKm(
          lat1: user.latitude!,
          lon1: user.longitude!,
          lat2: a.latitude!,
          lon2: a.longitude!,
        ),
  };
}

/// Filtros escolhidos. Nulo / `false` em cada campo é "tanto faz".
class ClubDiscoveryFilters {
  const ClubDiscoveryFilters({
    this.arenaId,
    this.maxKm,
    this.period,
    this.maxPriceReais,
    this.onlyWithSpots = false,
    this.payAtArena = false,
  });

  final String? arenaId;
  final double? maxKm;
  final ClubDayPeriod? period;
  final double? maxPriceReais;

  /// Esconde as listas cheias.
  final bool onlyWithSpots;

  /// Só clubinhos que aceitam garantir a vaga pagando na arena.
  final bool payAtArena;

  static const none = ClubDiscoveryFilters();

  ClubDiscoveryFilters withArena(String? id) => _copy(arenaId: () => id);
  ClubDiscoveryFilters withMaxKm(double? km) => _copy(maxKm: () => km);
  ClubDiscoveryFilters withPeriod(ClubDayPeriod? p) => _copy(period: () => p);
  ClubDiscoveryFilters withMaxPrice(double? reais) =>
      _copy(maxPriceReais: () => reais);
  ClubDiscoveryFilters withOnlyWithSpots(bool on) =>
      _copy(onlyWithSpots: () => on);
  ClubDiscoveryFilters withPayAtArena(bool on) => _copy(payAtArena: () => on);

  ClubDiscoveryFilters _copy({
    String? Function()? arenaId,
    double? Function()? maxKm,
    ClubDayPeriod? Function()? period,
    double? Function()? maxPriceReais,
    bool Function()? onlyWithSpots,
    bool Function()? payAtArena,
  }) =>
      ClubDiscoveryFilters(
        arenaId: arenaId != null ? arenaId() : this.arenaId,
        maxKm: maxKm != null ? maxKm() : this.maxKm,
        period: period != null ? period() : this.period,
        maxPriceReais:
            maxPriceReais != null ? maxPriceReais() : this.maxPriceReais,
        onlyWithSpots:
            onlyWithSpots != null ? onlyWithSpots() : this.onlyWithSpots,
        payAtArena: payAtArena != null ? payAtArena() : this.payAtArena,
      );

  /// Quantos filtros estão ligados (o selo do botão "Filtros").
  int get activeCount => [
        arenaId != null,
        maxKm != null,
        period != null,
        maxPriceReais != null,
        onlyWithSpots,
        payAtArena,
      ].where((on) => on).length;

  bool get isEmpty => activeCount == 0;

  /// [distancesKm] vem de [clubArenaDistancesKm]. Com distância escolhida,
  /// arena sem distância conhecida fica de fora: não dá para garantir que está
  /// perto.
  bool matches(ArenaClubSession session, {Map<String, double>? distancesKm}) {
    if (arenaId != null && session.arenaId != arenaId) return false;
    final km = maxKm;
    if (km != null) {
      final distance = distancesKm?[session.arenaId];
      if (distance == null || distance > km) return false;
    }
    if (period != null && clubSessionPeriod(session) != period) return false;
    final price = maxPriceReais;
    if (price != null && session.priceReais > price) return false;
    if (onlyWithSpots && session.isFull) return false;
    if (payAtArena && !session.allowOnsitePayment) return false;
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is ClubDiscoveryFilters &&
      other.arenaId == arenaId &&
      other.maxKm == maxKm &&
      other.period == period &&
      other.maxPriceReais == maxPriceReais &&
      other.onlyWithSpots == onlyWithSpots &&
      other.payAtArena == payAtArena;

  @override
  int get hashCode => Object.hash(
        arenaId,
        maxKm,
        period,
        maxPriceReais,
        onlyWithSpots,
        payAtArena,
      );
}
