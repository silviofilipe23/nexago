/// Os jeitos de jogar que a aba Jogar oferece.
enum JogarDestination {
  courts,
  clubinho,
  boraJogar,
  tournaments,
  classes,
  peladas,
  waitlist,
  schedulePlans,
  favoriteArenas,
}

/// O que vai na grade de portas grandes e o que vai na lista "Mais jeitos de
/// jogar" abaixo dela.
class JogarHubLayout {
  const JogarHubLayout({required this.doors, required this.more});

  /// Sempre quatro: a grade é 2×2.
  final List<JogarDestination> doors;
  final List<JogarDestination> more;
}

const _moreAfterDoors = [
  JogarDestination.peladas,
  JogarDestination.waitlist,
  JogarDestination.schedulePlans,
  JogarDestination.favoriteArenas,
];

/// Monta o hub. Com o Bora Jogar desligado (`appConfig/friendlyMatch`), Aulas
/// e treinos sobe para a grade e a lista perde a linha dela: a grade nunca
/// fica com buraco.
JogarHubLayout buildJogarHubLayout({required bool friendlyMatchEnabled}) {
  if (friendlyMatchEnabled) {
    return const JogarHubLayout(
      doors: [
        JogarDestination.courts,
        JogarDestination.clubinho,
        JogarDestination.boraJogar,
        JogarDestination.tournaments,
      ],
      more: [JogarDestination.classes, ..._moreAfterDoors],
    );
  }
  return const JogarHubLayout(
    doors: [
      JogarDestination.courts,
      JogarDestination.clubinho,
      JogarDestination.classes,
      JogarDestination.tournaments,
    ],
    more: _moreAfterDoors,
  );
}

/// Selo da porta Bora Jogar: o que espera ação do atleta (responder convite,
/// check-in, avaliar). Nada pendente, sem selo.
String? boraJogarBadgeLabel(int pendingCount) {
  if (pendingCount <= 0) return null;
  if (pendingCount == 1) return '1 pendente';
  return '$pendingCount pendentes';
}
