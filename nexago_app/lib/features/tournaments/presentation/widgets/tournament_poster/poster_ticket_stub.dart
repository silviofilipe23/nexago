import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';

/// Canhoto do ingresso: o último resultado, a posição no grupo e o jogo
/// seguinte, separados da foto pelo picote.
class PosterTicketStub extends StatelessWidget {
  const PosterTicketStub({
    super.key,
    required this.ticket,
    required this.onOpenMatch,
    this.onOpenGroup,
  });

  final PosterTicket ticket;
  final ValueChanged<String> onOpenMatch;
  final ValueChanged<PosterTicketGroup>? onOpenGroup;

  /// Sem nada disso o canhoto não existe.
  static bool hasContent(PosterTicket ticket) =>
      ticket.lastResult != null || ticket.group != null || ticket.next != null;

  @override
  Widget build(BuildContext context) {
    if (!hasContent(ticket)) return const SizedBox.shrink();
    final colors = context.themeColors;
    final result = ticket.lastResult;
    final group = ticket.group;
    final next = ticket.next;
    final openGroup = onOpenGroup;
    final hasColumns = result != null || group != null;

    return CustomPaint(
      foregroundPainter: _PerforationPainter(
        notch: colors.canvas,
        // No claro a borda é foto escura contra canhoto claro: ali o picote só
        // aparece furado na cor do fundo.
        dash: colors.isDark
            ? colors.onSurface.withValues(alpha: 0.2)
            : colors.canvas,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(AppRadii.xl),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            4,
            AppSpacing.screenH,
            4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasColumns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (result != null)
                      Expanded(
                        child: _ResultColumn(
                          result: result,
                          onTap: () => onOpenMatch(result.matchId),
                        ),
                      ),
                    if (result != null && group != null)
                      const SizedBox(width: 20),
                    if (group != null)
                      Expanded(
                        child: _GroupColumn(
                          group: group,
                          onTap: openGroup == null
                              ? null
                              : () => openGroup(group),
                        ),
                      ),
                  ],
                ),
              if (hasColumns && next != null)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: AppBorders.baseSide(colors).color,
                ),
              if (next != null)
                _NextRow(next: next, onTap: () => onOpenMatch(next.matchId)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picote na borda de cima: dois recortes redondos nas laterais, metade sobre
/// a foto e metade sobre o canhoto, e a linha tracejada entre eles.
class _PerforationPainter extends CustomPainter {
  const _PerforationPainter({required this.notch, required this.dash});

  static const double _notchRadius = 12;
  static const double _dashLength = 6;
  static const double _dashGap = 4;
  static const double _dashWidth = 2;

  final Color notch;
  final Color dash;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = dash
      ..strokeWidth = _dashWidth;
    const start = _notchRadius + _dashGap;
    final end = size.width - start;
    // Os traços fecham certo dos dois lados, seja qual for a largura.
    final count = ((end - start + _dashGap) / (_dashLength + _dashGap)).floor();
    final used = count * _dashLength + (count - 1) * _dashGap;
    var x = start + (end - start - used) / 2;
    for (var i = 0; i < count; i++) {
      canvas.drawLine(Offset(x, 0), Offset(x + _dashLength, 0), line);
      x += _dashLength + _dashGap;
    }

    final hole = Paint()..color = notch;
    canvas
      ..drawCircle(Offset.zero, _notchRadius, hole)
      ..drawCircle(Offset(size.width, 0), _notchRadius, hole);
  }

  @override
  bool shouldRepaint(_PerforationPainter oldDelegate) =>
      oldDelegate.notch != notch || oldDelegate.dash != dash;
}

class _ResultColumn extends StatelessWidget {
  const _ResultColumn({required this.result, required this.onTap});

  final PosterTicketResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = spotlightToneColor(context, result.tone);
    final icon = switch (result.tone) {
      SpotlightTone.win => Icons.check_rounded,
      SpotlightTone.live => Icons.close_rounded,
      _ => null,
    };
    return PosterPressable(
      onTap: onTap,
      semanticLabel:
          '${result.title}, ${result.score.replaceAll(' × ', ' a ')}, '
          'contra ${result.opponentsLabel}',
      child: _StubColumn(
        label: result.title,
        labelColor: tone,
        leading: icon == null ? null : Icon(icon, size: 16, color: tone),
        value: result.score,
        valueStyle: AppTypography.mono(
          fontSize: 28,
          color: context.themeColors.onSurface,
          height: 36 / 28,
          letterSpacing: -1,
        ),
        caption: result.opponentsLabel,
      ),
    );
  }
}

class _GroupColumn extends StatelessWidget {
  const _GroupColumn({required this.group, required this.onTap});

  final PosterTicketGroup group;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: [
        group.title,
        group.rankLabel,
        if (group.caption != null) group.caption!,
      ].join(', '),
      child: _StubColumn(
        label: group.title,
        labelColor: posterSecondary(context),
        trailing: onTap == null
            ? null
            : Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.onSurfaceMuted,
              ),
        value: group.rankLabel,
        valueStyle: AppTypography.soraRegular(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: colors.onSurface,
          height: 36 / 28,
          letterSpacing: -0.8,
        ),
        caption: group.caption,
      ),
    );
  }
}

/// Rótulo, valor grande e apoio: o miolo das duas colunas do canhoto.
class _StubColumn extends StatelessWidget {
  const _StubColumn({
    required this.label,
    required this.labelColor,
    required this.value,
    required this.valueStyle,
    this.leading,
    this.trailing,
    this.caption,
  });

  final String label;
  final Color labelColor;
  final String value;
  final TextStyle valueStyle;
  final Widget? leading;
  final Widget? trailing;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final caption = this.caption ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 20),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 4)],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                      height: 16 / 12,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, maxLines: 1, style: valueStyle),
            ),
          ),
          if (caption.isNotEmpty)
            Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: posterSecondary(context),
                height: 16 / 12,
              ),
            ),
        ],
      ),
    );
  }
}

/// "17:00  Quadra 2 · Tati Melo e Nina Costa".
class _NextRow extends StatelessWidget {
  const _NextRow({required this.next, required this.onTap});

  final PosterTicketNext next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Próximo jogo, ${next.timeLabel}, ${next.detail}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Text(
                next.timeLabel,
                maxLines: 1,
                style: AppTypography.mono(
                  fontSize: 14,
                  color: colors.onSurface,
                  height: 20 / 14,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  next.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: posterSecondary(context),
                    height: 20 / 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
