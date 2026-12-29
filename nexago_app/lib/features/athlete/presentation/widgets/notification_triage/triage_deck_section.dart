import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_all_clear.dart';
import 'triage_deck_geometry.dart';
import 'triage_deck_stack.dart';

/// "Pede você": o que espera resposta, um cartão por vez, e "Tudo em dia"
/// quando acaba.
///
/// Ocupa a largura inteira da tela e já traz a margem lateral: o cartão
/// arrastado sai pela borda sem ser cortado. Fica montada em todos os estados
/// da tela, para a troca entre eles ser animada.
class TriageDeckSection extends StatelessWidget {
  const TriageDeckSection({
    super.key,
    required this.triage,
    required this.onPrimary,
    required this.onSecondary,
    required this.onDefer,
    required this.onBringToFront,
    required this.onOpen,
    required this.onMarkRead,
    required this.onDismiss,
  });

  final NotificationTriage triage;

  /// O botão principal do cartão.
  final void Function(TriageItem item) onPrimary;

  /// "Recusar": ver [TriageItem.declinesInPlace].
  final void Function(TriageItem item) onSecondary;

  /// "Depois", o arrasto e o menu.
  final void Function(String id) onDefer;

  /// O toque numa aba de trás.
  final void Function(String id) onBringToFront;

  /// O toque no corpo do cartão e o "Abrir" do menu.
  final void Function(TriageItem item) onOpen;
  final void Function(String id) onMarkRead;
  final void Function(String id) onDismiss;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final content = _content(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Collapsible(
          isOpen: triage.deck.isNotEmpty,
          duration: still ? Duration.zero : AppMotion.slow,
          child: _Header(triage: triage, onDefer: onDefer),
        ),
        // O AnimatedSize não aceita duração zero: quebra no meio do layout.
        if (still)
          content
        else
          AnimatedSize(
            duration: AppMotion.slow,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            child: content,
          ),
      ],
    );
  }

  /// O baralho por cima do que o substitui: o último cartão ainda desce
  /// enquanto "Tudo em dia" chega.
  Widget _content(BuildContext context) {
    final placeholder = _placeholder(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (placeholder != null)
          SizedBox(width: double.infinity, child: placeholder),
        Padding(
          key: const ValueKey('deck'),
          padding: const EdgeInsets.symmetric(horizontal: kTriageDeckInset),
          child: TriageDeckStack(
            cards: triage.deck,
            canDefer: triage.canDefer,
            onPrimary: onPrimary,
            onSecondary: onSecondary,
            onDefer: onDefer,
            onBringToFront: onBringToFront,
            onOpen: onOpen,
            onMarkRead: onMarkRead,
            onDismiss: onDismiss,
          ),
        ),
      ],
    );
  }

  /// O que entra no lugar do baralho; nulo quando não entra nada (há cartões,
  /// ou o filtro ainda mostra novidades).
  Widget? _placeholder(BuildContext context) {
    if (triage.showsAllClear) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          kTriageDeckInset,
          AppSpacing.sm,
          kTriageDeckInset,
          0,
        ),
        child: TriageAllClear(
          message: triage.isInboxEmpty
              ? 'Você não tem notificações.'
              : 'Nada espera sua resposta.',
        ),
      );
    }
    if (!triage.isFilterEmpty) return null;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kTriageDeckInset,
        vertical: 30,
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          'Nenhuma notificação não lida.',
          textAlign: TextAlign.center,
          style: AppTypography.ui(
            fontSize: 16,
            height: 1.4,
            color: context.themeColors.onSurfaceMuted,
          ),
        ),
      ),
    );
  }
}

/// Recolhe [child] na vertical; fechado, não responde nem é lido.
class _Collapsible extends StatelessWidget {
  const _Collapsible({
    required this.isOpen,
    required this.duration,
    required this.child,
  });

  final bool isOpen;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: isOpen ? 1 : 0),
    duration: duration,
    curve: AppMotion.curve,
    builder: (_, value, child) => value == 0
        ? const SizedBox.shrink()
        : ClipRect(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: value,
              child: Opacity(opacity: value, child: child),
            ),
          ),
    child: IgnorePointer(
      ignoring: !isOpen,
      child: ExcludeSemantics(excluding: !isOpen, child: child),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.triage, required this.onDefer});

  final NotificationTriage triage;
  final void Function(String id) onDefer;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final front = triage.deck.firstOrNull;
    final count = triage.deck.length;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.only(left: kTriageDeckInset, right: 12),
        child: Row(
          children: [
            Expanded(
              // Letra grande em tela estreita: encolhe em vez de cortar.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: _title(
                  colors,
                  place: front != null && count > 1
                      ? '${front.position} de $count'
                      : null,
                ),
              ),
            ),
            if (front != null && triage.canDefer)
              _DeferButton(onTap: () => onDefer(front.id)),
          ],
        ),
      ),
    );
  }

  Widget _title(AppThemeColors colors, {required String? place}) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Pede você',
          style: AppTypography.soraRegular(
            fontSize: 24,
            letterSpacing: -0.4,
            height: 1.2,
            color: colors.onSurface,
          ),
        ),
      ),
      if (place != null) ...[
        const SizedBox(width: 10),
        Text(
          place,
          style: AppTypography.mono(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.onSurfaceMuted,
          ),
        ),
      ],
    ],
  );
}

class _DeferButton extends StatelessWidget {
  const _DeferButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      button: true,
      label: 'Deixar este cartão para depois',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: const Key('triage-deck-defer'),
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Depois',
                  style: AppTypography.ui(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 19,
                  color: colors.onSurfaceMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
