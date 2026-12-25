import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import 'find_professor_card_parts.dart';
import 'find_professor_style.dart';

/// A carta enquanto a busca não volta.
class FindProfessorCardSkeleton extends StatelessWidget {
  const FindProfessorCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      label: 'Buscando professores',
      excludeSemantics: true,
      child: FindProfessorCardShell(
        minHeight: 330,
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -36,
              child: Container(
                width: 256,
                height: 256,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.onSurface.withValues(alpha: 0.04),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 23, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NexaSkeleton(width: 96, height: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: NexaSkeleton(width: 176, height: 104),
                    ),
                  ),
                  SizedBox(height: 28),
                  NexaSkeleton(width: 150, height: 34),
                  SizedBox(height: 10),
                  NexaSkeleton(width: 210, height: 34),
                  SizedBox(height: 14),
                  NexaSkeleton(width: 110, height: 12),
                  SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: NexaSkeleton(height: 40)),
                      SizedBox(width: 14),
                      Expanded(child: NexaSkeleton(height: 40)),
                    ],
                  ),
                  SizedBox(height: 18),
                  NexaSkeleton(height: 56, radius: AppRadii.pillAll),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vazio e erro, no lugar da carta: o recado embaixo, junto do polegar.
class FindProfessorMessageCard extends StatelessWidget {
  const FindProfessorMessageCard({
    super.key,
    required this.title,
    this.body,
    this.actionKey,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? body;
  final Key? actionKey;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return FindProfessorCardShell(
      minHeight: 140,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: findProfessorSora(
                              32, 36, FontWeight.w800, colors.onSurface,
                              spacing: -1.2),
                        ),
                        if (body != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            body!,
                            style: findProfessorSora(
                                14, 20, FontWeight.w600, colors.onSurfaceMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (onAction != null) ...[
              const SizedBox(height: 24),
              FindProfessorPillButton(
                key: actionKey,
                label: actionLabel!,
                fontSize: 15,
                onPressed: onAction,
              ),
            ] else
              const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
