import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/observability/analytics_log.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_moment_card.dart';
import '../../application/athlete_plus_providers.dart';
import 'athlete_plus_waitlist_sheet.dart';

/// "Exibido" conta uma vez por sessão do app, não a cada rebuild da Início.
bool _shownLogged = false;

@visibleForTesting
void resetAthletePlusCardShownLog() => _shownLogged = false;

/// Convite da lista de espera do nexaGO+ na Início (Fase 0 da spec
/// `2026-11-03-nexago-plus-atleta-design.md`).
///
/// Só aparece com `appConfig/athletePlus.waitlistEnabled` ligado e enquanto o
/// atleta não respondeu; entrou na lista ou dispensou, some de vez. Fora disso
/// não ocupa espaço nenhum — nem o respiro da seção.
class AthletePlusWaitlistCard extends ConsumerWidget {
  const AthletePlusWaitlistCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(athletePlusCardVisibleProvider)) {
      return const SizedBox.shrink();
    }
    if (!_shownLogged) {
      _shownLogged = true;
      logAnalytics(ref, (a) => a.logAthletePlusCardShown());
    }

    Future<void> dismiss() async {
      logAnalytics(ref, (a) => a.logAthletePlusCardDismissed());
      try {
        await ref
            .read(athletePlusRepositoryProvider)
            .dismiss(ref.read(athletePlusUidProvider));
      } catch (e) {
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          friendlyErrorMessage(
            e,
            action: 'Não foi possível dispensar o aviso',
            logReason: 'athlete_plus_dismiss',
          ),
          isError: true,
        );
      }
    }

    void openSheet() {
      logAnalytics(ref, (a) => a.logAthletePlusSheetOpened());
      showAthletePlusWaitlistSheet(context);
    }

    final buttonText =
        AppTypography.ui(fontSize: 15, fontWeight: FontWeight.w700);

    return AthleteHomeMomentCard(
      tapKey: const Key('athlete-plus-card'),
      onTap: openSheet,
      pillColor: AppColors.squad.withValues(alpha: 0.22),
      pill: Text(
        'Em breve',
        style: AppTypography.ui(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _squadOnPhoto,
          height: 1,
        ),
      ),
      title: Text.rich(
        const TextSpan(
          text: 'nexaGO',
          children: [
            TextSpan(text: '+', style: TextStyle(color: AppColors.brand)),
          ],
        ),
        semanticsLabel: 'nexaGO+',
      ),
      subtitle: 'Selo de assinante, seu mês em números e '
          'vantagens nas inscrições. Quer ser avisado?',
      actions: Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: openSheet,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: AppColors.black,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: buttonText,
              ),
              child: const Text('Quero ser avisado'),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('athlete-plus-dismiss'),
            onPressed: dismiss,
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              foregroundColor: const Color(0xFFC9C9D0),
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: buttonText.copyWith(fontWeight: FontWeight.w600),
            ),
            child: const Text('Agora não'),
          ),
        ],
      ),
    );
  }
}

/// Roxo do Squad legível sobre a foto escura.
const Color _squadOnPhoto = Color(0xFFB99CFF);
