import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/toast/app_toast_dock.dart';
import 'professor_profile_button.dart';
import 'professor_profile_style.dart';

/// Doca de ação, sempre na zona do polegar. Vai no `bottomNavigationBar` com
/// `extendBody`: o conteúdo passa por baixo e o aviso do app sobe acima dela.
///
/// Aluno dele: Mensagem e, com particular aberta, Agendar. Quem ainda não é:
/// "Pedir contato", que vira "Contato pedido".
class ProfessorProfileDock extends StatelessWidget {
  const ProfessorProfileDock({
    super.key,
    required this.isMyProfessor,
    required this.acceptsPrivate,
    required this.requested,
    required this.busy,
    required this.onMessage,
    required this.onBook,
    required this.onContact,
  });

  /// Faixa em que o conteúdo some no fundo, acima dos botões.
  static const double _fade = 24;

  final bool isMyProfessor;
  final bool acceptsPrivate;
  final bool requested;
  final bool busy;
  final VoidCallback onMessage;
  final VoidCallback onBook;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    final gap = ProfessorProfileStyle.bottomGap(
      MediaQuery.paddingOf(context).bottom,
    );
    final height = ProfessorProfileButton.height + gap;
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: -_fade,
            bottom: 0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [canvas.withValues(alpha: 0), canvas],
                    stops: [0, _fade / (height + _fade)],
                  ),
                ),
              ),
            ),
          ),
          NexaReadableInset(
            builder: (_, inset) => Padding(
              padding: EdgeInsets.fromLTRB(16 + inset, 0, 16 + inset, gap),
              // O aviso do app pousa logo acima dos botões.
              child: AppToastDockAnchor(
                child: isMyProfessor ? _mine() : _contact(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mine() {
    final message = ProfessorProfileButton(
      key: const Key('professor-profile-message'),
      label: 'Mensagem',
      tone: ProfessorProfileButtonTone.secondary,
      loading: busy,
      onPressed: onMessage,
    );
    if (!acceptsPrivate) return message;
    return Row(
      children: [
        SizedBox(width: 134, child: message),
        const SizedBox(width: 8),
        Expanded(
          child: ProfessorProfileButton(
            key: const Key('professor-profile-book'),
            label: 'Agendar particular',
            onPressed: onBook,
          ),
        ),
      ],
    );
  }

  Widget _contact(BuildContext context) {
    return AnimatedSwitcher(
      key: const Key('professor-profile-contact'),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.slow,
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        // A mola passa de 1: a opacidade não pode.
        opacity: animation.drive(
          Animatable.fromCallback((v) => v.clamp(0.0, 1.0)),
        ),
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: 0.92, end: 1)),
          child: child,
        ),
      ),
      child: requested
          ? const ProfessorProfileButton(
              key: ValueKey('requested'),
              label: 'Contato pedido',
              icon: Icons.check_rounded,
              tone: ProfessorProfileButtonTone.pending,
              onPressed: null,
            )
          : ProfessorProfileButton(
              key: const ValueKey('ask'),
              label: 'Pedir contato',
              loading: busy,
              onPressed: onContact,
            ),
    );
  }
}
