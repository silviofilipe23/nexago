import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Medidas, cores e textos da "Conta criada" que não têm token.
///
/// A tela é foto e vidro escuro de ponta a ponta, então é igual nos dois
/// temas, como o palco da aba Jogar.
abstract final class AccountCreatedLook {
  AccountCreatedLook._();

  static const String photo = 'assets/images/home/hero_neutro.webp';

  static const Color ground = AppColors.canvas;
  static const Color onPhoto = AppColors.onSurface;
  static const Color onPhotoSoft = Color(0xFFF1E9E4);

  /// Texto de apoio sobre o vidro: o cinza do tema some no fundo quente.
  static const Color onGlassMuted = Color(0xFFD8D0CB);
  static const Color promise = Color(0xFFFFB48C);
  static const Color warmWhite = Color(0xFFFFF0E6);
  static const Color onBrand = Color(0xFF0A0A0A);

  static Color warm(double alpha) => warmWhite.withValues(alpha: alpha);

  static const Curve settle = Cubic(0.16, 1, 0.3, 1);

  static TextStyle _sora(
    double size,
    double line,
    FontWeight weight,
    double spacing,
    Color color,
  ) =>
      AppTypography.soraRegular(
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: spacing,
        color: color,
      );

  /// O título é grande demais para seguir a letra do sistema por inteiro: o
  /// tamanho final vem de `AccountCreatedMetrics`.
  static const double titleSize = 62;
  static const double titleLine = 60 / 62;

  static TextStyle title(double size) => _sora(
        size,
        size * titleLine,
        FontWeight.w800,
        size * (-3.4 / titleSize),
        onPhoto,
      );

  static final TextStyle subtitle = _sora(
    15,
    21,
    FontWeight.w500,
    -0.2,
    onPhotoSoft,
  ).copyWith(
    shadows: [
      Shadow(
        color: ground.withValues(alpha: 0.9),
        blurRadius: 10,
        offset: const Offset(0, 1),
      ),
    ],
  );

  static final TextStyle caption =
      _sora(13, 18, FontWeight.w500, -0.1, onGlassMuted);
  static final TextStyle email = _sora(16, 22, FontWeight.w700, -0.4, onPhoto);
  static final TextStyle heading =
      _sora(14, 20, FontWeight.w700, -0.3, onPhoto);
  static final TextStyle stepName =
      _sora(14, 20, FontWeight.w600, -0.3, onPhoto);
  static final TextStyle primary =
      _sora(17, 22, FontWeight.w700, -0.5, onBrand);
  static final TextStyle later =
      _sora(14, 20, FontWeight.w600, -0.2, onGlassMuted);
  static final TextStyle promiseText = AppTypography.mono(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 20 / 12,
    color: promise,
  );
}

/// Um passo do cadastro, como os das telas seguintes.
enum AccountCreatedStep {
  sport('Esporte', 'Só um, aquele que você mais pratica.'),
  level('Nível', 'Como você joga hoje.'),
  profile('Perfil', 'Foto, nome, WhatsApp, nascimento, gênero e cidade.');

  const AccountCreatedStep(this.label, this.detail);

  final String label;
  final String detail;
}

abstract final class AccountCreatedCopy {
  AccountCreatedCopy._();

  static const String title = 'Conta criada!';
  static const List<String> titleLines = ['Conta', 'criada!'];
  static const String subtitle =
      'Complete o perfil para competir nos torneios.';
  static const String sentTo = 'Enviamos a confirmação para';

  /// No lugar do endereço quando a sessão não o informa.
  static const String unknownEmail = 'o e-mail da sua conta';
  static const String emailNote =
      'Pode levar um instante para chegar.\nOlhe também o spam.';
  static const String stepsHeading = 'Agora, 3 passos';
  static const String stepsPromise = 'menos de 1 minuto';
  static const String primary = 'Completar perfil de atleta';
  static const String later = 'Entrar depois';
  static const String leaving = 'Saindo…';
  static const String expand = 'Ver os detalhes dos passos e do e-mail';
  static const String collapse = 'Recolher os detalhes';
}
