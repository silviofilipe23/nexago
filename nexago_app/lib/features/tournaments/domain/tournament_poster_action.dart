/// A ação do polegar do Pôster.
library;

import 'tournament_detail_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_format.dart';
import 'tournament_poster_models.dart';
import 'tournament_poster_registration.dart';
import 'tournament_review_logic.dart';

PosterAction buildPosterAction(
  PosterContext context,
  List<PosterCategory> categories,
) {
  if (context.isCancelled) return const PosterAction.none();
  if (context.isOver) return _reviewAction(context.input);
  if (context.myDayCards.isNotEmpty) {
    return const PosterAction(
      kind: PosterActionKind.focus,
      label: 'Entrar no Modo Focus',
    );
  }
  if (!context.canRegister || !context.input.registrationResolved) {
    return const PosterAction.none();
  }
  return _registrationAction(context, categories);
}

PosterAction _reviewAction(TournamentPosterInput input) {
  if (input.reviewState != TournamentReviewCtaState.pending) {
    return const PosterAction.none();
  }
  final closes = input.reviewClosesLabel;
  return PosterAction(
    kind: PosterActionKind.review,
    label: 'Avaliar torneio',
    caption: 'Leva 10 segundos',
    value: closes == null ? null : 'fecha em $closes',
  );
}

/// Inscrição incompleta é a porta de volta ao convite e ao pagamento, por isso
/// vence até o torneio lotado e o prazo vencido. Quem já tem a sua confirmada
/// só vê ação ao marcar outra categoria.
PosterAction _registrationAction(
  PosterContext context,
  List<PosterCategory> categories,
) {
  final incomplete = context.entries.where((e) => e.isIncomplete).firstOrNull;
  if (incomplete != null) {
    return PosterAction(
      kind: PosterActionKind.continueRegistration,
      label: 'Continuar inscrição',
      categoryId: incomplete.offer?.id ?? incomplete.categoryId,
    );
  }
  // O passe de vaga também não fura o prazo: o servidor recusa.
  if (context.isDeadlineOver) return const PosterAction.none();
  final selected = categories.where((c) => c.selected).firstOrNull;
  if (selected != null) return _selectedAction(selected);
  final isRegistered = context.entries.any((e) => !e.isWaitlist);
  final hasRoom = !_isSoldOut(context) || _hasUsablePass(context, categories);
  return isRegistered || !hasRoom
      ? const PosterAction.none()
      : _openAction(context, categories);
}

/// Vaga liberada pelo organizador numa categoria em que o atleta pode entrar.
bool _hasUsablePass(PosterContext context, List<PosterCategory> categories) =>
    categories.any(
      (category) =>
          category.selectable &&
          context.input.spotPassCategoryIds.contains(category.id),
    );

PosterAction _selectedAction(PosterCategory category) {
  final isWaitlist = category.action == PosterCategoryAction.waitlist;
  return PosterAction(
    kind: isWaitlist ? PosterActionKind.waitlist : PosterActionKind.register,
    label: isWaitlist ? 'Entrar na fila' : 'Inscrever',
    caption: category.name,
    value: category.priceLabel,
    categoryId: category.id,
  );
}

/// Capacidade indefinida ("Vagas a confirmar") não é lotação.
bool _isSoldOut(PosterContext context) {
  final stats = posterStats(context);
  return stats.spotsTotal > 0 && tournamentSpotsRemaining(stats) == 0;
}

PosterAction _openAction(
  PosterContext context,
  List<PosterCategory> categories,
) {
  final price = _lowestPrice(context, categories);
  final isFree = price <= 0;
  return PosterAction(
    kind: PosterActionKind.register,
    label: _openLabel(context.tournament.categoryOffers, context),
    caption: isFree ? 'Inscrição' : 'a partir de',
    value: isFree ? 'Gratuita' : posterMoney(price),
  );
}

/// Menor preço pago entre as categorias em que ESTE atleta pode se inscrever: a
/// mais barata, encerrada ou de outro nível, anunciaria um valor que ele não
/// consegue pagar.
double _lowestPrice(PosterContext context, List<PosterCategory> categories) {
  final openIds = {
    for (final category in categories)
      if (category.selectable &&
          category.action == PosterCategoryAction.register)
        category.id,
  };
  final fees = [
    for (final offer in context.tournament.categoryOffers)
      if (openIds.contains(offer.id) && offer.entryFee > 0) offer.entryFee,
  ];
  if (fees.isNotEmpty) return fees.reduce((a, b) => a < b ? a : b);
  return openIds.isEmpty ? context.tournament.priceValue : 0;
}

String _openLabel(List<TournamentCategoryOffer> offers, PosterContext context) {
  const generic = 'Fazer minha inscrição';
  if (offers.isEmpty) {
    return context.tournament.format == TournamentFormat.individual
        ? generic
        : 'Inscrever minha dupla';
  }
  if (offers.every((o) => o.isTeamCategory)) return 'Inscrever minha equipe';
  final isAllPairs = offers.every(
    (o) => !o.isTeamCategory && !o.isIndividualCategory,
  );
  return isAllPairs ? 'Inscrever minha dupla' : generic;
}
