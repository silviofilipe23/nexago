/// Grupos da folha "Ver todas" para quem está escolhendo onde se inscrever.
library;

import 'category_filter.dart';
import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_poster_category_order.dart';
import 'tournament_poster_category_time.dart';
import 'tournament_poster_models.dart';

class PosterPickGroup {
  const PosterPickGroup({required this.title, required this.categories});

  final String title;
  final List<PosterCategory> categories;
}

/// Só os grupos com alguma categoria, na ordem do atleta.
List<PosterPickGroup> buildPosterPickGroups(
  List<PosterCategory> categories, {
  required bool athleteKnown,
}) {
  final ordered = inAthleteOrder(categories);
  PosterPickGroup groupOf(
    String title,
    Set<PosterCategoryStanding> standings,
  ) => PosterPickGroup(
    title: title,
    categories: [
      for (final category in ordered)
        if (standings.contains(category.standing)) category,
    ],
  );
  return [
    groupOf('Sua inscrição', const {PosterCategoryStanding.mine}),
    groupOf(athleteKnown ? 'Você pode jogar' : 'Abertas', const {
      PosterCategoryStanding.spotPass,
      PosterCategoryStanding.myLevel,
      PosterCategoryStanding.open,
    }),
    groupOf('Fila de espera', const {PosterCategoryStanding.waitlist}),
    groupOf('Não disponíveis para você', const {
      PosterCategoryStanding.blocked,
      PosterCategoryStanding.unavailable,
    }),
  ].where((group) => group.categories.isNotEmpty).toList(growable: false);
}

/// As de um gênero (`CategoryFilterOption.id`); "Todas" devolve a lista.
List<PosterCategory> filterPosterCategories(
  List<PosterCategory> categories,
  String filterId,
) => filterId == categoryFilterAllId
    ? categories
    : [
        for (final category in categories)
          if (category.genderTag == filterId) category,
      ];

/// A segunda linha na folha. O que vem em destaque ("Abaixo do seu nível")
/// explica por que o toque não marca; aí o formato basta, sem o horário.
typedef PosterPickDetail = ({
  String? highlight,
  SpotlightTone highlightTone,
  String text,
});

PosterPickDetail posterPickDetailOf(PosterCategory category) {
  // "Sua categoria" repetiria o título do grupo; "Na fila de espera", não.
  final isExplained =
      category.isDimmed ||
      category.standing == PosterCategoryStanding.spotPass ||
      (category.isMine && !category.playsHere);
  final highlight = isExplained ? blankToNull(category.chipLabel) : null;
  final startsAt = category.startsAt;
  final when = startsAt == null || category.isDimmed
      ? null
      : posterStartOf(startsAt).short;
  final hasShortLine = when != null || highlight != null;
  return (
    highlight: highlight,
    highlightTone: category.chipTone,
    text: hasShortLine && category.formatLabel.isNotEmpty
        ? joinSpotlightParts([when, category.formatLabel])
        : joinSpotlightParts([when, category.kindLine]),
  );
}
