import 'package:flutter/foundation.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../arenas/domain/booking_story.dart';
import '../agenda/athlete_agenda_logic.dart';
import '../athlete_home_now_logic.dart';
import '../athlete_home_pending_items.dart';
import 'home_pile_card.dart';

/// O que cada cartão da pilha oferece. Sem widget; a tela decide como
/// executar (rota, folha, serviço).

enum HomePileActionKind {
  openFocus,

  // Reserva. Pagar e fazer check-in acontecem nos detalhes dela.
  payBooking,
  bookingCheckIn,
  bookingDetails,
  directions,
  inviteToBooking,
  postBookingStory,

  // Treino.
  trainingGoing,
  trainingNotGoing,
  trainingCheckIn,
  openLessonPlan,
  openTrainings,

  // Pra resolver.
  payCharge,
  openCharges,
  openBookingInvite,
  openPartnerInvite,
  reviewTournament,

  /// Inscrição do convite que enviei: esperando o parceiro ou o pagamento.
  openInviteRegistration,
  openCenterInvite,
  openFeedback,

  // Inscrição em andamento.
  continueRegistration,
  cancelRegistration,

  // Primeiros passos.
  reserveCourt,
  findPartner,
  openTournament,
  browseTournaments,
  openNews,
  dismissNews,

  // Sessão.
  later,
  acknowledge,
}

/// O que acontece com o cartão quando a ação é tocada.
enum HomePileActionEffect {
  /// Abre outra tela ou app. O cartão fica até o dado sair do provider.
  opens,

  /// Abre uma folha ou diálogo por cima, que pode ser cancelado.
  asksFirst,

  /// Fala com o servidor sem sair do cartão: mostra espera e pode falhar.
  respondsInPlace,

  /// Só mexe no estado da sessão.
  session,
}

@immutable
class HomePileAction {
  const HomePileAction(
    this.kind,
    this.label, [
    this.effect = HomePileActionEffect.opens,
  ]);

  final HomePileActionKind kind;
  final String label;
  final HomePileActionEffect effect;
}

@immutable
class HomePileActions {
  const HomePileActions({
    required this.primary,
    this.alternative,
    this.secondary = const [],
    this.acknowledge,
  });

  /// O botão cheio.
  final HomePileAction primary;

  /// A outra resposta, do mesmo tamanho da principal ("Vou" / "Não vou").
  final HomePileAction? alternative;

  /// Até dois botões menores, ao lado do "Depois".
  final List<HomePileAction> secondary;

  /// "Já vi": só em reserva ou treino já resolvido. O Modo Focus nunca tem:
  /// no dia do torneio ele pode ficar para depois, não sumir.
  final HomePileAction? acknowledge;

  /// Todo cartão pode ficar para depois.
  HomePileAction get later => const HomePileAction(
    HomePileActionKind.later,
    'Depois',
    HomePileActionEffect.session,
  );
}

const _acknowledge = HomePileAction(
  HomePileActionKind.acknowledge,
  'Já vi',
  HomePileActionEffect.session,
);
const _directions = HomePileAction(
  HomePileActionKind.directions,
  'Como chegar',
);
const _trainings = HomePileAction(
  HomePileActionKind.openTrainings,
  'Meus treinos',
);

/// As ações de [card]. [canInvite]: o atleta é o dono da reserva e ela ainda
/// tem vaga (`bookingDetailsTeamProvider`); só importa na reserva.
HomePileActions homePileActions(HomePileCard card, {bool canInvite = false}) =>
    switch (card) {
      HomePileFocusCard() => _focusActions(card),
      HomePileBookingCard() => _bookingActions(card, canInvite: canInvite),
      HomePileTrainingCard() => _trainingActions(card),
      HomePilePendingCard() => _pendingActions(card),
      HomePileRegistrationCard() => _registrationActions(card),
      HomePileFirstReserveCard() => const HomePileActions(
        primary: HomePileAction(HomePileActionKind.reserveCourt, 'Ver quadras'),
        secondary: [
          HomePileAction(HomePileActionKind.findPartner, 'Chamar parceiro'),
        ],
      ),
      HomePileFirstTournamentCard() => _firstTournamentActions(card),
      HomePileNewsCard() => _newsActions(card),
    };

HomePileActions _focusActions(HomePileFocusCard card) => HomePileActions(
  primary: HomePileAction(
    HomePileActionKind.openFocus,
    card.focus.isCalled ? 'Estou indo' : 'Entrar no Modo Focus',
  ),
);

HomePileActions _bookingActions(
  HomePileBookingCard card, {
  required bool canInvite,
}) {
  const details = HomePileAction(HomePileActionKind.bookingDetails, 'Detalhes');
  switch (card.status) {
    case HomeBookingHeroStatus.pendingPayment ||
        HomeBookingHeroStatus.processing:
      return HomePileActions(
        primary: HomePileAction(
          HomePileActionKind.payBooking,
          agendaRentalPaymentButtonLabel(card.booking.amountReais) ?? 'Pagar',
        ),
        secondary: const [_directions],
      );
    case HomeBookingHeroStatus.checkInOpen:
      return const HomePileActions(
        primary: HomePileAction(
          HomePileActionKind.bookingCheckIn,
          'Fazer check-in',
        ),
        secondary: [_directions],
      );
    case HomeBookingHeroStatus.payAtArena:
      return const HomePileActions(
        primary: _directions,
        secondary: [details],
        acknowledge: _acknowledge,
      );
    case HomeBookingHeroStatus.confirmed || HomeBookingHeroStatus.other:
      return HomePileActions(
        primary: _directions,
        secondary: [
          details,
          if (canInvite)
            const HomePileAction(
              HomePileActionKind.inviteToBooking,
              'Convidar',
              HomePileActionEffect.asksFirst,
            )
          else if (isBookingStoryShareable(card.booking.rawStatus))
            const HomePileAction(
              HomePileActionKind.postBookingStory,
              'Postar no story',
            ),
        ],
        acknowledge: _acknowledge,
      );
  }
}

HomePileActions _trainingActions(HomePileTrainingCard card) {
  const going = HomePileAction(
    HomePileActionKind.trainingGoing,
    'Vou',
    HomePileActionEffect.respondsInPlace,
  );
  final hasPlan = card.plan?.planVisible ?? false;
  return switch (card.state) {
    HomeTrainingHeroState.checkIn => const HomePileActions(
      primary: HomePileAction(
        HomePileActionKind.trainingCheckIn,
        'Fazer check-in',
      ),
      secondary: [_trainings],
    ),
    HomeTrainingHeroState.awaitsResponse => const HomePileActions(
      primary: going,
      alternative: HomePileAction(
        HomePileActionKind.trainingNotGoing,
        'Não vou',
        HomePileActionEffect.asksFirst,
      ),
      secondary: [_trainings],
    ),
    // Mudou de ideia: "Vou" volta a valer.
    HomeTrainingHeroState.notGoing => const HomePileActions(
      primary: going,
      secondary: [_trainings],
      acknowledge: _acknowledge,
    ),
    _ when hasPlan => const HomePileActions(
      primary: HomePileAction(
        HomePileActionKind.openLessonPlan,
        'Ver plano da aula',
      ),
      secondary: [_trainings],
      acknowledge: _acknowledge,
    ),
    _ => const HomePileActions(primary: _trainings, acknowledge: _acknowledge),
  };
}

HomePileActions _pendingActions(HomePilePendingCard card) {
  const allCharges = HomePileAction(
    HomePileActionKind.openCharges,
    'Ver cobranças',
  );
  return switch (card.kind) {
    HomePendingKind.overdueCharges when card.charges.length == 1 =>
      HomePileActions(
        primary: HomePileAction(
          HomePileActionKind.payCharge,
          'Pagar ${formatBRL(card.chargesTotal)}',
        ),
        secondary: const [allCharges],
      ),
    HomePendingKind.overdueCharges => const HomePileActions(
      primary: allCharges,
    ),
    HomePendingKind.bookingInvite => _only(
      HomePileActionKind.openBookingInvite,
      'Responder convite',
    ),
    HomePendingKind.partnerInviteReceived => _only(
      HomePileActionKind.openPartnerInvite,
      'Responder convite',
    ),
    HomePendingKind.tournamentReview => _only(
      HomePileActionKind.reviewTournament,
      'Avaliar',
    ),
    HomePendingKind.partnerInviteWaiting => _only(
      HomePileActionKind.openInviteRegistration,
      'Ver convite',
    ),
    HomePendingKind.partnerInvitePayment => _only(
      HomePileActionKind.openInviteRegistration,
      'Finalizar pagamento',
    ),
    HomePendingKind.trainingCenterInvite => _only(
      HomePileActionKind.openCenterInvite,
      'Ver a turma',
    ),
    HomePendingKind.trainingFeedback => _only(
      HomePileActionKind.openFeedback,
      'Ler feedback',
    ),
  };
}

HomePileActions _only(HomePileActionKind kind, String label) =>
    HomePileActions(primary: HomePileAction(kind, label));

HomePileActions _registrationActions(HomePileRegistrationCard card) =>
    HomePileActions(
      primary: const HomePileAction(
        HomePileActionKind.continueRegistration,
        'Continuar inscrição',
      ),
      secondary: [
        if (card.progress.canCancel)
          const HomePileAction(
            HomePileActionKind.cancelRegistration,
            'Cancelar',
            HomePileActionEffect.asksFirst,
          ),
      ],
    );

HomePileActions _firstTournamentActions(HomePileFirstTournamentCard card) {
  const browse = HomePileActionKind.browseTournaments;
  if (card.tournament == null) return _only(browse, 'Ver torneios');
  return const HomePileActions(
    primary: HomePileAction(HomePileActionKind.openTournament, 'Ver torneio'),
    secondary: [HomePileAction(browse, 'Outros torneios')],
  );
}

HomePileActions _newsActions(HomePileNewsCard card) {
  final label = card.banner.ctaLabel.trim();
  return HomePileActions(
    primary: HomePileAction(
      HomePileActionKind.openNews,
      label.isEmpty ? 'Abrir' : label,
    ),
    secondary: [
      if (card.banner.dismissible)
        const HomePileAction(
          HomePileActionKind.dismissNews,
          'Dispensar',
          HomePileActionEffect.respondsInPlace,
        ),
    ],
  );
}
