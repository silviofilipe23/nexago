import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../app_news/application/app_news_providers.dart';
import '../../../../athlete_plus/application/athlete_plus_providers.dart';
import '../../../../birthday_gift/application/birthday_gift_providers.dart';
import '../../../../birthday_gift/domain/birthday_gift.dart';
import '../../../../blog/application/blog_providers.dart';
import '../../../../blog/domain/blog_post.dart';
import '../../../../home_banners/application/home_banners_providers.dart';
import '../../../../home_banners/domain/home_banner.dart';
import '../../../../organizer/domain/match_ops/match_ops_providers.dart';
import '../../../../tournaments/domain/followed_match.dart';
import '../../../../tournaments/domain/followed_matches_providers.dart';
import '../../../../tournaments/domain/tournament_discovery_providers.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../year_recap/data/year_recap_repository.dart';
import '../../../domain/athlete_home_competitions_logic.dart';
import '../../../domain/athlete_home_competitions_providers.dart';
import '../athlete_home/athlete_home_following_matches_section.dart'
    show activeFollowedMatches, groupFollowedByTournament;

/// As abas da prateleira, na ordem em que aparecem.
enum HomePileShelfTab { live, tournaments, forYou, read }

/// Uma partida seguida que ainda vale na Início (ao vivo ou agendada).
@immutable
class HomePileShelfMatch {
  const HomePileShelfMatch({
    required this.followed,
    required this.viewModel,
    this.tournamentName = '',
    this.sportLabel = '',
  });

  final FollowedMatch followed;
  final TournamentMatchCardViewModel viewModel;

  /// Vazio quando o torneio não está no catálogo (por link, já encerrado).
  final String tournamentName;
  final String sportLabel;

  bool get isLive => viewModel.match.isInProgress;
}

enum HomePileShelfLoad { ready, loading, failed }

/// Tudo o que a prateleira tem para este atleta agora.
@immutable
class HomePileShelfContent {
  const HomePileShelfContent({
    this.matches = const [],
    this.competitions = const [],
    this.competitionsLoad = HomePileShelfLoad.ready,
    this.gift,
    this.recapYear,
    this.showsPlus = false,
    this.news = const [],
    this.hasNewsPage = false,
    this.posts = const [],
  });

  /// Ao vivo primeiro.
  final List<HomePileShelfMatch> matches;
  final List<AthleteHomeCompetitionItem> competitions;

  /// Só importa com [competitions] vazia: carregando ou com erro, a aba fica.
  final HomePileShelfLoad competitionsLoad;
  final BirthdayGift? gift;
  final int? recapYear;
  final bool showsPlus;
  final List<HomeBanner> news;

  /// Há novidades da versão publicadas: a tela "Novidades" existe.
  final bool hasNewsPage;
  final List<BlogPost> posts;

  bool get hasLive => matches.any((m) => m.isLive);

  /// Aba sem conteúdo some.
  List<HomePileShelfTab> get tabs => [
    if (matches.isNotEmpty) HomePileShelfTab.live,
    if (competitions.isNotEmpty || competitionsLoad != HomePileShelfLoad.ready)
      HomePileShelfTab.tournaments,
    if (gift != null || recapYear != null || showsPlus || news.isNotEmpty)
      HomePileShelfTab.forYou,
    if (posts.isNotEmpty) HomePileShelfTab.read,
  ];

  bool get isEmpty => tabs.isEmpty;
}

/// As partidas seguidas, com as mesmas regras de "Acompanhando": um listener
/// por torneio e só as que não terminaram.
final homePileShelfMatchesProvider =
    Provider.autoDispose<List<HomePileShelfMatch>>((ref) {
      final followed = ref.watch(followedMatchesProvider).valueOrNull;
      if (followed == null || followed.isEmpty) return const [];
      final catalog = {
        for (final t
            in ref.watch(discoveryTournamentsProvider).valueOrNull ?? const [])
          t.id: t,
      };

      final matches = <HomePileShelfMatch>[];
      final byTournament = groupFollowedByTournament(followed);
      for (final MapEntry(key: id, value: group) in byTournament.entries) {
        final cards = ref
            .watch(organizerMatchCardsByIdProvider(id))
            .valueOrNull;
        if (cards == null) continue;
        final tournament = catalog[id];
        for (final match in activeFollowedMatches(
          followed: group,
          cardsById: cards,
        )) {
          matches.add(
            HomePileShelfMatch(
              followed: match,
              viewModel: cards[match.matchId]!,
              tournamentName: tournament?.name ?? '',
              sportLabel: SportCatalog.labelOf(tournament?.sport) ?? '',
            ),
          );
        }
      }
      return [
        ...matches.where((m) => m.isLive),
        ...matches.where((m) => !m.isLive),
      ];
    });

/// O conteúdo da prateleira. O parâmetro é o `hideNews`: na conta nova a
/// novidade já é um cartão da pilha.
final homePileShelfContentProvider = Provider.autoDispose
    .family<HomePileShelfContent, bool>((ref, hideNews) {
      final slot = hideNews ? null : ref.watch(homeBannerSlotProvider);
      final competitions = ref.watch(athleteHomeCompetitionsPreviewProvider);
      return HomePileShelfContent(
        matches: ref.watch(homePileShelfMatchesProvider),
        competitions: competitions,
        competitionsLoad: _competitionsLoad(ref),
        gift: ref.watch(activeBirthdayGiftProvider),
        recapYear: ref.watch(yearRecapActiveYearProvider),
        showsPlus: ref.watch(athletePlusCardVisibleProvider),
        news: slot?.banners ?? const [],
        hasNewsPage: slot != null && ref.watch(appNewsProvider) != null,
        posts: ref.watch(blogHomePostsProvider).valueOrNull ?? const [],
      );
    });

/// A prateleira existe para este atleta? A página usa para saber quanto do pé
/// da tela ela ocupa (ver `HomePileShelfMetrics.restingExtentOf`).
final homePileShelfHasContentProvider = Provider.autoDispose.family<bool, bool>(
  (ref, hideNews) => !ref.watch(homePileShelfContentProvider(hideNews)).isEmpty,
);

HomePileShelfLoad _competitionsLoad(Ref ref) {
  final tournaments = ref.watch(discoveryTournamentsProvider);
  final leagues = ref.watch(discoveryLeaguesProvider);
  if (tournaments.isLoading || leagues.isLoading) {
    return HomePileShelfLoad.loading;
  }
  return tournaments.hasError && leagues.hasError
      ? HomePileShelfLoad.failed
      : HomePileShelfLoad.ready;
}

/// Tenta de novo torneios e ligas.
void retryHomePileShelfCompetitions(WidgetRef ref) {
  ref.invalidate(discoveryTournamentsProvider);
  ref.invalidate(discoveryLeaguesProvider);
}
