import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_photo.dart';
import 'wallet_look.dart';

/// Alguém do elenco, em disco claro: a foto, ou as iniciais.
class WalletPersonDisc extends StatelessWidget {
  const WalletPersonDisc({
    super.key,
    required this.person,
    required this.size,
    this.isShaded = false,
  });

  final WalletPerson? person;
  final double size;

  /// Atrás de outro disco: mais escuro e sem letras, que sairiam cortadas.
  final bool isShaded;

  static const List<Color> _bright = [Color(0xFFFFFFFF), Color(0xFFD2D2D9)];
  static const List<Color> _shaded = [Color(0xFFB4B4BD), Color(0xFF94949E)];

  @override
  Widget build(BuildContext context) {
    final letters = isShaded || person == null
        ? const SizedBox.shrink()
        : person!.initials.isEmpty
        ? Center(
            child: SpotIcon(
              SpotGlyph.person,
              size: size * 0.5,
              color: WalletLook.ink,
            ),
          )
        : SpotInitials(person!.initials, discSize: size);
    final url = person?.photoUrl;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: const Alignment(-0.42, -0.91),
          end: const Alignment(0.42, 0.91),
          colors: isShaded ? _shaded : _bright,
        ),
      ),
      child: url == null
          ? letters
          : SpotPortrait(url: url, size: size, fallback: letters),
    );
  }
}
