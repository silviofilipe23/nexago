import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'credential_look.dart';

/// Onde cada coisa fica. Tudo na largura do desenho; [scale] leva à tela.
@immutable
class CredentialLayout {
  const CredentialLayout._({
    required this.scale,
    required this.size,
    required this.headerTop,
    required this.cardTop,
    required this.cardHeight,
    required this.dockTop,
    required this.backRoom,
  });

  factory CredentialLayout.of(
    Size screen,
    EdgeInsets padding, {
    double keyboard = 0,
  }) {
    // Na tela grande cresce até encher a altura; na baixa, aperta o desenho.
    final scale = math.min(
      screen.width / CredentialLook.width,
      math.max(
        screen.height / _fullHeight,
        math.min(1.0, screen.height / _minHeight),
      ),
    );
    final size = screen / scale;
    final headerTop = math.max(padding.top / scale + 7, 12.0);
    final bottom = math.max(padding.bottom / scale + 2, 16.0);
    final top = headerTop + _headerBand;
    final room = size.height - top - _dockGap - dockHeight - bottom;
    final cardHeight = room.clamp(_minCard, CredentialLook.front.height);
    // Em tela alta, a credencial desce um pouco e o cordão a acompanha.
    final cardTop = top + math.max(0, room - cardHeight) * _sink;
    final floor = math.max(keyboard / scale + 8, bottom);
    return CredentialLayout._(
      scale: scale,
      size: size,
      headerTop: headerTop,
      cardTop: cardTop,
      cardHeight: cardHeight,
      dockTop: cardTop + cardHeight + _dockGap,
      backRoom: size.height - cardTop + backRise - floor,
    );
  }

  static const double _fullHeight = 820;
  static const double _minHeight = 600;
  static const double _headerBand = 58;
  static const double _dockGap = 20;
  static const double _minCard = 380;
  static const double _sink = 0.4;
  static const double _minBack = 260;

  static const double dockHeight = 98;

  /// O verso sobe um pouco, para caber mais.
  static const double backRise = 8;

  final double scale;
  final Size size;
  final double headerTop;
  final double cardTop;
  final double cardHeight;
  final double dockTop;

  /// Altura livre para o verso, já sem o teclado.
  final double backRoom;

  double backHeight({required bool hasUniform}) => math.max(
    _minBack,
    math.min(
      backRoom,
      hasUniform ? CredentialLook.backHeight : CredentialLook.backShortHeight,
    ),
  );

  /// Quanto a credencial sozinha anda para ficar no meio da tela.
  static const double alone = 27;

  /// A coluna do desenho, no meio de telas largas.
  double get inset => (size.width - CredentialLook.width) / 2;
}

/// A tela na largura do desenho, ampliada para o aparelho e centralizada.
class CredentialCanvas extends StatelessWidget {
  const CredentialCanvas({super.key, required this.builder});

  final Widget Function(BuildContext context, CredentialLayout layout) builder;

  static const double _maxText = 1.3;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _maxText,
    child: LayoutBuilder(
      builder: (context, box) {
        final layout = CredentialLayout.of(
          box.biggest,
          MediaQuery.viewPaddingOf(context),
          keyboard: MediaQuery.viewInsetsOf(context).bottom,
        );
        return FittedBox(
          fit: BoxFit.fill,
          child: SizedBox.fromSize(
            size: layout.size,
            child: Stack(
              children: [
                Positioned(
                  left: layout.inset,
                  top: 0,
                  bottom: 0,
                  width: CredentialLook.width,
                  child: builder(context, layout),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
