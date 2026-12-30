import 'tournament_discovery_models.dart';
import 'tournament_live_stream.dart';
import 'registration_payment_method.dart';
import 'tournament_payment_mode.dart';

/// Prêmio do torneio ou categoria (`prizes[]` no Firestore).
class TournamentPrize {
  const TournamentPrize({
    required this.position,
    required this.value,
    this.label,
  });

  final String position;
  final double value;
  final String? label;
}

/// Torneio com campos completos para a tela de detalhe.
class TournamentDetail {
  const TournamentDetail({
    required this.id,
    required this.name,
    required this.location,
    required this.city,
    required this.dateLabel,
    required this.startDate,
    required this.endDate,
    required this.categories,
    required this.format,
    required this.priceLabel,
    required this.priceValue,
    required this.spotsLeft,
    required this.spotsTotal,
    required this.status,
    required this.featured,
    required this.enrolledCount,
    required this.liveMatchesNow,
    this.offerEndsAt,
    this.leagueId,
    this.leagueStageId,
    this.imageUrl,
    this.categoryOffers = const [],
    this.locationAddress,
    this.regulationsText,
    this.managerId,
    this.leagueStageOrder,
    this.leagueStageName,
    this.tournamentPrizes = const [],
    this.createdAt,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.listingStatusRaw,
    this.sport = '',
    this.paymentMode = TournamentPaymentMode.appPixCard,
    this.onlinePaymentMethods = allRegistrationPaymentMethods,
    this.organizerPixKey = '',
    this.organizerPixKeyType = '',
    this.organizerPixRecipientName = '',
    this.organizerPixCity = '',
    this.requireFormedPair = false,
    this.enrolledTeamsVisible = true,
    this.registrationHoldMinutes = 30,
    this.registrationHoldEnabled = true,
    this.liveStream,
  });

  /// Live do YouTube no ar (`tournaments/{id}.liveStream`, espelho da CF). `null` = sem live.
  final TournamentLiveStream? liveStream;

  final String id;
  final String name;
  final String location;
  final String city;
  final String dateLabel;
  final DateTime startDate;
  final DateTime? endDate;
  final List<TournamentGenderCat> categories;
  final TournamentFormat format;
  final String priceLabel;
  final double priceValue;
  final int spotsLeft;
  final int spotsTotal;
  final TournamentListingStatus status;
  final bool featured;
  final int enrolledCount;
  final int liveMatchesNow;
  final DateTime? offerEndsAt;
  final String? leagueId;
  final String? leagueStageId;
  final String? imageUrl;
  final List<TournamentCategoryOffer> categoryOffers;
  final String? locationAddress;
  final String? regulationsText;
  final String? managerId;
  final int? leagueStageOrder;
  final String? leagueStageName;
  final List<TournamentPrize> tournamentPrizes;
  final DateTime? createdAt;

  /// Instante em que as inscrições abrem (`registrationOpensAt` no Firestore).
  /// Antes dele o servidor recusa inscrição mesmo com o torneio `open`.
  final DateTime? registrationOpensAt;

  /// Instante em que as inscrições fecham (`registrationClosesAt` no
  /// Firestore). O guard do servidor (`assertTournamentAcceptsRegistration`)
  /// recusa inscrição depois dele; o app só passou a LER o campo no wizard.
  /// `null` = sem prazo declarado, e aí nenhuma tela mostra a linha.
  final DateTime? registrationClosesAt;

  final String? listingStatusRaw;

  /// Esporte do torneio (`tournaments/{id}.sport`, nome do enum:
  /// `beachVolleyball` | `indoorVolleyball` | `footvolley`). Usado para resolver
  /// o nível do atleta por esporte na elegibilidade de categoria.
  final String sport;

  final TournamentPaymentMode paymentMode;

  /// Formas aceitas quando [paymentMode] é `appPixCard`
  /// (`onlinePaymentMethods`; ausente = Pix e cartão).
  final List<RegistrationPaymentMethod> onlinePaymentMethods;

  /// Dados PIX do organizador (modo `directWithOrganizer`), usados para gerar o
  /// QR/copia e cola na inscrição. Vazios quando não aplicável.
  final String organizerPixKey;
  final String organizerPixKeyType;
  final String organizerPixRecipientName;
  final String organizerPixCity;

  /// Torneio sem inscrição individual (`tournaments/{id}.requireFormedPair`):
  /// em categoria de DUPLA a vaga só nasce quando o parceiro aceita o convite.
  /// A trava real é da Cloud Function `registerSoloTournament`; aqui o app só
  /// deixa de oferecer o caminho da reserva solo.
  final bool requireFormedPair;

  /// O organizador expõe a lista de equipes inscritas
  /// (`tournaments/{id}.enrolledTeamsVisible`). Campo AUSENTE vale `true`: a
  /// tela existia antes da flag e torneio antigo não pode perdê-la. Desligado,
  /// o card da seção Explorar some e a própria tela recusa o acesso por link.
  final bool enrolledTeamsVisible;

  /// Minutos de garantia da vaga após o elenco fechar (`registrationHoldMinutes`
  /// no Firestore). Default 30 — mesma regra do backend quando o campo falta.
  final int registrationHoldMinutes;

  /// O organizador usa a garantia da vaga (`registrationHoldEnabled`). Campo
  /// AUSENTE vale `true`, como no backend. Desligada, [registrationHoldMinutes]
  /// segue com o padrão e não pode virar promessa de prazo na tela.
  final bool registrationHoldEnabled;

  DiscoveryTournament toDiscovery() {
    return DiscoveryTournament(
      id: id,
      name: name,
      location: location,
      city: city,
      dateLabel: dateLabel,
      startDate: startDate,
      endDate: endDate,
      categories: categories,
      format: format,
      priceLabel: priceLabel,
      priceValue: priceValue,
      spotsLeft: spotsLeft,
      spotsTotal: spotsTotal,
      status: status,
      featured: featured,
      enrolledCount: enrolledCount,
      liveMatchesNow: liveMatchesNow,
      offerEndsAt: offerEndsAt,
      leagueId: leagueId,
      leagueStageId: leagueStageId,
      imageUrl: imageUrl,
      sport: sport,
      categoryOffers: categoryOffers,
      createdAt: createdAt,
      registrationOpensAt: registrationOpensAt,
      managerId: managerId,
    );
  }
}
