import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'team_profile_palette.dart';

/// Margem lateral do conteúdo da folha.
const double kTeamProfileGutter = 20;

/// Título de seção com algo na ponta direita.
class TeamProfileSectionTitle extends StatelessWidget {
  const TeamProfileSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTypography.soraRegular(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 24 / 18,
                color: TeamProfilePalette.of(context).ink,
              ),
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing],
      ],
    );
  }
}

/// Texto de apoio da folha (12,5/600).
class TeamProfileSupportText extends StatelessWidget {
  const TeamProfileSupportText(this.text, {super.key, this.maxLines});

  final String text;
  final int? maxLines;

  static TextStyle styleOf(BuildContext context) => AppTypography.soraRegular(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 17 / 12.5,
    color: TeamProfilePalette.of(context).muted,
  );

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: styleOf(context),
  );
}

/// Seção sem nada para mostrar, ou cujo histórico não carregou.
class TeamProfileNote extends StatelessWidget {
  const TeamProfileNote(this.text, {super.key});

  static const String historyFailed =
      'Não foi possível carregar o histórico. Puxe a tela para baixo para '
      'tentar de novo.';

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.soraRegular(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: TeamProfilePalette.of(context).muted,
    ),
  );
}

/// Linhas à espera do histórico. Com movimento reduzido, não pulsam.
class TeamProfileRowsSkeleton extends StatelessWidget {
  const TeamProfileRowsSkeleton({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) => TeamProfileSkeletonGroup(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(
            height: 62,
            child: Row(
              children: [
                const NexaSkeleton(width: 34, height: 24),
                const SizedBox(width: 26),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: i.isEven ? 0.8 : 0.6,
                        child: const NexaSkeleton(height: 13),
                      ),
                      const SizedBox(height: 9),
                      const FractionallySizedBox(
                        widthFactor: 0.45,
                        child: NexaSkeleton(height: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Um "Carregando" só para o leitor de tela, e o pulso desligado com movimento
/// reduzido.
class TeamProfileSkeletonGroup extends StatelessWidget {
  const TeamProfileSkeletonGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando',
    excludeSemantics: true,
    child: TickerMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: child,
    ),
  );
}
