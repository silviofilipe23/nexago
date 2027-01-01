import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_typography.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_tones.dart';

/// O app reduz todo texto a 90% (`AppTextScaler`); aqui se escreve o tamanho do
/// desenho.
double onboardingTextSize(double designed) => designed / 0.9;

/// Encolhe de leve enquanto pressionado.
class OnboardingPressable extends StatefulWidget {
  const OnboardingPressable({
    super.key,
    required this.builder,
    this.scale = 0.965,
  });

  /// Recebe o estado a repassar para o botão de verdade.
  final Widget Function(ValueChanged<bool> onPressedChanged) builder;
  final double scale;

  @override
  State<OnboardingPressable> createState() => _OnboardingPressableState();
}

class _OnboardingPressableState extends State<OnboardingPressable> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (mounted && _isPressed != value) setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: _isPressed && !MediaQuery.disableAnimationsOf(context)
            ? widget.scale
            : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: widget.builder(_setPressed),
      );
}

/// O botão laranja de todas as telas.
class OnboardingPrimaryButton extends StatelessWidget {
  const OnboardingPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.tones,
    this.isBusy = false,
    this.busyLabel,
  });

  static const double height = 58;

  final String label;

  /// Nulo: travado.
  final VoidCallback? onPressed;
  final OnboardingCredentialTones tones;

  /// Trabalhando: não recebe toque e mostra [busyLabel], o que está fazendo.
  final bool isBusy;
  final String? busyLabel;

  bool get _isLocked => onPressed == null && !isBusy;

  @override
  Widget build(BuildContext context) => OnboardingPressable(
        builder: (onPressedChanged) => SizedBox(
          height: height,
          width: double.infinity,
          child: Semantics(
            button: true,
            enabled: onPressed != null && !isBusy,
            child: Material(
              color: _isLocked ? tones.control : AppColors.brand,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              animationDuration: AppMotion.base,
              child: InkWell(
                onTap: isBusy ? null : onPressed,
                onHighlightChanged: onPressedChanged,
                highlightColor: AppColors.brandPressed,
                splashFactory: NoSplash.splashFactory,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: isBusy ? _busy() : _text(label),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _busy() {
    final busyLabel = this.busyLabel;
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.black,
            ),
          ),
          if (busyLabel != null) ...[
            const SizedBox(width: 12),
            _text(busyLabel),
          ],
        ],
      ),
    );
  }

  Widget _text(String text) => Text(
        text,
        style: AppTypography.soraRegular(
          fontSize: onboardingTextSize(17),
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: _isLocked ? tones.disabledText : AppColors.black,
        ),
      );
}

/// O selo de escolhido.
class OnboardingCheck extends StatelessWidget {
  const OnboardingCheck({super.key, this.side = 22});

  final double side;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.brand,
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(
          dimension: side,
          child: Icon(
            Icons.check_rounded,
            size: side * 16 / 22,
            color: AppColors.black,
          ),
        ),
      );
}

/// Voltar e Sair.
class OnboardingIconButton extends StatelessWidget {
  const OnboardingIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.tones,
    this.size = 48,
    this.radius = 14,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final OnboardingCredentialTones tones;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => OnboardingPressable(
        scale: 0.94,
        builder: (onPressedChanged) => Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: label,
            child: Material(
              color: tones.control,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                onHighlightChanged: onPressedChanged,
                child: SizedBox.square(
                  dimension: size,
                  child: Icon(icon, size: 22, color: tones.controlIcon),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Entra subindo, no tempo do relógio da credencial.
class OnboardingEntrance extends StatelessWidget {
  const OnboardingEntrance({
    super.key,
    required this.controller,
    required this.progress,
    required this.child,
  });

  final OnboardingCredentialController controller;

  /// De 0 (fora) a 1 (no lugar).
  final double Function() progress;
  final Widget child;

  static const double _rise = 22;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (_, child) {
          final shown = progress();
          return Transform.translate(
            offset: Offset(0, (1 - shown) * _rise),
            child: Opacity(opacity: shown, child: child),
          );
        },
        child: child,
      );
}
