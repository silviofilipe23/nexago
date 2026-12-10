import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/formatting/app_currency_format.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../../arenas/domain/arena_court.dart';
import '../../arenas/domain/arena_sport_codes.dart';
import '../domain/arena_plan.dart';
import '../domain/arena_plan_providers.dart';
import '../domain/arena_providers.dart';
import 'plan/widgets/arena_plan_gate.dart';
import 'widgets/arena_async_state.dart';
import 'widgets/arena_court_form_sheet.dart';
import 'widgets/arena_dashboard_tokens.dart';

class ArenaCourtsPage extends ConsumerWidget {
  const ArenaCourtsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(arenaModuleConfigProvider);
    final managed = ref.watch(managedArenaIdProvider);
    final courtsAsync = ref.watch(arenaManagedCourtsProvider);

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        child: FadeSlideIn(
          child: managed.when(
            data: (arenaId) {
              if (arenaId == null || arenaId.isEmpty) {
                return _NoArenaMessage(configTitle: config.title);
              }
              return courtsAsync.when(
                data: (courts) => _CourtsBody(arenaId: arenaId, courts: courts),
                loading: () =>
                    const ArenaLoadingState(label: 'Carregando quadras...'),
                error: (e, _) =>
                    ArenaErrorState(message: 'Erro ao carregar quadras.\n$e'),
              );
            },
            loading: () =>
                const ArenaLoadingState(label: 'Carregando arena...'),
            error: (e, _) => ArenaErrorState(message: '$e'),
          ),
        ),
      ),
    );
  }
}

class _CourtsHeader extends StatelessWidget {
  const _CourtsHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
      child: Row(
        children: [
          Material(
            color: context.themeColors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onBack,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: context.themeColors.onSurface,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Quadras',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.themeColors.onSurface,
              ),
            ),
          ),
          SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _CourtsBody extends ConsumerWidget {
  const _CourtsBody({required this.arenaId, required this.courts});

  final String arenaId;
  final List<ArenaCourt> courts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthlyAsync = ref.watch(arenaCourtMonthlyBookingsProvider(arenaId));
    final monthly = monthlyAsync.valueOrNull ?? const <String, int>{};
    final maxCourts = ref.watch(managedArenaMaxCourtsProvider);
    final atLimit = maxCourts != null && courts.length >= maxCourts;
    final planStatus = ref.watch(managedArenaPlanStatusProvider).valueOrNull ??
        ArenaPlanStatus.none;

    void onAddCourt() {
      if (atLimit) {
        // O upsell tem de apontar o degrau seguinte: o Pro também tem teto (5),
        // então mandar uma arena Pro "assinar o Pro" vende o plano que ela já
        // tem. Mesma mensagem do painel Angular (`panel-courts.component.ts`).
        final nextTier = nextCourtsTierFor(
          planStatus.tier,
          entitled: planStatus.entitled,
        );
        final nextPlan = arenaPlanByTier(nextTier);
        final nextMax = maxCourtsFor(nextTier, entitled: true);
        showArenaPlanUpsellSheet(
          context,
          capability: ArenaCapability.multiUnidade,
          icon: Icons.grid_view_rounded,
          badge: nextPlan == null ? null : 'Plano ${nextPlan.name}',
          title: 'Limite de quadras atingido',
          description: nextPlan == null
              ? 'O plano atual permite até $maxCourts quadras.'
              : 'O plano atual permite até $maxCourts quadras. Assine o '
                  '${nextPlan.name} para cadastrar '
                  '${nextMax == null ? 'quantas precisar' : 'até $nextMax'}.',
        );
        return;
      }
      _openCourtSheet(context, arenaId: arenaId);
    }

    final maintenanceCount = courts.where((c) => c.isMaintenance).length;
    final activeCount = courts.length - maintenanceCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CourtsHeader(onBack: () => context.pop()),
        Expanded(
          child: courts.isEmpty
              ? _EmptyCourts(onAdd: onAddCourt)
              : NexaReadableInset(
                  builder: (_, inset) => ListView(
                    padding: EdgeInsets.fromLTRB(
                        ArenaDashboardTokens.horizontalPadding + inset,
                        16,
                        ArenaDashboardTokens.horizontalPadding + inset,
                        28),
                    children: [
                      _CourtsSummaryHeader(
                        total: courts.length,
                        active: activeCount,
                        maintenance: maintenanceCount,
                      ),
                      SizedBox(height: 16),
                      for (var i = 0; i < courts.length; i++) ...[
                        if (i > 0) SizedBox(height: 10),
                        staggeredFadeSlide(
                          index: i,
                          child: _CourtCard(
                            court: courts[i],
                            monthlyBookings: monthly[courts[i].id] ?? 0,
                            onEdit: () => _openCourtSheet(
                              context,
                              arenaId: arenaId,
                              existing: courts[i],
                            ),
                            onDelete: () => _confirmDelete(
                              context,
                              ref,
                              arenaId: arenaId,
                              court: courts[i],
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: 14),
                      _AddCourtButton(onTap: onAddCourt),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _CourtsSummaryHeader extends StatelessWidget {
  const _CourtsSummaryHeader({
    required this.total,
    required this.active,
    required this.maintenance,
  });

  final int total;
  final int active;
  final int maintenance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quadraLabel = total == 1 ? 'quadra' : 'quadras';

    return RichText(
      text: TextSpan(
        style: theme.textTheme.bodyMedium?.copyWith(
          color: context.themeColors.onSurfaceMuted,
          fontWeight: FontWeight.w500,
        ),
        children: [
          TextSpan(
            text: '$total $quadraLabel',
            style: TextStyle(
              color: context.themeColors.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: ' · $active ativa${active == 1 ? '' : 's'}'),
          if (maintenance > 0) TextSpan(text: ' · $maintenance em manutenção'),
        ],
      ),
    );
  }
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({
    required this.court,
    required this.monthlyBookings,
    required this.onEdit,
    required this.onDelete,
  });

  final ArenaCourt court;
  final int monthlyBookings;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typeLabel = court.sportTypesLabel;
    final subtitleParts = <String>[typeLabel];
    if (court.dimensionsLabel != null && court.dimensionsLabel!.isNotEmpty) {
      subtitleParts.add(court.dimensionsLabel!);
    }
    final subtitle = subtitleParts.join(' · ');
    final priceLabel =
        court.basePricePerHourReais != null && court.basePricePerHourReais! > 0
        ? '${formatBRL(court.basePricePerHourReais!)} / h'
        : null;

    return DecoratedBox(
      decoration: ArenaDashboardTokens.cardDecoration(context,
        color: context.themeColors.surfaceRaised,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CourtIconBadge(),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          court.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: context.themeColors.onSurface,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      _CourtStatusBadge(isMaintenance: court.isMaintenance),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.themeColors.onSurfaceMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 6),
                  if (priceLabel != null)
                    Text(
                      priceLabel,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand,
                      ),
                    ),
                  if (priceLabel != null) SizedBox(height: 4),
                  RichText(
                    text: TextSpan(
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.themeColors.onSurfaceMuted,
                        fontWeight: FontWeight.w500,
                      ),
                      children: [
                        TextSpan(
                          text: '$monthlyBookings',
                          style: TextStyle(
                            color: AppColors.brand,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const TextSpan(text: ' reservas no mês'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            _CourtActionButton(
              icon: Icons.edit_outlined,
              iconColor: context.themeColors.onSurface,
              onTap: onEdit,
            ),
            SizedBox(width: 6),
            _CourtActionButton(
              icon: Icons.delete_outline_rounded,
              iconColor: context.themeColors.live,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _CourtIconBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF8A4A), AppColors.brand, Color(0xFFE5560E)],
        ),
      ),
      child: Icon(
        Icons.grid_view_rounded,
        color: AppColors.white,
        size: 22,
      ),
    );
  }
}

class _CourtStatusBadge extends StatelessWidget {
  const _CourtStatusBadge({required this.isMaintenance});

  final bool isMaintenance;

  @override
  Widget build(BuildContext context) {
    final label = isMaintenance ? 'MANUTENÇÃO' : 'ATIVA';
    final color = isMaintenance ? AppColors.pending : AppColors.win;
    final bg = color.withValues(alpha: 0.14);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          // A 95% o tom do claro fica abaixo de 4,5:1 sobre o card elevado:
          // no claro ele vai opaco. O escuro segue como era.
          color: context.themeColors.isDark
              ? color.withValues(alpha: 0.95)
              : context.themeColors.readableTone(color),
          fontWeight: FontWeight.w800,
          fontSize: 9,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _CourtActionButton extends StatelessWidget {
  const _CourtActionButton({
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.themeColors.surfaceSheet,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.25),
            ),
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}

class _AddCourtButton extends StatelessWidget {
  const _AddCourtButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sportsPreview = kCourtSportOptions.take(3).map((o) => o.label).join(', ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: AppColors.brand.withValues(alpha: 0.45),
            radius: 14,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: AppColors.brand,
                    size: 24,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Adicionar nova quadra',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '$sportsPreview…',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.themeColors.onSurfaceMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dashWidth = 6.0;
    const dashSpace = 5.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        final extractPath = metric.extractPath(
          distance,
          next.clamp(0.0, metric.length),
        );
        canvas.drawPath(extractPath, paint);
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _NoArenaMessage extends StatelessWidget {
  const _NoArenaMessage({required this.configTitle});

  final String configTitle;

  @override
  Widget build(BuildContext context) {
    return ArenaEmptyState(
      title: 'Arena não encontrada',
      message:
          'Nenhuma arena vinculada ao seu usuário como gestor de $configTitle.',
      icon: Icons.storefront_outlined,
    );
  }
}

class _EmptyCourts extends StatelessWidget {
  const _EmptyCourts({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Spacer(),
          const ArenaEmptyState(
            title: 'Nenhuma quadra cadastrada',
            message:
                'Adicione a primeira quadra para liberar horários na agenda.',
            icon: Icons.sports_tennis_outlined,
          ),
          Spacer(),
          _AddCourtButton(onTap: onAdd),
        ],
      ),
    );
  }
}

Future<void> _openCourtSheet(
  BuildContext context, {
  required String arenaId,
  ArenaCourt? existing,
}) async {
  final ok = await ArenaCourtFormSheet.show(
    context,
    arenaId: arenaId,
    existing: existing,
  );
  if (!ok || !context.mounted) return;
  showAppSnackBar(
    context,
    existing != null ? 'Quadra atualizada.' : 'Quadra criada.',
  );
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref, {
  required String arenaId,
  required ArenaCourt court,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: context.themeColors.surfaceSheet,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Remover quadra?'),
      content: Text(
        '“${court.name}” será removida. Horários já vinculados a esta quadra podem ficar inconsistentes.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.live),
          child: Text('Remover'),
        ),
      ],
    ),
  );

  if (ok != true || !context.mounted) return;

  try {
    await ref
        .read(courtServiceProvider)
        .deleteCourt(arenaId: arenaId, courtId: court.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Quadra removida.');
  } on CourtServiceException catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(context, e.message, isError: true);
  } catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(context, 'Não foi possível remover: $e', isError: true);
  }
}
