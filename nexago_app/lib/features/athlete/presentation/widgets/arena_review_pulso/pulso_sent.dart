import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_form_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_dock.dart';
import 'pulso_look.dart';

/// Fim da avaliação, embaixo das estrelas: confirma, mostra o XP e, com nota boa,
/// oferece "Jogar de novo" no mesmo horário.
class PulsoSent extends StatelessWidget {
  const PulsoSent({
    super.key,
    required this.arenaName,
    required this.rating,
    required this.rebook,
    required this.onRebook,
  });

  final String arenaName;
  final int rating;
  final ArenaReviewRebookSuggestion? rebook;
  final VoidCallback onRebook;

  /// Sem o cartão, o texto fica um pouco acima do botão.
  static const double _bottomAlone = 40;
  static const double _bottomWithCard = 12;

  @override
  Widget build(BuildContext context) {
    final suggestion = rebook;
    return Padding(
      key: const ValueKey('arena-review-success'),
      padding: EdgeInsets.fromLTRB(
        ArenaPulsoMetrics.margin,
        16,
        ArenaPulsoMetrics.margin,
        suggestion == null ? _bottomAlone : _bottomWithCard,
      ),
      child: Column(
        children: [
          PulsoRise(delay: const Duration(milliseconds: 80), child: _title()),
          const SizedBox(height: 6),
          PulsoRise(
            delay: const Duration(milliseconds: 140),
            child: _message(),
          ),
          const SizedBox(height: 14),
          const PulsoRise(
            delay: Duration(milliseconds: 200),
            child: _XpEarned(),
          ),
          if (suggestion != null) ...[
            const SizedBox(height: 20),
            PulsoRise(
              delay: const Duration(milliseconds: 260),
              child: _RebookCard(suggestion: suggestion, onRebook: onRebook),
            ),
          ],
        ],
      ),
    );
  }

  Widget _title() => Semantics(
        header: true,
        liveRegion: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Avaliação enviada',
            maxLines: 1,
            style: SumulaType.sora(
              34,
              line: 40,
              weight: FontWeight.w800,
              spacing: -1.53,
              color: PulsoLook.text,
            ).copyWith(
              shadows: [
                Shadow(
                  color: PulsoLook.shade(0.8),
                  blurRadius: 24,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _message() => Text(
        arenaReviewSentMessage(arenaName, rating),
        textAlign: TextAlign.center,
        style: SumulaType.sora(
          14,
          line: 21,
          weight: FontWeight.w400,
          color: PulsoLook.textSoft,
        ).copyWith(
          shadows: [Shadow(color: PulsoLook.shade(0.8), blurRadius: 10)],
        ),
      );
}

class _XpEarned extends StatelessWidget {
  const _XpEarned();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          // Base escura por baixo do laranja: sobre a foto clara ele sumiria.
          color: Color.alphaBlend(
            AppColors.brand.withValues(alpha: 0.16),
            PulsoLook.shade(0.55),
          ),
          borderRadius: AppRadii.pillAll,
          border: Border.all(
            color: PulsoLook.brandMark.withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          '+$arenaReviewXp XP no seu progresso',
          style: SumulaType.sora(
            13,
            line: 18,
            weight: FontWeight.w600,
            color: PulsoLook.brandText,
          ),
        ),
      );
}

class _RebookCard extends StatelessWidget {
  const _RebookCard({required this.suggestion, required this.onRebook});

  final ArenaReviewRebookSuggestion suggestion;
  final VoidCallback onRebook;

  static const _radius = BorderRadius.all(Radius.circular(28));

  /// Vidro sem desfoque: atrás dele a foto já é só escuro.
  static const Color _fill = Color(0x992C292C);
  static const double _sideBySideScale = 1.15;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('arena-review-rebook'),
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        decoration: const BoxDecoration(color: _fill, borderRadius: _radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(color: PulsoLook.white(0.14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _summary(context),
            ),
            const SizedBox(height: 20),
            PulsoBrandButton(
              key: const ValueKey('arena-review-rebook-open'),
              label: 'Ver horários',
              onTap: onRebook,
            ),
          ],
        ),
      );

  /// Horário ao lado do título; com letra grande, embaixo.
  Widget _summary(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) > _sideBySideScale;
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_where(), const SizedBox(height: 10), _when()],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _where()),
        const SizedBox(width: 8),
        _when(),
      ],
    );
  }

  Widget _where() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Jogar de novo',
            style: SumulaType.sora(
              20,
              line: 26,
              weight: FontWeight.w700,
              spacing: -0.6,
              color: PulsoLook.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            suggestion.whereLabel,
            style: SumulaType.sora(
              13,
              line: 18,
              weight: FontWeight.w400,
              color: PulsoLook.textSoft,
            ),
          ),
        ],
      );

  Widget _when() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: PulsoLook.white(0.12),
          borderRadius: AppRadii.pillAll,
        ),
        child: Text(
          suggestion.whenLabel,
          style: SumulaType.sora(
            13,
            line: 18,
            weight: FontWeight.w700,
            color: PulsoLook.text,
          ),
        ),
      );
}
