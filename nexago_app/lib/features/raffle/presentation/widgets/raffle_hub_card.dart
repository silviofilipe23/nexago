import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../tournaments/presentation/widgets/compete_hub/compete_hub_wide_card.dart';
import '../../application/raffle_providers.dart';
import '../../domain/raffle.dart';

/// Um sorteio só: o título; no modo "todo mundo", avisa que não precisa
/// se inscrever; no "atletas escolhidos", que é só para convidados.
String _singleDescription(Raffle raffle) => switch (raffle.entryMode) {
  RaffleEntryMode.everyone =>
    '${raffle.title} · todo mundo concorre, sem inscrição',
  RaffleEntryMode.selected =>
    '${raffle.title} · só para atletas escolhidos pela equipe',
  RaffleEntryMode.signup => raffle.title,
};

/// Entrada do Hub para os sorteios nexaGO. Só aparece com sorteio aberto a
/// inscrição; carregando, sem sorteio ou com erro não ocupa espaço.
class RaffleHubCard extends ConsumerWidget {
  const RaffleHubCard({super.key, this.bottomGap = 0});

  static const Key cardKey = Key('compete-hub-raffles');

  /// Respiro depois do card — só existe quando o card aparece.
  final double bottomGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openRafflesProvider);
    if (open.isEmpty) return const SizedBox.shrink();
    final description = open.length == 1
        ? _singleDescription(open.single)
        : '${open.length} sorteios abertos para atletas';
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: CompeteHubWideCard(
        key: cardKey,
        icon: Icons.confirmation_number_outlined,
        title: 'Sorteio nexaGO',
        description: description,
        onTap: () => open.length == 1
            ? context.pushNamed(
                AppRouteNames.raffleDetail,
                pathParameters: {'raffleId': open.single.id},
              )
            : context.pushNamed(AppRouteNames.raffles),
      ),
    );
  }
}
