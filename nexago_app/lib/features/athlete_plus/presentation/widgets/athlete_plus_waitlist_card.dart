import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/observability/analytics_log.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/app_snackbar.dart';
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

  static const double _radius = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(athletePlusCardVisibleProvider)) {
      return const SizedBox.shrink();
    }
    if (!_shownLogged) {
      _shownLogged = true;
      logAnalytics(ref, (a) => a.logAthletePlusCardShown());
    }

    final colors = context.themeColors;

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

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        AppSpacing.sectionGap,
      ),
      child: Material(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(_radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('athlete-plus-card'),
          onTap: openSheet,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text.rich(
                      TextSpan(
                        text: 'nexaGO',
                        children: [
                          TextSpan(
                            text: '+',
                            style: TextStyle(color: colors.brandText),
                          ),
                        ],
                      ),
                      semanticsLabel: 'nexaGO+',
                      style: AppTypography.soraRegular(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.squad.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'Em breve',
                        style: AppTypography.ui(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.squad,
                          height: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Selo de assinante, seu mês em números e '
                  'vantagens nas inscrições. Quer ser avisado?',
                  style: AppTypography.ui(
                    fontSize: 14,
                    height: 1.43,
                    color: colors.onSurfaceMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: openSheet,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.brand,
                          foregroundColor: AppColors.black,
                          minimumSize: const Size.fromHeight(44),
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
                        backgroundColor: colors.onSurface.withValues(
                          alpha: 0.06,
                        ),
                        foregroundColor: colors.onSurfaceMuted,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: buttonText.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Agora não'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
