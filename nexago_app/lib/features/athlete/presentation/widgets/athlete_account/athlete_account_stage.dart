import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';

/// Ligado enquanto a Central da conta está aberta — é o que faz a tela de
/// trás recuar ([AccountCentralStage]).
final athleteAccountCentralOpenProvider = StateProvider<bool>((ref) => false);

/// Palco da Central: com a folha aberta, a tela de trás encolhe um pouco e
/// ganha cantos, como uma carta empilhada. É o que diz "isto é uma camada por
/// cima", e não uma tela nova.
///
/// Fechada, não muda nada: transformação identidade e sem recorte. A árvore é
/// sempre a mesma, para o [child] nunca ser remontado.
class AccountCentralStage extends ConsumerWidget {
  const AccountCentralStage({super.key, required this.child});

  final Widget child;

  static const double _scale = 0.92;
  static const double _radius = 28;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(athleteAccountCentralOpenProvider);
    final still = MediaQuery.disableAnimationsOf(context);
    // A carta para logo abaixo da barra de status; a folha abre 14 depois.
    final drop = MediaQuery.viewPaddingOf(context).top + 2;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: open && !still ? 1 : 0),
      duration: Duration(milliseconds: still ? 0 : 420),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) {
        final receded = t > 0;
        return ColoredBox(
          color: receded ? AppColors.black : Colors.transparent,
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..translateByDouble(0, drop * t, 0, 1)
              ..scaleByDouble(
                1 - (1 - _scale) * t,
                1 - (1 - _scale) * t,
                1,
                1,
              ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_radius * t),
              clipBehavior: receded ? Clip.antiAlias : Clip.none,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
