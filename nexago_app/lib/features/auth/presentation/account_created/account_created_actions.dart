import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import 'account_created_entrance.dart';
import 'account_created_icons.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';

/// Os dois caminhos da tela, sempre ao alcance do polegar.
class AccountCreatedActions extends StatelessWidget {
  const AccountCreatedActions({
    super.key,
    required this.entrance,
    required this.showsArrow,
    required this.isLeaving,
    required this.onCompleteProfile,
    required this.onEnterLater,
  });

  final AccountCreatedEntrance entrance;

  /// Sai com a letra bem ampliada, para o texto caber em menos linhas.
  final bool showsArrow;

  /// A sessão está sendo encerrada: nada mais responde ao toque.
  final bool isLeaving;
  final VoidCallback onCompleteProfile;
  final VoidCallback onEnterLater;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PrimaryButton(
            entrance: entrance,
            showsArrow: showsArrow,
            onTap: isLeaving ? null : onCompleteProfile,
          ),
          const SizedBox(height: AccountCreatedMetrics.actionsGap),
          _LaterButton(isLeaving: isLeaving, onTap: onEnterLater),
        ],
      );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.entrance,
    required this.showsArrow,
    required this.onTap,
  });

  final AccountCreatedEntrance entrance;
  final bool showsArrow;
  final VoidCallback? onTap;

  static const _radius = BorderRadius.all(
    Radius.circular(AccountCreatedMetrics.primaryRadius),
  );

  @override
  Widget build(BuildContext context) => _Pressable(
        key: const Key('account-created-primary'),
        label: AccountCreatedCopy.primary,
        radius: _radius,
        onTap: onTap,
        background: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _radius,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF7D35), AppColors.brand],
              stops: [0, 0.6],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.brand.withValues(alpha: 0.55),
                blurRadius: 30,
                spreadRadius: -8,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: _radius,
            child: CustomPaint(painter: _SheenPainter(entrance)),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AccountCreatedMetrics.primaryMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AccountCreatedMetrics.primaryPadding,
              vertical: 12,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    AccountCreatedCopy.primary,
                    textAlign: TextAlign.center,
                    style: AccountCreatedLook.primary,
                  ),
                ),
                if (showsArrow) ...const [
                  SizedBox(width: AccountCreatedMetrics.arrowGap),
                  AccountCreatedIcon(
                    AccountCreatedGlyph.arrow,
                    size: AccountCreatedMetrics.arrow,
                    stroke: 2.6,
                    color: AccountCreatedLook.onBrand,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

/// O fio de luz no alto do botão e o brilho que passa por ele na entrada.
class _SheenPainter extends CustomPainter {
  _SheenPainter(this.entrance) : super(repaint: entrance.clock);

  final AccountCreatedEntrance entrance;

  static const double _width = 130;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(AccountCreatedMetrics.primaryRadius);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius).deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.white.withValues(alpha: 0.45),
            AppColors.white.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromLTWH(0, 0, size.width, AccountCreatedMetrics.primaryRadius),
        ),
    );
    final t = entrance.sheen;
    if (t <= 0 || t >= 1) return;
    final band = Rect.fromLTWH(
      -_width + (size.width + _width) * t,
      0,
      _width,
      size.height,
    );
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-1, -0.4),
          end: const Alignment(1, 0.4),
          colors: [
            AppColors.white.withValues(alpha: 0),
            AppColors.white.withValues(alpha: 0.55),
            AppColors.white.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(_SheenPainter old) => old.entrance.clock != entrance.clock;
}

class _LaterButton extends StatelessWidget {
  const _LaterButton({required this.isLeaving, required this.onTap});

  final bool isLeaving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label =
        isLeaving ? AccountCreatedCopy.leaving : AccountCreatedCopy.later;
    return _Pressable(
      key: const Key('account-created-later'),
      label: label,
      radius: const BorderRadius.all(Radius.circular(24)),
      onTap: isLeaving ? null : onTap,
      isLive: isLeaving,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AccountCreatedMetrics.laterMinHeight,
          minWidth: 180,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AccountCreatedMetrics.laterPadding,
            vertical: 8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Com movimento reduzido o "Saindo…" basta.
              if (isLeaving && !MediaQuery.disableAnimationsOf(context))
                const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AccountCreatedLook.onPhoto,
                    ),
                  ),
                ),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AccountCreatedLook.later,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encolhe de leve sob o dedo.
class _Pressable extends StatefulWidget {
  const _Pressable({
    super.key,
    required this.label,
    required this.radius,
    required this.onTap,
    required this.child,
    this.background,
    this.isLive = false,
  });

  final String label;
  final BorderRadius radius;
  final VoidCallback? onTap;
  final Widget child;
  final Widget? background;

  /// O leitor de tela anuncia a troca do texto.
  final bool isLive;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  static const double _pressedScale = 0.965;
  static const double _disabledOpacity = 0.45;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      liveRegion: widget.isLive,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed && enabled && !still ? _pressedScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.background case final background?)
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: enabled ? 1 : _disabledOpacity,
                  duration: still ? Duration.zero : AppMotion.base,
                  child: background,
                ),
              ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: widget.radius,
                splashFactory: NoSplash.splashFactory,
                highlightColor: AppColors.white.withValues(alpha: 0.10),
                onHighlightChanged: (down) => setState(() => _pressed = down),
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
