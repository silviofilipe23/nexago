import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../../core/text/safe_display_text.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_typography.dart';
import '../../../../../auth/domain/credential_identity.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_name.dart';
import '../../../domain/onboarding_credential_motion.dart';
import 'onboarding_credential_tones.dart';

/// O que está escrito na credencial.
@immutable
class OnboardingCredentialContent {
  const OnboardingCredentialContent({
    required this.identity,
    this.sport,
    this.level,
    this.photo,
    this.isComplete = false,
  });

  final CredentialIdentity identity;
  final String? sport;
  final String? level;

  /// De quem carregou a foto; aqui só é desenhada.
  final ui.Image? photo;

  /// O cadastro terminou: o último picote também está furado.
  final bool isComplete;

  bool isFilled(OnboardingCredentialField field) => switch (field) {
        OnboardingCredentialField.account => true,
        OnboardingCredentialField.profile => isComplete,
        _ => valueOf(field) != null,
      };

  String? valueOf(OnboardingCredentialField field) => switch (field) {
        OnboardingCredentialField.sport => sport,
        OnboardingCredentialField.level => level,
        _ => null,
      };

  /// O primeiro campo por preencher: é o picote que acende.
  OnboardingCredentialField? get next {
    if (sport == null) return OnboardingCredentialField.sport;
    if (level == null) return OnboardingCredentialField.level;
    return isComplete ? null : OnboardingCredentialField.profile;
  }

  /// A frase que o leitor de tela diz no lugar do desenho.
  String get semanticLabel {
    final owner = identity.hasName
        ? 'Credencial de ${identity.nameLines.join(' ')}'
        : 'Sua credencial começa aqui';
    final missing = [
      if (sport == null) 'esporte',
      if (level == null) 'nível',
      if (!isComplete) 'perfil',
    ];
    final list = switch (missing) {
      [] => 'Completa',
      [final only] => 'Falta $only',
      [...final first, final last] => 'Faltam ${first.join(', ')} e $last',
    };
    return [
      owner,
      'Conta criada',
      if (sport != null) 'Esporte: $sport',
      if (level != null) 'Nível: $level',
      list,
    ].join('. ');
  }

  @override
  bool operator ==(Object other) =>
      other is OnboardingCredentialContent &&
      other.sport == sport &&
      other.level == level &&
      identical(other.photo, photo) &&
      other.isComplete == isComplete &&
      other.identity.nameLines.join('\n') == identity.nameLines.join('\n');

  @override
  int get hashCode => Object.hash(
        sport,
        level,
        photo,
        isComplete,
        identity.nameLines.join('\n'),
      );
}

/// Os textos da peça já medidos: o pintor só os põe no lugar.
///
/// A peça é arte de tamanho fixo e não segue a letra do aparelho; quem precisa
/// de letra maior tem o mesmo conteúdo fora dela.
class OnboardingCredentialText {
  OnboardingCredentialText(
    OnboardingCredentialContent content,
    OnboardingCredentialTones tones,
  )   : name = _nameOf(content.identity, tones),
        profileName = _profileNameOf(content.identity, tones),
        nameLine = _nameLineOf(content.identity, tones),
        cameraAsk = _camera(AppColors.black),
        cameraDone = _camera(tones.palette.text),
        account = _paint(
          'Conta criada',
          _style(15, FontWeight.w600, tones.palette.text),
        ),
        labels = {
          for (final MapEntry(:key, :value) in _labels.entries)
            key: _paint(
              value,
              _style(15, FontWeight.w500, tones.palette.textSoft),
            ),
        },
        values = {
          for (final field in _labels.keys)
            if (content.valueOf(field) case final value?)
              field: _paint(
                sanitizeUtf16(value),
                _style(18, FontWeight.w700, tones.palette.text, spacing: -0.4),
                maxWidth: _valueWidth,
              ),
        };

  static const Map<OnboardingCredentialField, String> _labels = {
    OnboardingCredentialField.sport: 'Esporte',
    OnboardingCredentialField.level: 'Nível',
    OnboardingCredentialField.profile: 'Perfil',
  };
  static const double _valueWidth = 180;

  final TextPainter name;

  /// O nome ao lado da foto no passo 3, aberto e numa linha só.
  final TextPainter profileName;
  final TextPainter nameLine;

  /// A câmera do disco: pedindo a foto e já com ela.
  final TextPainter cameraAsk;
  final TextPainter cameraDone;
  final TextPainter account;
  final Map<OnboardingCredentialField, TextPainter> labels;
  final Map<OnboardingCredentialField, TextPainter> values;

  void dispose() {
    for (final painter in [
      name,
      profileName,
      nameLine,
      cameraAsk,
      cameraDone,
      account,
      ...labels.values,
      ...values.values,
    ]) {
      painter.dispose();
    }
  }

  static const double _nameWidth = 264;
  static const double _nameSize = 50;
  static const double _namelessSize = 35;

  /// Ao lado do disco cabe menos nome.
  static const double _widthBesideDisc = 196;

  /// Até este tamanho duas linhas ficam inteiras abaixo do disco.
  static const double _sizeBelowDisc = 37;

  static TextPainter _nameOf(
    CredentialIdentity identity,
    OnboardingCredentialTones tones,
  ) {
    final lines = identity.nameLines;
    var size = credentialNameSizeOf(
      identity,
      largest: _nameSize,
      nameless: _namelessSize,
      maxWidth: _nameWidth,
    );
    if (identity.hasName && lines.length > 1) {
      final first = credentialTextWidth(
        lines.first,
        credentialNameStyle(size),
      );
      if (first > _widthBesideDisc) {
        size = math.max(
          size * _widthBesideDisc / first,
          math.min(size, _sizeBelowDisc),
        );
      }
    }
    return _paint(
      sanitizeUtf16(lines.join('\n')),
      credentialNameStyle(size, tones.palette.text).copyWith(
        leadingDistribution: TextLeadingDistribution.even,
      ),
      maxWidth: _nameWidth + 8,
      maxLines: lines.length,
    );
  }

  static const double _profileNameWidth = 168;
  static const double _nameLineWidth = 218;
  static const double _nameLineSize = 25;
  static const double _smallestNameLine = 15;

  static TextPainter _profileNameOf(
    CredentialIdentity identity,
    OnboardingCredentialTones tones,
  ) {
    final lines = identity.nameLines;
    return _paint(
      sanitizeUtf16(lines.join('\n')),
      credentialNameStyle(
        credentialNameSizeOf(
          identity,
          largest: lines.length == 1 ? 33 : 26,
          nameless: 20,
          maxWidth: _profileNameWidth,
        ),
        tones.palette.text,
      ),
      maxWidth: _profileNameWidth,
      maxLines: lines.length,
    );
  }

  static TextPainter _nameLineOf(
    CredentialIdentity identity,
    OnboardingCredentialTones tones,
  ) {
    final line = sanitizeUtf16(identity.nameLines.join(' '));
    final width =
        credentialTextWidth(line, credentialNameStyle(_nameLineSize));
    final size = width <= _nameLineWidth
        ? _nameLineSize
        : math.max(_smallestNameLine, _nameLineSize * _nameLineWidth / width);
    return _paint(
      line,
      credentialNameStyle(size, tones.palette.text),
      maxWidth: _nameLineWidth,
    );
  }

  static TextPainter _camera(Color color) {
    const icon = Icons.photo_camera_rounded;
    return _paint(
      String.fromCharCode(icon.codePoint),
      TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: 20,
        height: 1,
        color: color,
      ),
    );
  }

  static TextStyle _style(
    double size,
    FontWeight weight,
    Color color, {
    double spacing = -0.2,
  }) =>
      AppTypography.soraRegular(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: spacing,
      );

  static TextPainter _paint(
    String text,
    TextStyle style, {
    double maxWidth = double.infinity,
    int maxLines = 1,
  }) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
}
