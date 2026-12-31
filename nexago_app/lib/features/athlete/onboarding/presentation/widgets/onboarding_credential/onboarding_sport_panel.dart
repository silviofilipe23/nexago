import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_onboarding_options.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';
import 'onboarding_sport_card.dart';

/// O passo 1, embaixo da faixa em que a credencial virou.
class OnboardingSportPanel extends StatelessWidget {
  const OnboardingSportPanel({
    super.key,
    required this.controller,
    required this.tones,
    required this.selectedId,
    required this.onSelected,
    required this.onBack,
    required this.onSignOut,
    required this.onContinue,
  });

  final OnboardingCredentialController controller;
  final OnboardingCredentialTones tones;
  final String? selectedId;
  final ValueChanged<String> onSelected;
  final VoidCallback onBack;
  final VoidCallback onSignOut;
  final VoidCallback onContinue;

  static const double _side = 16;
  static const double _gap = 8;
  static const double _actionsGap = 17;
  static const double _gridGap = 16;
  static const double _headerHeight = 71;
  static const int _rows = 5;
  static const double _smallestCard = 60;
  static const double _largestCard = 104;

  static const double _headerAfterMs = 200;
  static const double _gridAfterMs = 220;
  static const double _rowEveryMs = 35;
  static const double _actionsAfterMs = 340;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(child: LayoutBuilder(builder: _content)),
          const SizedBox(height: _actionsGap),
          _enters(
            _actionsAfterMs,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _side),
              child: Row(
                children: [
                  OnboardingIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Voltar',
                    onPressed: onBack,
                    tones: tones,
                    size: OnboardingPrimaryButton.height,
                    radius: 16,
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: OnboardingPrimaryButton(
                      label: 'Continuar',
                      onPressed: selectedId == null ? null : onContinue,
                      tones: tones,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _content(BuildContext context, BoxConstraints constraints) {
    final grown = MediaQuery.textScalerOf(context).scale(100) / 90;
    final top = constraints.maxHeight < 420 ? 14.0 : 26.0;
    final free = constraints.maxHeight -
        top -
        _headerHeight * grown -
        _gridGap -
        _gap * (_rows - 1);
    final smallest = OnboardingSportCard.minHeightOf(context)
        .clamp(_smallestCard, double.infinity)
        .toDouble();
    final height = (free / _rows)
        .clamp(smallest, smallest > _largestCard ? smallest : _largestCard)
        .toDouble();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(_side, top, _side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _enters(_headerAfterMs, _header()),
          const SizedBox(height: _gridGap),
          for (var row = 0; row < _rows; row++) ...[
            if (row > 0) const SizedBox(height: _gap),
            _enters(_gridAfterMs + row * _rowEveryMs, _row(row, height)),
          ],
        ],
      ),
    );
  }

  Widget _enters(double after, Widget child) => OnboardingEntrance(
        controller: controller,
        progress: () => controller.motion.entered(after),
        child: child,
      );

  Widget _header() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Passo 1 de ${AthleteOnboardingOptions.totalSteps}',
                        style: AppTypography.soraRegular(
                          fontSize: onboardingTextSize(13),
                          height: 16 / 13,
                          color: tones.accentText,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Semantics(
                        header: true,
                        // Numa linha só: quebrado, tomaria o lugar dos esportes.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Seu esporte principal?',
                            style: AppTypography.soraRegular(
                              fontSize: onboardingTextSize(24),
                              height: 30 / 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: tones.palette.text,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              OnboardingIconButton(
                icon: Icons.logout_rounded,
                label: 'Sair',
                onPressed: onSignOut,
                tones: tones,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 12),
            child: Text(
              'Escolhe um, aquele que você mais pratica.',
              style: AppTypography.ui(
                fontSize: onboardingTextSize(14.5),
                height: 20 / 14.5,
                color: tones.hintText,
              ),
            ),
          ),
        ],
      );

  Widget _row(int row, double height) {
    final options = AthleteOnboardingOptions.sports.skip(row * 2).take(2);
    return Row(
      children: [
        for (final (index, option) in options.indexed) ...[
          if (index > 0) const SizedBox(width: _gap),
          Expanded(
            child: OnboardingSportCard(
              option: option,
              isSelected: option.id == selectedId,
              isDimmed: selectedId != null && option.id != selectedId,
              height: height,
              onTap: () => onSelected(option.id),
            ),
          ),
        ],
      ],
    );
  }
}
