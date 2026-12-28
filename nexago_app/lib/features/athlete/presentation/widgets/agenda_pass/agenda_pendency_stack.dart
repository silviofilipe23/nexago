import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'agenda_pendency_overlay.dart';
import 'agenda_pendency_pill.dart';
import 'agenda_pendency_stack_data.dart';
import 'agenda_pendency_surface.dart';

/// Altura da pilha fechada: a pílula mais o respiro dos cartões de trás. É a
/// mesma com um item só, para a página não pular quando a fila anda.
const kAgendaPendencyStackHeight = 70.0;

/// "Precisa de você": tudo que espera o atleta, dobrado numa pílula. O toque
/// abre o leque por cima da tela. Ocupa a largura que receber (a margem é da
/// página) e some quando não há nada.
class AgendaPendencyStack extends ConsumerWidget {
  const AgendaPendencyStack({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(agendaPendencyStackProvider);
    if (data.isEmpty) return const SizedBox.shrink();
    final behind = (data.cardCount - 1).clamp(0, 2);
    return SizedBox(
      height: kAgendaPendencyStackHeight,
      child: Stack(
        children: [
          for (var depth = behind; depth > 0; depth--) _BehindCard(depth),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AgendaPendencyPill(
              key: const Key('agenda-pendency-stack'),
              data: data,
              onTap: () => unawaited(showAgendaPendencyFan(context)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A borda de um cartão escondido atrás da pílula, como as notificações
/// empilhadas do sistema.
class _BehindCard extends StatelessWidget {
  const _BehindCard(this.depth);

  final int depth;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Positioned(
      top: 18.0 + 6 * depth,
      left: 0,
      right: 0,
      height: 40,
      child: FractionallySizedBox(
        widthFactor: 1 - 0.045 * depth,
        child: DecoratedBox(
          key: Key('agenda-pendency-behind-$depth'),
          decoration: ShapeDecoration(
            color: AgendaPassSurface.behind(colors, depth),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kAgendaPendencyRadius),
              side: AgendaPassSurface.border(colors),
            ),
          ),
        ),
      ),
    );
  }
}
