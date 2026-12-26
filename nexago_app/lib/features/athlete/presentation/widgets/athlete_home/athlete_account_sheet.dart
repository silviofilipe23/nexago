import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/auth/active_role_providers.dart';
import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/observability/analytics_log.dart';
import '../../../../../core/router/routes.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';
import '../athlete_account/athlete_account_central_sheet.dart';
import '../athlete_account/athlete_account_stage.dart';
import '../athlete_settings/athlete_appearance_sheet.dart';

export '../athlete_account/athlete_account_central_sheet.dart'
    show
        AthleteAccountAction,
        AthleteAccountChoice,
        AthleteAccountIdentityView,
        athleteAccountIdentityProvider;

/// O que o leitor de tela anuncia na entrada do menu da conta.
const athleteAccountMenuSemanticLabel =
    'Sua conta: perfil, cobranças, configurações e trocar papel';

/// Central da conta: abre do avatar da Início do atleta. Perfil, cobranças,
/// contrato, configurações, convite, troca de papel e sair — tudo a um toque.
///
/// A folha só devolve a escolha; quem navega é o [context]/[ref] da Home, que
/// continuam vivos depois que a folha fecha.
///
/// O avatar mora só na Início; as outras abas não repetem. [origin] vai para
/// o analytics junto da escolha (hoje sempre `inicio`).
Future<void> openAthleteAccountMenu(
  BuildContext context,
  WidgetRef ref, {
  required String origin,
}) async {
  logAnalytics(ref, (a) => a.logAccountMenuOpened(origin));
  // Enquanto a folha está aberta a tela de trás recua ([AccountCentralStage]).
  // O notifier é do container: continua valendo se a Home sair de cena.
  final stage = ref.read(athleteAccountCentralOpenProvider.notifier);
  stage.state = true;
  final AthleteAccountChoice? choice;
  try {
    choice = await showModalBottomSheet<AthleteAccountChoice>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => const AthleteAccountCentralSheet(),
    );
  } finally {
    stage.state = false;
  }
  if (!context.mounted) return;
  final action = choice?.action;
  logAnalytics(
    ref,
    (a) => a.logAccountMenuAction(
      origin: origin,
      action: switch (action) {
        AthleteAccountAction.profile => 'perfil',
        AthleteAccountAction.billing => 'cobrancas',
        AthleteAccountAction.contract => 'meu_contrato',
        AthleteAccountAction.settings => 'configuracoes',
        AthleteAccountAction.invite => 'convidar_amigos',
        AthleteAccountAction.editProfile => 'editar_perfil',
        AthleteAccountAction.appearance => 'aparencia',
        AthleteAccountAction.help => 'ajuda',
        AthleteAccountAction.signOut => 'sair',
        AthleteAccountAction.switchRole => 'trocar_papel',
        null => 'fechou',
      },
    ),
  );
  if (action == null) return;
  switch (action) {
    case AthleteAccountAction.profile:
      context.pushNamed(AppRouteNames.athleteProfile);
    case AthleteAccountAction.billing:
      context.pushNamed(AppRouteNames.athleteBilling);
    case AthleteAccountAction.contract:
      context.pushNamed(AppRouteNames.myArenaContract);
    case AthleteAccountAction.settings:
      context.pushNamed(AppRouteNames.athleteSettings);
    case AthleteAccountAction.invite:
      context.pushNamed(AppRouteNames.athleteReferral);
    case AthleteAccountAction.editProfile:
      context.pushNamed(AppRouteNames.athleteProfileEdit);
    case AthleteAccountAction.appearance:
      await showAthleteAppearanceSheet(context);
    case AthleteAccountAction.help:
      context.pushNamed(AppRouteNames.appGuide);
    case AthleteAccountAction.signOut:
      await ref.read(appSignOutProvider)();
    case AthleteAccountAction.switchRole:
      final role = choice?.role;
      if (role == null) return;
      await ref.read(activeMobileRoleProvider.notifier).confirmRole(role: role);
      if (!context.mounted) return;
      context.go(role.homeRoute);
  }
}

/// Resumo das cobranças numa linha — o que está em aberto agora. A Central
/// mostra isso em bloco; a linha continua servindo o leitor de tela e listas.
String athleteBillingMenuSubtitle(AthleteChargesSummary? s) {
  if (s == null || s.isEmpty) return 'Aulas, horário fixo, reservas e torneios';
  final total = formatBRL(s.total);
  if (s.overdueCount == 1) return '1 vencida · $total em aberto';
  if (s.overdueCount > 1) {
    return '${s.overdueCount} vencidas · $total em aberto';
  }
  return '$total em aberto';
}
