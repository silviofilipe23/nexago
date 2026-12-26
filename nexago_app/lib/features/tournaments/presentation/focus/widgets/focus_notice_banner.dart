import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../data/tournament_announcements_repository.dart';
import 'focus_glyph.dart';

/// O último aviso do organizador, como uma notificação: uma linha, com a hora.
/// O toque abre a folha com todos, por extenso.
class FocusNoticeBanner extends StatelessWidget {
  const FocusNoticeBanner({
    super.key,
    required this.announcements,
    required this.timeOf,
  });

  /// Do mais novo para o mais antigo, como vêm do repositório. Não vazia.
  final List<TournamentAnnouncement> announcements;
  final String Function(DateTime at) timeOf;

  String _time(TournamentAnnouncement a) =>
      a.createdAt == null ? '' : timeOf(a.createdAt!);

  void _openAll(BuildContext context) {
    showProfessorLinksSheet<void>(
      context,
      builder: (_) => ProfessorLinksSheetBody(
        title: 'Avisos do organizador',
        children: [
          for (final a in announcements)
            _NoticeRow(time: _time(a), message: a.message),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latest = announcements.first;
    final time = _time(latest);
    final others = announcements.length - 1;

    final banner = Semantics(
      button: true,
      label: [
        'Aviso do organizador${time.isEmpty ? '' : ', $time'}: '
            '${latest.message}',
        if (others > 0) 'Mais $others ${others == 1 ? 'aviso' : 'avisos'}',
      ].join('. '),
      excludeSemantics: true,
      onTap: () => _openAll(context),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: AppColors.surfaceSheet,
          shape: StadiumBorder(
            side: BorderSide(
              color: AppColors.onSurface.withValues(alpha: 0.08),
            ),
          ),
          shadows: [
            BoxShadow(
              color: AppColors.canvas.withValues(alpha: 0.7),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('focus-notice'),
            onTap: () => _openAll(context),
            borderRadius: AppRadii.pillAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 16, 0),
                child: Row(
                  children: [
                    const FocusGlyphIcon(
                      FocusGlyph.megaphone,
                      size: 20,
                      color: AppColors.pending,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        latest.message,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      others > 0 && time.isEmpty
                          ? '+$others'
                          : others > 0
                          ? '$time · +$others'
                          : time,
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) return banner;
    return TweenAnimationBuilder<double>(
      // Aviso novo desce de novo: é assim que o atleta percebe que chegou.
      key: ValueKey(latest.id),
      tween: Tween(begin: -16, end: 0),
      duration: AppMotion.slow,
      curve: AppMotion.curve,
      child: banner,
      builder: (context, dy, child) =>
          Transform.translate(offset: Offset(0, dy), child: child),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.time, required this.message});

  final String time;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (time.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              time,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.onSurfaceMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
        Expanded(
          child: Text(
            message,
            style: AppTypography.bodyM.copyWith(color: AppColors.onSurface),
          ),
        ),
      ],
    );
  }
}
