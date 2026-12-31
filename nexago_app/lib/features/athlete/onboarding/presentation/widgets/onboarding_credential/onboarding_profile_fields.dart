import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_motion.dart';
import '../../../../../../core/theme/app_typography.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_field_decoration.dart';
import 'onboarding_opening_controls.dart';

/// Campos do mesmo assunto, juntos embaixo de um título.
class OnboardingFieldGroup extends StatelessWidget {
  const OnboardingFieldGroup({
    super.key,
    required this.title,
    this.note,
    required this.tones,
    required this.children,
  });

  static const double _gap = 8;

  final String title;
  final String? note;
  final OnboardingCredentialTones tones;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTypography.soraRegular(
                    fontSize: onboardingTextSize(16),
                    height: 21 / 16,
                    letterSpacing: -0.3,
                    color: tones.palette.text,
                  ),
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: 2),
                Text(note, style: _noteStyle(tones.hintText)),
              ],
            ],
          ),
        ),
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: _gap),
          child,
        ],
      ],
    );
  }
}

TextStyle _noteStyle(Color color, [FontWeight weight = FontWeight.w400]) =>
    AppTypography.ui(
      fontSize: onboardingTextSize(13.5),
      height: 18 / 13.5,
      fontWeight: weight,
      color: color,
    );

class OnboardingTextField extends StatelessWidget {
  const OnboardingTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hintText,
    required this.tones,
    required this.onChanged,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final OnboardingCredentialTones tones;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        cursorColor: AppColors.brand,
        style: onboardingFieldTextStyle(tones),
        decoration: onboardingFieldDecoration(
          tones,
          label: label,
          hintText: hintText,
          errorText: errorText,
        ),
      );
}

/// O que falta ou o que dá para fazer com a foto, em palavras. A foto mesma é o
/// disco da credencial.
class OnboardingPhotoRow extends StatelessWidget {
  const OnboardingPhotoRow({
    super.key,
    required this.hasPhoto,
    required this.isFromAccount,
    required this.isMissing,
    required this.tones,
    required this.onPick,
  });

  final bool hasPhoto;

  /// A foto veio da conta Google: avisa e oferece trocar.
  final bool isFromAccount;

  /// Tentou concluir sem foto.
  final bool isMissing;
  final OnboardingCredentialTones tones;
  final VoidCallback onPick;

  String get _status {
    if (isMissing) return 'Escolha uma foto pra concluir';
    if (!hasPhoto) return 'JPG ou PNG · recorte circular';
    return isFromAccount
        ? 'Foto da sua conta Google · pode trocar'
        : 'Toque em ajustar para recortar de novo';
  }

  String get _action {
    if (!hasPhoto) return 'Escolher';
    return isFromAccount ? 'Trocar' : 'Ajustar';
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: tones.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isMissing ? tones.danger : tones.fieldLine,
            width: isMissing ? 1.5 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Foto de perfil *',
                      style: AppTypography.soraRegular(
                        fontSize: onboardingTextSize(15),
                        height: 20 / 15,
                        letterSpacing: -0.2,
                        color: tones.palette.text,
                      ),
                    ),
                    Text(
                      _status,
                      style: isMissing
                          ? _noteStyle(tones.danger, FontWeight.w600)
                          : _noteStyle(tones.hintText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onPick,
                icon: Icon(
                  hasPhoto ? Icons.crop_rounded : Icons.photo_camera_outlined,
                  size: 18,
                ),
                label: Text(_action),
                style: TextButton.styleFrom(
                  foregroundColor: tones.palette.text,
                  backgroundColor: tones.control,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: AppTypography.soraRegular(
                    fontSize: onboardingTextSize(14),
                    letterSpacing: -0.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Gênero: as opções lado a lado, uma só escolhida.
class OnboardingChoiceRow extends StatelessWidget {
  const OnboardingChoiceRow({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.errorText,
    required this.tones,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final String? selected;
  final String? errorText;
  final OnboardingCredentialTones tones;
  final ValueChanged<String> onSelected;

  static const double _height = 54;

  @override
  Widget build(BuildContext context) {
    final errorText = this.errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Text(
            label,
            style: AppTypography.soraRegular(
              fontSize: onboardingTextSize(12.5),
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
              color: tones.palette.textSoft,
            ),
          ),
        ),
        Row(
          children: [
            for (final (index, option) in options.indexed) ...[
              if (index > 0) const SizedBox(width: 8),
              Expanded(child: _option(context, option)),
            ],
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(
              errorText,
              style: _noteStyle(tones.danger, FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _option(BuildContext context, String option) {
    final isSelected = option == selected;
    final duration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base;
    final edge = isSelected
        ? AppColors.brand
        : errorText != null
            ? tones.danger
            : tones.fieldLine;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      label: option,
      excludeSemantics: true,
      onTap: () => onSelected(option),
      child: OnboardingPressable(
        builder: (onPressedChanged) => AnimatedContainer(
          duration: duration,
          height: _height,
          decoration: BoxDecoration(
            color: isSelected ? tones.climbed : tones.field,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: edge, width: isSelected ? 2.5 : 1),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelected(option),
              onHighlightChanged: onPressedChanged,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(option, style: onboardingFieldTextStyle(tones)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
