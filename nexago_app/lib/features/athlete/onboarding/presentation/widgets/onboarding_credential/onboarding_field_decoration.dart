import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_typography.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';

/// Um campo do passo 3: um cartão como os dos outros passos, com o rótulo
/// dentro, em cima do que a pessoa escreve.
InputDecoration onboardingFieldDecoration(
  OnboardingCredentialTones tones, {
  required String label,
  String? hintText,
  String? errorText,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  final note = AppTypography.ui(
    fontSize: onboardingTextSize(13),
    height: 17 / 13,
    color: tones.hintText,
  );
  final labelStyle = AppTypography.soraRegular(
    // O rótulo flutuante é desenhado a 75%.
    fontSize: onboardingTextSize(12.5) / 0.75,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: tones.palette.textSoft,
  );
  OnboardingFieldBorder border(Color color, [double width = 1]) =>
      OnboardingFieldBorder(borderSide: BorderSide(color: color, width: width));
  return InputDecoration(
    labelText: label,
    labelStyle: labelStyle,
    floatingLabelStyle: labelStyle,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    hintText: hintText,
    hintStyle: onboardingFieldTextStyle(tones).copyWith(
      color: tones.hintText,
      fontWeight: FontWeight.w400,
    ),
    helperStyle: note,
    helperMaxLines: 2,
    errorText: errorText,
    errorStyle: note.copyWith(
      color: tones.danger,
      fontWeight: FontWeight.w600,
    ),
    errorMaxLines: 3,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    suffixIconColor: tones.hintText,
    filled: true,
    fillColor: tones.field,
    contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
    border: border(tones.fieldLine),
    enabledBorder: border(tones.fieldLine),
    focusedBorder: border(AppColors.brand, 2),
    errorBorder: border(tones.danger, 1.5),
    focusedErrorBorder: border(tones.danger, 2),
  );
}

TextStyle onboardingFieldTextStyle(OnboardingCredentialTones tones) =>
    AppTypography.soraRegular(
      fontSize: onboardingTextSize(16.5),
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 22 / 16.5,
      color: tones.palette.text,
    );

/// O contorno de cartão que guarda o rótulo dentro: o do Material o põe em cima
/// da linha.
class OnboardingFieldBorder extends InputBorder {
  const OnboardingFieldBorder({super.borderSide});

  static const Radius _radius = Radius.circular(16);

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  OnboardingFieldBorder copyWith({BorderSide? borderSide}) =>
      OnboardingFieldBorder(borderSide: borderSide ?? this.borderSide);

  @override
  OnboardingFieldBorder scale(double t) =>
      OnboardingFieldBorder(borderSide: borderSide.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is OnboardingFieldBorder
      ? OnboardingFieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is OnboardingFieldBorder
      ? OnboardingFieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        )
      : super.lerpTo(b, t);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(rect, _radius).deflate(borderSide.width),
    );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, _radius));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) =>
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, _radius).deflate(borderSide.width / 2),
        borderSide.toPaint(),
      );

  @override
  bool operator ==(Object other) =>
      other is OnboardingFieldBorder && other.borderSide == borderSide;

  @override
  int get hashCode => borderSide.hashCode;
}
