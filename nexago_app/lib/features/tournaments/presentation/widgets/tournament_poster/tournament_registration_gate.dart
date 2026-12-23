import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../../athlete/domain/tournament_access_providers.dart';
import 'tournament_poster_navigation.dart';

/// Leva à inscrição do torneio, ou ao que falta no cadastro para poder se
/// inscrever. Toda tela com botão de inscrição passa por aqui: a barreira de
/// acesso é uma só.
void openTournamentRegistration(
  BuildContext context,
  WidgetRef ref, {
  required String tournamentId,
  String? categoryId,
}) {
  final access = ref.read(tournamentAccessStateProvider);
  if (access.canAccess) {
    TournamentPosterNavigation(
      context,
      tournamentId,
    ).openRegistration(categoryId: categoryId);
    return;
  }
  final message = access.snackbarMessage;
  if (message != null) showAppSnackBar(context, message, isError: true);
  if (!access.onboardingCompleted) {
    context.go(AppRoutes.athleteOnboardingWelcome);
  } else {
    context.pushNamed(AppRouteNames.athleteCompleteProfile);
  }
}
