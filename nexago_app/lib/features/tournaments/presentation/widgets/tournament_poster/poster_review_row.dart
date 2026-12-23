import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/tournament_review_providers.dart';
import 'poster_link_row.dart';

/// Avaliação já enviada: mostra a nota e abre a edição.
///
/// Só entra na tela com o convite em `submitted`: antes disso a nota não existe
/// e a leitura é negada.
class PosterSubmittedReviewRow extends ConsumerWidget {
  const PosterSubmittedReviewRow({
    super.key,
    required this.tournamentId,
    required this.closesLabel,
    required this.onTap,
  });

  final String tournamentId;

  /// "24/01".
  final String closesLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overall = ref
        .watch(myTournamentReviewProvider(tournamentId))
        .valueOrNull
        ?.overall;
    return PosterLinkRow(
      title: overall == null
          ? 'Você avaliou este torneio'
          : 'Você avaliou ★ $overall · Editar',
      subtitle: 'Dá pra editar até $closesLabel',
      onTap: onTap,
    );
  }
}

/// Prazo vencido: só informa, sem toque.
class PosterClosedReviewRow extends StatelessWidget {
  const PosterClosedReviewRow({super.key, required this.closesLabel});

  final String closesLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: MergeSemantics(
        child: PosterOpenRowTitles(
          title: 'Avaliação encerrada em $closesLabel',
          subtitle: 'A nota deste torneio já fechou.',
        ),
      ),
    );
  }
}
