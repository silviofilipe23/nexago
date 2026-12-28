import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart';
import '../../../domain/agenda/agenda_pendencies.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import '../../booking_details_page.dart';
import '../../class_session_detail_page.dart';

/// Para onde cada compromisso da Agenda leva. Uma regra só para o passe, para
/// a linha da folha e para o card antigo.

/// Abre o detalhe do compromisso, conforme o tipo. Sem o dado do tipo (ou na
/// aula que o atleta dá como professor), não faz nada.
void openAgendaItemDetail(BuildContext context, AthleteAgendaItem item) {
  switch (item.kind) {
    case AthleteAgendaItemKind.rental:
      final rental = item.rental;
      if (rental != null) _openBookingDetails(context, rental);
    case AthleteAgendaItemKind.classSession:
      _openClass(context, item.classSession);
    case AthleteAgendaItemKind.clubSession:
      final club = item.clubSession;
      if (club != null) context.push('/clubinho/${club.sessionId}');
    case AthleteAgendaItemKind.friendlyMatch:
      final match = item.friendlyMatch;
      if (match != null) context.push('/bora-jogar/${match.matchId}');
    case AthleteAgendaItemKind.tournament:
      final tournament = item.tournament;
      if (tournament != null) {
        openAgendaTournamentDetail(context, tournament.tournamentId);
      }
    case AthleteAgendaItemKind.challenge:
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Desafios em breve no app.')),
        );
  }
}

void _openBookingDetails(
  BuildContext context,
  AthleteAgendaRentalPayload rental,
) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BookingDetailsPage(
        bookingId: rental.bookingId,
        arenaId: rental.arenaId,
        arenaName: rental.arenaName,
        courtName: rental.courtName,
        startAt: rental.startAt,
        endAt: rental.endAt,
        status: rental.rawStatus,
        confirmedParticipants: rental.confirmedParticipants,
        amountReais: rental.amountReais,
        paymentType: rental.paymentType,
      ),
    ),
  );
}

/// Experimental num CT abre o centro; aula do aluno, o detalhe do treino.
void _openClass(BuildContext context, AthleteAgendaClassPayload? klass) {
  final centerId = klass?.trialCenterId;
  if (centerId != null) {
    context.pushNamed(
      AppRouteNames.classDirectoryCenter,
      pathParameters: {'centerId': centerId},
    );
    return;
  }
  final entry = klass?.entry;
  if (entry == null || entry.isTeacher) return;
  unawaited(openClassSessionDetail(context, entry));
}

/// Chave da categoria do atleta. Sem categoria, avisa e abre o torneio.
void openAgendaTournamentBracket(
  BuildContext context,
  AthleteAgendaTournamentPayload tournament,
) {
  final tournamentId = tournament.tournamentId.trim();
  final categoryId = tournament.categoryId.trim();
  if (tournamentId.isEmpty) {
    showAppSnackBar(context, 'Torneio indisponível.');
    return;
  }
  if (categoryId.isEmpty) {
    showAppSnackBar(
      context,
      'Categoria indisponível. Abrindo detalhes do torneio.',
    );
    openAgendaTournamentDetail(context, tournamentId);
    return;
  }
  context.pushNamed(
    AppRouteNames.tournamentDoubleEliminationBracket,
    pathParameters: {'tournamentId': tournamentId, 'categoryId': categoryId},
  );
}

void openAgendaTournamentDetail(BuildContext context, String tournamentId) {
  final id = tournamentId.trim();
  if (id.isEmpty) {
    showAppSnackBar(context, 'Torneio indisponível.');
    return;
  }
  context.pushNamed(
    AppRouteNames.tournamentDetail,
    pathParameters: {'tournamentId': id},
  );
}

/// Cobrança: a tela de pagar da origem. Convite de dupla: a resposta.
void openAgendaPendency(BuildContext context, AgendaPendency pendency) {
  switch (pendency) {
    case AgendaChargePendency(:final charge):
      unawaited(openAthleteCharge(context, charge));
    case AgendaInvitePendency(:final inviteId):
      context.pushNamed(
        AppRouteNames.tournamentPartnerInvite,
        pathParameters: {'inviteId': inviteId},
      );
  }
}
