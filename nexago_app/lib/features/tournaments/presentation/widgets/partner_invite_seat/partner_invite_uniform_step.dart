import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_app_bar.dart';
import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/domain/tournament_access_providers.dart';
import '../../../../athlete/presentation/widgets/tournament_access_banner.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_uniform_selection.dart';
import '../tournament_registration/tournament_registration_uniform_step.dart';

/// "Seu uniforme": o passo entre o convite e o termo, quando a categoria pede.
class PartnerInviteUniformStep extends StatelessWidget {
  const PartnerInviteUniformStep({
    super.key,
    required this.tournament,
    required this.category,
    required this.selection,
    required this.access,
    required this.onChanged,
    required this.onBack,
    required this.onContinue,
  });

  final TournamentDetail tournament;
  final TournamentCategoryOffer category;
  final TournamentUniformSelection selection;
  final TournamentAccessState access;
  final ValueChanged<TournamentUniformSelection> onChanged;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    appBar: NexaAppBar(
      forceMaterial: true,
      backgroundColor: context.themeColors.canvas,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      leading: IconButton(
        tooltip: 'Voltar',
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: onBack,
      ),
      centerTitle: false,
      titleSpacing: 8,
      title: Text(
        'Seu uniforme',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: context.themeColors.onSurface,
          letterSpacing: -0.3,
          height: 1.1,
        ),
      ),
    ),
    body: NexaReadableInset(
      builder: (_, inset) => Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: Column(
          children: [
            if (!access.canAccess)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: TournamentAccessBanner(
                  onboardingCompleted: access.onboardingCompleted,
                  blockMessage: access.blockMessage,
                  missingStepTitles: access.missingStepTitles,
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                clipBehavior: Clip.hardEdge,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: access.canAccess
                    ? TournamentRegistrationUniformStep(
                        tournament: tournament,
                        category: category,
                        selection: selection,
                        leagueBadge: tournament.name.toUpperCase(),
                        onChanged: onChanged,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: FilledButton(
                  onPressed: access.canAccess ? onContinue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.black,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text(
                    'Continuar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
