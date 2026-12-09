import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../class_agreements/application/class_agreements_providers.dart';
import '../../../../class_agreements/presentation/widgets/class_agreements_entry_points.dart'
    show classPlanSignupLocation;
import '../../../../schedule_plans/application/schedule_plans_providers.dart';
import '../../../../schedule_plans/domain/schedule_plan_logic.dart';
import '../../../../schedule_plans/domain/schedule_plan_models.dart';
import '../../../../schedule_plans/presentation/schedule_plans_routes.dart';
import '../../../../schedule_plans/presentation/widgets/schedule_plan_ui.dart';

/// Peças da aba Jogar no desenho do canvas: título de seção, cartão em lista
/// (linhas com ícone, texto e valor à direita) e a seção "Planos".

/// Título de seção da aba Jogar (15, w800), com algo à direita se preciso.
class ArenaDetailPlaySectionTitle extends StatelessWidget {
  const ArenaDetailPlaySectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: context.themeColors.onSurface,
      ),
    );
    final trailing = this.trailing;
    if (trailing == null) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [Expanded(child: text), trailing],
    );
  }
}

/// Caixa da aba Jogar: fundo de cartão, borda fina, cantos de 16.
BoxDecoration arenaDetailPlayCardDecoration(
  BuildContext context, {
  Color? borderColor,
}) {
  final colors = context.themeColors;
  return BoxDecoration(
    color: colors.surfaceCard,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: borderColor ?? colors.outline.withValues(alpha: 0.4),
    ),
  );
}

/// Cartão com linhas separadas por um fio.
class ArenaDetailListCard extends StatelessWidget {
  const ArenaDetailListCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final divider = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Divider(
        height: 1,
        thickness: 1,
        color: context.themeColors.outline.withValues(alpha: 0.4),
      ),
    );
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: arenaDetailPlayCardDecoration(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) divider,
                row,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Linha do cartão: ícone laranja, título e linha de apoio; à direita, um
/// valor e a legenda dele (ex.: "R$ 280" / "por mês").
class ArenaDetailListRow extends StatelessWidget {
  const ArenaDetailListRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.value,
    this.valueCaption,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? value;
  final String? valueCaption;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final value = this.value;
    final caption = this.valueCaption;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: colors.brandText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (value != null && value.isNotEmpty) ...[
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    if (caption != null && caption.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Planos": plano de aulas (quando a arena abriu contratação pelo app) e
/// horário fixo (quando há plano de horário publicado), num cartão só. Some
/// sem nenhum dos dois.
class ArenaDetailPlansSection extends ConsumerWidget {
  const ArenaDetailPlansSection({
    super.key,
    required this.arenaId,
    this.topSpacing = 14,
  });

  final String arenaId;
  final double topSpacing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classesOpen =
        ref.watch(arenaClassSignupOpenProvider(arenaId)).valueOrNull == true;
    final plans =
        ref.watch(arenaActiveSchedulePlansProvider(arenaId)).valueOrNull ??
            const <SchedulePlan>[];
    if (!classesOpen && plans.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: topSpacing),
        const ArenaDetailPlaySectionTitle('Planos'),
        const SizedBox(height: 8),
        ArenaDetailListCard(
          rows: [
            if (classesOpen)
              ArenaDetailListRow(
                key: const Key('arena-detail-class-plans'),
                icon: Icons.school_outlined,
                title: 'Plano de aulas',
                subtitle: 'Turmas com vaga, contrato na hora',
                onTap: () => context.push(classPlanSignupLocation(arenaId)),
              ),
            if (plans.isNotEmpty) _schedulePlanRow(context, plans),
          ],
        ),
      ],
    );
  }

  Widget _schedulePlanRow(BuildContext context, List<SchedulePlan> plans) {
    final cheapest =
        plans.map((p) => p.monthlyPriceReais).reduce((a, b) => a < b ? a : b);
    final bestOff = plans
        .map(schedulePlanDiscountPercent)
        .whereType<int>()
        .fold<int>(0, (a, b) => a > b ? a : b);
    return ArenaDetailListRow(
      key: const Key('arena-detail-schedule-plans'),
      icon: Icons.calendar_month_outlined,
      title: 'Horário fixo',
      subtitle: [
        'Mesma quadra toda semana',
        if (bestOff > 0) 'até −$bestOff%',
      ].join(' · '),
      value: scheduleMoney(cheapest),
      valueCaption: plans.length == 1 ? 'por mês' : 'a partir, por mês',
      onTap: () => context.push(arenaSchedulePlansLocation(arenaId)),
    );
  }
}
