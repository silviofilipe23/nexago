import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_moment_card.dart';
import '../../data/year_recap_repository.dart';

/// Entrada da retrospectiva na Início. Só aparece com a campanha ligada em
/// `appConfig/yearRecap`; fora disso não ocupa espaço nenhum.
class YearRecapHomeCard extends ConsumerWidget {
  const YearRecapHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(yearRecapActiveYearProvider);
    if (year == null) return const SizedBox.shrink();

    return AthleteHomeMomentCard(
      tapKey: const Key('year-recap-home-card'),
      pill: Text('Retrospectiva $year'),
      title: Text('Seu $year na areia'),
      subtitle: 'Seu ano em números, pronto para postar.',
      onTap: () => context.push(AppRoutes.yearRecapFor(year)),
    );
  }
}
