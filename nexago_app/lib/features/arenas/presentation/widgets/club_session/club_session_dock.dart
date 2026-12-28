import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/toast/app_toast_dock.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_glass.dart';
import 'club_session_metrics.dart';
import 'club_session_palette.dart';
import 'club_session_token.dart';

/// A cápsula de vidro na zona do polegar: preço e a ação da sessão.
class ClubSessionDock extends StatelessWidget {
  const ClubSessionDock({
    super.key,
    required this.metrics,
    required this.session,
    required this.me,
    required this.action,
    required this.isLeaving,
    required this.onJoin,
    required this.onLeave,
  });

  /// O conteúdo some por baixo da cápsula.
  static const double _veil = 34;

  final ClubSessionMetrics metrics;
  final ArenaClubSession session;
  final ClubParticipant? me;
  final ClubSessionAction action;
  final bool isLeaving;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final content = switch (action) {
      ClubSessionAction.inList => _InList(
          session: session,
          me: me!,
          isLeaving: isLeaving,
          onLeave: onLeave,
        ),
      ClubSessionAction.join => _Offer(
          session: session,
          button: _CallToAction(label: 'Entrar na lista', onTap: onJoin),
        ),
      ClubSessionAction.pay => _Offer(
          session: session,
          button: _CallToAction(label: 'Continuar pagamento', onTap: onJoin),
        ),
      ClubSessionAction.full =>
        _Offer(session: session, button: const _Sunken(label: 'Lista cheia')),
      ClubSessionAction.closed => _Offer(
          session: session,
          button: const _Sunken(label: 'Sessão encerrada'),
        ),
    };
    return SizedBox(
      height: metrics.dockBottom + ClubSessionMetrics.dockHeight + _veil,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const [0.72, 1],
                    colors: [
                      palette.dockVeil,
                      palette.dockVeil.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: metrics.dockBottom,
            height: ClubSessionMetrics.dockHeight,
            child: NexaContentWidth(
              maxWidth: ClubSessionMetrics.dockMaxWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                // Os avisos do app pousam logo acima da cápsula.
                child: AppToastDockAnchor(
                  child: ClubSessionGlass(
                    color: palette.dockGlass,
                    isLight: !palette.isDark,
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppMotion.base,
                      child: KeyedSubtree(
                        key: ValueKey(action),
                        // A cápsula tem altura fixa: a fonte do sistema cresce
                        // até onde cabe.
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                            textScaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: 1.25),
                          ),
                          child: content,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fora da lista: preço à esquerda e a ação à direita.
class _Offer extends StatelessWidget {
  const _Offer({required this.session, required this.button});

  static const double _buttonWidth = 218;
  static const double _maxShare = 0.66;

  final ArenaClubSession session;
  final Widget button;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 8, 8),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Expanded(child: _Price(session: session)),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: math.min(_buttonWidth, box.maxWidth * _maxShare),
                height: double.infinity,
                child: button,
              ),
            ],
          ),
        ),
      );
}

class _Price extends StatelessWidget {
  const _Price({required this.session});

  final ArenaClubSession session;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final price = formatBRL(session.priceReais);
    // Quem aceita na arena já diz isso junto das quadras; só o PIX antecipado
    // precisa aparecer aqui.
    final isPixOnly = !session.allowOnsitePayment;
    return Semantics(
      container: true,
      label: isPixOnly
          ? '$price por atleta, PIX antecipado'
          : '$price por atleta, PIX ou pague na arena',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              price,
              style: AppTypography.soraRegular(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 23 / 19,
                color: palette.ink,
              ),
            ),
            Text(
              isPixOnly ? 'por atleta · PIX' : 'por atleta',
              style: _captionStyle(palette),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _captionStyle(ClubSessionPalette palette) =>
    AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 16 / 12,
      color: palette.dockCaption,
    );

TextStyle _actionStyle(Color color) => AppTypography.soraRegular(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      height: 20 / 16,
      color: color,
    );

/// A ação que abre o pagamento, com a seta num disco escuro.
class _CallToAction extends StatelessWidget {
  const _CallToAction({required this.label, required this.onTap});

  static const double _disc = 44;

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ClubSessionPressable(
        semanticLabel: label,
        onTap: onTap,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: AppRadii.pillAll,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.55],
              colors: ClubSessionPalette.cta,
            ),
            boxShadow: [
              BoxShadow(
                color: ClubSessionPalette.ctaGlow,
                offset: Offset(0, 12),
                blurRadius: 28,
                spreadRadius: -8,
              ),
            ],
          ),
          child: CustomPaint(
            foregroundPainter: const ClubSessionRimPainter(),
            child: Padding(
              padding: const EdgeInsets.only(left: 20, right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        style: _actionStyle(ClubSessionPalette.onCta),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const SizedBox.square(
                    dimension: _disc,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ClubSessionPalette.onCta,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 22,
                        color: ClubSessionPalette.courtNet,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Sem ação: a peça afunda no vidro em vez de virar um botão morto.
class _Sunken extends StatelessWidget {
  const _Sunken({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: false,
      child: CustomPaint(
        painter: ClubSessionSunkenPainter(
          fill: palette.sunken,
          shade: palette.wellShade,
          rim: palette.wellRim,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: _actionStyle(palette.onSunken)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Na lista: o estado manda, e sair é a ação pequena ao lado.
class _InList extends StatelessWidget {
  const _InList({
    required this.session,
    required this.me,
    required this.isLeaving,
    required this.onLeave,
  });

  final ArenaClubSession session;
  final ClubParticipant me;
  final bool isLeaving;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final amount =
        formatBRL(me.amountReais > 0 ? me.amountReais : session.priceReais);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      child: Row(
        children: [
          const _InListMark(),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: MergeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Você está na lista',
                      style: AppTypography.soraRegular(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        height: 20 / 15,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      me.isOnsite
                          ? 'Pague $amount na arena no dia'
                          : '$amount pago no PIX',
                      style: _captionStyle(palette),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _LeaveButton(isLeaving: isLeaving, onTap: onLeave),
        ],
      ),
    );
  }
}

class _InListMark extends StatelessWidget {
  const _InListMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.win,
          boxShadow: [
            BoxShadow(
              color: AppColors.win.withValues(alpha: 0.5),
              offset: const Offset(0, 8),
              blurRadius: 18,
              spreadRadius: -6,
            ),
          ],
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 26,
          color: ClubSessionPalette.onWin,
        ),
      );
}

class _LeaveButton extends StatelessWidget {
  const _LeaveButton({required this.isLeaving, required this.onTap});

  final bool isLeaving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return ClubSessionPressable(
      semanticLabel: isLeaving ? 'Sair da lista, saindo' : 'Sair da lista',
      onTap: isLeaving ? null : onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.quietButton,
          borderRadius: AppRadii.pillAll,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // O texto segura a largura: o botão não pula ao virar indicador.
            Visibility(
              visible: !isLeaving,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(
                'Sair da lista',
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: palette.onDanger,
                ),
              ),
            ),
            if (isLeaving)
              SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: palette.onDanger,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
