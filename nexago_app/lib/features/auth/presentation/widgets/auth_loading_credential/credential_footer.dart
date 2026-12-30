import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_layout.dart';
import 'credential_palette.dart';

typedef _Message = ({String title, String body});

const _Message _slowMessage = (
  title: 'Está demorando mais que o normal',
  body: 'Seguimos tentando.',
);
const _Message _failureMessage = (
  title: 'Não conseguimos carregar seus dados.',
  body: 'Verifique sua conexão.',
);

const double _sideInset = 20;
const double _bodyGap = 4;

// O app reduz todo texto a 90% (`AppTextScaler`): na tela dão 18, 15 e 17.
const double _titleSize = 20;
const double _bodySize = 15 / 0.9;
const double _actionSize = 17 / 0.9;

TextStyle _titleStyle([Color? color]) => AppTypography.soraRegular(
      fontSize: _titleSize,
      height: 24 / 18,
      letterSpacing: -0.5,
      color: color,
    );

TextStyle _bodyStyle([Color? color]) => AppTypography.soraRegular(
      fontSize: _bodySize,
      height: 22 / 15,
      letterSpacing: -0.2,
      fontWeight: FontWeight.w400,
      color: color,
    );

/// Altura do maior dos dois recados na letra do aparelho.
double credentialFooterTextHeight(BuildContext context, double width) {
  final scaler = MediaQuery.textScalerOf(context);
  double heightOf(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: math.max(0, width - 2 * _sideInset));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  return [
    for (final message in [_slowMessage, _failureMessage])
      heightOf(message.title, _titleStyle()) +
          _bodyGap +
          heightOf(message.body, _bodyStyle()),
  ].reduce(math.max);
}

/// O que a tela diz fora da peça: a demora e a falha, no mesmo lugar.
class CredentialFooter extends StatelessWidget {
  const CredentialFooter({
    super.key,
    required this.pose,
    required this.progress,
    required this.layout,
    this.onRetry,
    this.onSignOut,
  });

  final CredentialPose pose;
  final CredentialProgress progress;
  final CredentialLayout layout;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;

  static const double _actionsInset = 16;
  static const double _textRise = 16;
  static const double _actionsRise = 48;

  @override
  Widget build(BuildContext context) {
    final palette = CredentialPalette.of(Theme.of(context).brightness);
    final slow = pose.slowText;
    final failure = pose.failure;
    return Stack(
      children: [
        if (progress.isSlow && slow.opacity > 0)
          _message(palette, _slowMessage, slow.opacity, slow.rise),
        if (failure.opacity > 0) ...[
          _message(
            palette,
            _failureMessage,
            failure.opacity,
            failure.rise * _textRise,
          ),
          Positioned(
            left: layout.footer.left + _actionsInset,
            width: layout.footer.width - 2 * _actionsInset,
            top: layout.footer.bottom -
                CredentialLayout.actionsHeight +
                failure.rise * _actionsRise,
            child: IgnorePointer(
              // Ao tentar de novo as ações ainda estão saindo da tela.
              ignoring: !progress.hasFailed,
              child: Opacity(
                opacity: failure.opacity,
                child: _Actions(
                  palette: palette,
                  onRetry: onRetry,
                  onSignOut: onSignOut,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _message(
    CredentialPalette palette,
    _Message message,
    double opacity,
    double rise,
  ) =>
      Positioned(
        left: layout.footer.left + _sideInset,
        width: layout.footer.width - 2 * _sideInset,
        top: layout.footer.top + rise,
        child: Opacity(
          opacity: opacity,
          child: Semantics(
            liveRegion: true,
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message.title, style: _titleStyle(palette.text)),
                  const SizedBox(height: _bodyGap),
                  Text(message.body, style: _bodyStyle(palette.textSoft)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.palette,
    required this.onRetry,
    required this.onSignOut,
  });

  final CredentialPalette palette;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: CredentialLayout.primaryHeight,
            child: FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: AppColors.black,
                shape: const StadiumBorder(),
              ),
              child: _label('Tentar novamente', _actionSize, FontWeight.w700),
            ),
          ),
          const SizedBox(height: CredentialLayout.actionsSpacing),
          SizedBox(
            height: CredentialLayout.secondaryHeight,
            child: TextButton(
              onPressed: onSignOut,
              style: TextButton.styleFrom(
                foregroundColor: palette.textSoft,
                shape: const StadiumBorder(),
              ),
              child: _label(
                'Sair da conta e voltar ao login',
                _bodySize,
                FontWeight.w600,
              ),
            ),
          ),
        ],
      );

  /// Letra grande do aparelho encolhe até caber, em vez de cortar.
  Widget _label(String text, double size, FontWeight weight) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: AppTypography.soraRegular(
            fontSize: size,
            fontWeight: weight,
            letterSpacing: -0.35,
          ),
        ),
      );
}
