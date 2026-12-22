import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/auth/active_role_providers.dart';
import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/observability/analytics_log.dart';
import '../../../../../core/router/routes.dart';
import '../../../../arena_contract/application/arena_contract_providers.dart';
import '../../../../athlete_billing/application/athlete_billing_providers.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';
import '../../../../auth/presentation/role_selection_page.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';

enum AthleteAccountAction { profile, billing, contract, settings, switchRole }

/// O que o leitor de tela anuncia na entrada do menu da conta.
const athleteAccountMenuSemanticLabel =
    'Sua conta: perfil, cobranças, configurações e trocar papel';

/// Menu do avatar da Home do atleta: Meu perfil, Configurações e — com mais
/// de um papel — Trocar papel. Mesmo padrão da folha do modo Professor.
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
  final action = await showProfessorLinksSheet<AthleteAccountAction>(
    context,
    builder: (_) => const _AthleteAccountSheet(),
  );
  if (!context.mounted) return;
  logAnalytics(
    ref,
    (a) => a.logAccountMenuAction(
      origin: origin,
      action: switch (action) {
        AthleteAccountAction.profile => 'perfil',
        AthleteAccountAction.billing => 'cobrancas',
        AthleteAccountAction.contract => 'meu_contrato',
        AthleteAccountAction.settings => 'configuracoes',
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
    case AthleteAccountAction.switchRole:
      await navigateToRoleSelection(context, ref);
  }
}

class _AthleteAccountSheet extends ConsumerWidget {
  const _AthleteAccountSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSwitchRole = ref.watch(hasMultipleMobileRolesProvider);
    final billing = ref.watch(athleteChargesSummaryProvider);
    final hasContract = ref.watch(hasArenaContractProvider).valueOrNull == true;
    void choose(AthleteAccountAction a) => Navigator.of(context).pop(a);
    // O corpo da folha já põe 12 entre os itens: espaçador aqui somava 34.
    return ProfessorLinksSheetBody(
      title: 'Sua conta',
      children: [
        ProfessorLinksSheetRow(
          key: const Key('athlete-account-profile'),
          icon: Icons.person_outline_rounded,
          title: 'Meu perfil',
          subtitle: 'Seus dados, níveis e histórico',
          onTap: () => choose(AthleteAccountAction.profile),
        ),
        // Tudo que o atleta paga num lugar só: aqui, ao lado do perfil, é
        // onde a conta dele já mora — e o menu abre de qualquer aba.
        ProfessorLinksSheetRow(
          key: const Key('athlete-account-billing'),
          icon: Icons.receipt_long_outlined,
          title: 'Cobranças',
          subtitle: athleteBillingMenuSubtitle(billing),
          onTap: () => choose(AthleteAccountAction.billing),
        ),
        // Só para quem a arena registrou como mensalista (espelho do CRM).
        if (hasContract)
          ProfessorLinksSheetRow(
            key: const Key('athlete-account-contract'),
            icon: Icons.card_membership_outlined,
            title: 'Meu contrato',
            subtitle: 'Plano, parcelas e banco de horas',
            onTap: () => choose(AthleteAccountAction.contract),
          ),
        ProfessorLinksSheetRow(
          key: const Key('athlete-account-settings'),
          icon: Icons.settings_outlined,
          title: 'Configurações',
          subtitle: 'Conta, notificações e privacidade',
          onTap: () => choose(AthleteAccountAction.settings),
        ),
        if (canSwitchRole) ...[
          ProfessorLinksSheetRow(
            key: const Key('athlete-account-switch-role'),
            icon: Icons.swap_horiz_rounded,
            title: 'Trocar papel',
            subtitle: 'Professor, gestor de arena ou organizador',
            onTap: () => choose(AthleteAccountAction.switchRole),
          ),
        ],
      ],
    );
  }
}

/// Linha de apoio de "Cobranças" no menu: o que está em aberto agora.
String athleteBillingMenuSubtitle(AthleteChargesSummary? s) {
  if (s == null || s.isEmpty) return 'Aulas, horário fixo, reservas e torneios';
  final total = formatBRL(s.total);
  if (s.overdueCount == 1) return '1 vencida · $total em aberto';
  if (s.overdueCount > 1) {
    return '${s.overdueCount} vencidas · $total em aberto';
  }
  return '$total em aberto';
}
