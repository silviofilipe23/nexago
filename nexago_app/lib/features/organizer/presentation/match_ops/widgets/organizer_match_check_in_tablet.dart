import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';

import '../../../domain/match_ops/match_ops_models.dart';
import 'organizer_match_check_in_tablet_team_card.dart';

export 'organizer_match_check_in_tablet_team_card.dart' show CheckInTabletSide;

/// Check-in da partida no tablet (iPad): tolerância, quadras em grade com a
/// ocupação de agora, as duas duplas lado a lado com fotos grandes e a doca
/// de liberação embaixo. O celular segue com a lista de sempre.
class CheckInTabletLayout extends StatelessWidget {
  const CheckInTabletLayout({
    super.key,
    required this.kicker,
    required this.onBack,
    required this.toleranceMin,
    required this.scheduleTime,
    required this.courts,
    required this.busyCourtIds,
    required this.selectedCourtId,
    required this.courtLabel,
    required this.assigningCourt,
    required this.onCourtSelected,
    required this.sideA,
    required this.sideB,
    required this.upcoming,
    required this.checkInComplete,
    required this.hasCourt,
    required this.canRelease,
    required this.releasing,
    required this.onRelease,
  });

  final String kicker;
  final VoidCallback onBack;
  final int toleranceMin;
  final DateTime? scheduleTime;
  final List<TournamentCourt> courts;

  /// Quadras com outra partida em jogo agora.
  final Set<String> busyCourtIds;
  final String selectedCourtId;
  final String courtLabel;
  final bool assigningCourt;
  final ValueChanged<String> onCourtSelected;
  final CheckInTabletSide sideA;
  final CheckInTabletSide sideB;

  /// Próximas chamadas, já montadas pela página.
  final List<Widget> upcoming;
  final bool checkInComplete;
  final bool hasCourt;
  final bool canRelease;
  final bool releasing;
  final VoidCallback onRelease;

  static const double _maxWidth = 1120;

  @override
  Widget build(BuildContext context) {
    final presentCount = [sideA.status, sideB.status]
        .where((s) => s == MatchCheckInStatus.present)
        .length;
    Widget bounded(Widget child) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: child,
          ),
        );

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                bounded(_Header(kicker: kicker, onBack: onBack)),
                const SizedBox(height: 24),
                bounded(
                  CheckInToleranceBanner(
                    toleranceMin: toleranceMin,
                    scheduleTime: scheduleTime,
                  ),
                ),
                const SizedBox(height: 24),
                bounded(
                  _CourtSection(
                    courts: courts,
                    busyCourtIds: busyCourtIds,
                    selectedCourtId: selectedCourtId,
                    courtLabel: courtLabel,
                    assigning: assigningCourt,
                    onSelected: onCourtSelected,
                  ),
                ),
                const SizedBox(height: 24),
                bounded(
                  _SectionTitle(
                    title: 'DUPLAS DA PARTIDA',
                    trailing: Text(
                      '$presentCount / 2 prontas',
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.themeColors.win,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                bounded(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: CheckInTabletTeamCard(side: sideA)),
                        const SizedBox(width: 16),
                        Expanded(child: CheckInTabletTeamCard(side: sideB)),
                      ],
                    ),
                  ),
                ),
                if (upcoming.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  bounded(const _SectionTitle(title: 'PRÓXIMAS CHAMADAS')),
                  const SizedBox(height: 12),
                  for (final row in upcoming)
                    bounded(
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: row,
                      ),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: bounded(
              CheckInReleaseDock(
                courtLabel: courtLabel,
                checkInComplete: checkInComplete,
                hasCourt: hasCourt,
                canRelease: canRelease,
                releasing: releasing,
                onRelease: onRelease,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.kicker, required this.onBack});

  final String kicker;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Tooltip(
          message: 'Voltar',
          child: Material(
            color: colors.surfaceCard,
            shape: CircleBorder(
              side: BorderSide(
                color: colors.onSurface.withValues(alpha: 0.1),
              ),
            ),
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kicker.isNotEmpty)
                Text(
                  kicker,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.brandText,
                    letterSpacing: 0.3,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'Check-in da partida',
                style: AppTypography.soraRegular(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.themeColors.onSurfaceMuted,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Faixa da tolerância: o relógio corre a partir do horário marcado e chega
/// a 00:00 quando a dupla ausente já pode levar W.O.
class CheckInToleranceBanner extends StatefulWidget {
  const CheckInToleranceBanner({
    super.key,
    required this.toleranceMin,
    this.scheduleTime,
  });

  final int toleranceMin;
  final DateTime? scheduleTime;

  @override
  State<CheckInToleranceBanner> createState() => _CheckInToleranceBannerState();
}

class _CheckInToleranceBannerState extends State<CheckInToleranceBanner> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    if (widget.scheduleTime != null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Quanto falta da tolerância; antes do horário marcado, ela inteira.
  Duration _remaining() {
    final total = Duration(minutes: widget.toleranceMin);
    final schedule = widget.scheduleTime;
    if (schedule == null) return total;
    final left = schedule.add(total).difference(nexagoEventNow());
    if (left > total) return total;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final remaining = _remaining();
    final expired = widget.scheduleTime != null && remaining == Duration.zero;
    final tone = expired ? AppColors.live : AppColors.brand;
    final toneText = expired ? colors.live : colors.brandText;
    final mm = remaining.inMinutes.toString().padLeft(2, '0');
    final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      key: const ValueKey('check-in-tolerance'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              expired ? Icons.flag_rounded : Icons.timer_outlined,
              color: toneText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expired
                      ? 'Prazo de tolerância esgotado'
                      : 'Tolerância de ${widget.toleranceMin} min',
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  expired
                      ? 'Sem comparecimento? Você já pode declarar W.O.'
                      : 'Após ${widget.toleranceMin} min sem comparecimento, '
                          'a dupla ausente recebe W.O.',
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration:
                      BoxDecoration(color: tone, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(
                  '$mm:$ss',
                  key: const ValueKey('check-in-tolerance-clock'),
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: toneText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourtSection extends StatelessWidget {
  const _CourtSection({
    required this.courts,
    required this.busyCourtIds,
    required this.selectedCourtId,
    required this.courtLabel,
    required this.assigning,
    required this.onSelected,
  });

  final List<TournamentCourt> courts;
  final Set<String> busyCourtIds;
  final String selectedCourtId;
  final String courtLabel;
  final bool assigning;
  final ValueChanged<String> onSelected;

  static const int _columns = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final selected = courtLabel.trim();
    final trailing = assigning
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(
            selected.isEmpty
                ? 'Nenhuma quadra escolhida'
                : '$selected selecionada',
            style: AppTypography.soraRegular(
              fontSize: 13,
              color:
                  selected.isEmpty ? colors.onSurfaceMuted : colors.brandText,
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(title: 'SELECIONAR QUADRA', trailing: trailing),
        const SizedBox(height: 12),
        if (courts.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Configure quadras no torneio para liberar a partida.',
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceMuted,
              ),
            ),
          )
        else
          Semantics(
            container: true,
            label: 'Quadra da partida',
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final width =
                    (constraints.maxWidth - gap * (_columns - 1)) / _columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final court in courts)
                      SizedBox(
                        width: width,
                        child: _CourtTile(
                          court: court,
                          selected: court.id == selectedCourtId,
                          busy: busyCourtIds.contains(court.id),
                          onTap: assigning ? null : () => onSelected(court.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _CourtTile extends StatelessWidget {
  const _CourtTile({
    required this.court,
    required this.selected,
    required this.busy,
    required this.onTap,
  });

  final TournamentCourt court;
  final bool selected;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final name = court.name.trim().isNotEmpty ? court.name.trim() : court.id;
    final dot = busy ? AppColors.brand : AppColors.win;
    final statusText = busy ? colors.brandText : colors.win;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: selected
            ? AppColors.brand
            : colors.onSurface.withValues(alpha: 0.1),
        width: selected ? 2 : 1,
      ),
    );
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$name, ${busy ? 'em jogo' : 'livre agora'}',
      excludeSemantics: true,
      child: Material(
        key: ValueKey('check-in-court-${court.id}'),
        color: selected
            ? AppColors.brand.withValues(alpha: 0.15)
            : colors.surfaceCard,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration:
                          BoxDecoration(color: dot, shape: BoxShape.circle),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  busy ? 'EM JOGO' : 'LIVRE AGORA',
                  style: AppTypography.soraRegular(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: statusText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Doca de baixo: o que falta para liberar e o botão de liberar.
class CheckInReleaseDock extends StatelessWidget {
  const CheckInReleaseDock({
    super.key,
    required this.courtLabel,
    required this.checkInComplete,
    required this.hasCourt,
    required this.canRelease,
    required this.releasing,
    required this.onRelease,
  });

  final String courtLabel;
  final bool checkInComplete;
  final bool hasCourt;
  final bool canRelease;
  final bool releasing;
  final VoidCallback onRelease;

  String get _buttonLabel {
    if (releasing) return 'Liberando…';
    if (canRelease) return 'Liberar partida';
    if (checkInComplete && !hasCourt) return 'Defina a quadra';
    return 'Aguardando check-in';
  }

  (String, String) get _summary {
    final court = courtLabel.trim();
    final onCourt = court.isEmpty ? '' : ' na $court';
    if (canRelease) {
      return (
        'Tudo pronto$onCourt',
        'As duas duplas confirmaram presença. Pode liberar o placar.',
      );
    }
    if (checkInComplete) {
      return (
        'Falta escolher a quadra',
        'As duas duplas chegaram. Escolha a quadra para liberar a partida.',
      );
    }
    return (
      'Aguardando confirmação das duplas',
      'Confirme o check-in das duas duplas para liberar a partida$onCourt.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (title, subtitle) = _summary;
    return Container(
      key: const ValueKey('check-in-release-dock'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          FilledButton.icon(
            onPressed: (releasing || !canRelease) ? null : onRelease,
            icon: releasing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.black,
                    ),
                  )
                : const Icon(Icons.play_arrow_rounded, size: 20),
            label: Text(_buttonLabel),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brand,
              foregroundColor: AppColors.black,
              disabledBackgroundColor: colors.surfaceRaised,
              disabledForegroundColor: colors.onSurfaceMuted,
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 14,
              ),
              shape: const StadiumBorder(),
              textStyle: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
