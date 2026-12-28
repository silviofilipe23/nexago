import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'agenda_sheet_tone.dart';

/// Uma linha dos cartões no fim de Próximos: ícone, título, frase e a seta.
class AgendaSheetLinkRow extends StatelessWidget {
  const AgendaSheetLinkRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    return Semantics(
      container: true,
      button: true,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 14, 8),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: tones.secondary),
                  const SizedBox(width: 13),
                  Expanded(child: _texts(tones)),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: tones.secondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(AgendaSheetTones tones) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
          height: 20 / 15,
          color: tones.ink,
        ),
      ),
      Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.25,
          height: 17 / 12.5,
          color: tones.secondary,
        ),
      ),
    ],
  );
}

/// Fim de Próximos. As [AgendaSheetLinkRow] de [extras] entram no mesmo cartão
/// da assinatura do calendário; qualquer outro widget vem antes, solto.
class AgendaSheetFooter extends StatelessWidget {
  const AgendaSheetFooter({
    super.key,
    required this.extras,
    required this.onSubscribeCalendar,
  });

  final List<Widget> extras;
  final VoidCallback onSubscribeCalendar;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final links = [
      ...extras.whereType<AgendaSheetLinkRow>(),
      AgendaSheetLinkRow(
        icon: Icons.edit_calendar_outlined,
        title: 'Assinar no calendário do celular',
        subtitle: 'Sua agenda junto com a do telefone',
        onTap: onSubscribeCalendar,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final extra in extras)
            if (extra is! AgendaSheetLinkRow) extra,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Material(
              color: tones.card,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: tones.hairline),
              ),
              child: Column(
                children: [
                  for (final (index, link) in links.indexed) ...[
                    if (index > 0) Divider(height: 1, color: tones.hairline),
                    link,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista vazia: uma frase, a explicação e, se houver, o que fazer.
class AgendaSheetEmpty extends StatelessWidget {
  const AgendaSheetEmpty({
    super.key,
    required this.title,
    this.hint,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final hint = this.hint;
    final actionLabel = this.actionLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.soraRegular(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
              height: 26 / 20,
              color: tones.ink,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                hint,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  height: 21 / 14,
                  color: tones.secondary,
                ),
              ),
            ),
          if (actionLabel != null && onAction != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brand,
                  foregroundColor: AppColors.black,
                  minimumSize: const Size(44, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  actionLabel,
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    letterSpacing: -0.35,
                    color: AppColors.black,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
