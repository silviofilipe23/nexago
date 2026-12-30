import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';

/// O QR da cobrança: a imagem que veio com ela ou, sem imagem, o desenho do
/// próprio código. Imagem quebrada não vira nada: sobra copiar o código.
@immutable
class WalletQrSource {
  const WalletQrSource._({this.bytes, this.code});

  final Uint8List? bytes;
  final String? code;

  static WalletQrSource? of({required String image, required String code}) {
    if (image.isEmpty) {
      return code.isEmpty ? null : WalletQrSource._(code: code);
    }
    try {
      return WalletQrSource._(
        bytes: base64Decode(
          image.contains(',') ? image.split(',').last : image,
        ),
      );
    } on FormatException {
      return null;
    }
  }
}

class WalletQrImage extends StatelessWidget {
  const WalletQrImage(this.source, {super.key});

  final WalletQrSource source;

  @override
  Widget build(BuildContext context) {
    final bytes = source.bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    return QrImageView(data: source.code!, padding: EdgeInsets.zero);
  }
}

/// O QR pequeno, no canto do verso.
class WalletQrThumb extends StatelessWidget {
  const WalletQrThumb({super.key, required this.source, required this.onTap});

  final WalletQrSource source;
  final VoidCallback onTap;

  static const double size = 90;

  @override
  Widget build(BuildContext context) => SpotPressable(
    key: const Key('wallet-qr'),
    label: 'Ampliar o QR code',
    radius: 16,
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33141428),
                offset: Offset(0, 3),
                blurRadius: 8,
              ),
            ],
          ),
          child: WalletQrImage(source),
        ),
        const SizedBox(height: 7),
        Text(
          'Ampliar QR',
          style: SpotText.sora(
            12,
            color: WalletLook.ink,
            spacing: -0.2,
            line: 15,
          ),
        ),
      ],
    ),
  );
}

/// O QR grande, por cima do cartão, para outro aparelho ler.
class WalletQrPanel extends StatelessWidget {
  const WalletQrPanel({super.key, required this.source, required this.onClose});

  final WalletQrSource source;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    label: 'QR code do Pix',
    child: DecoratedBox(
      key: const Key('wallet-qr-panel'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(WalletLook.cardRadius),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 14, 20),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pague com outro aparelho',
                        style: SpotText.sora(
                          16,
                          weight: FontWeight.w800,
                          color: WalletLook.ink,
                          spacing: -0.5,
                          line: 22,
                        ),
                      ),
                      Text(
                        'Abra o banco nele e leia este código.',
                        style: SpotText.sora(
                          13,
                          weight: FontWeight.w600,
                          color: const Color(0xFF4A4A52),
                          spacing: -0.2,
                          line: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                SpotPressable(
                  label: 'Fechar o QR code',
                  onTap: onClose,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFECECF0),
                    ),
                    child: SizedBox.square(
                      dimension: SpotLook.minTarget,
                      child: Center(
                        child: SpotIcon(
                          SpotGlyph.close,
                          size: 18,
                          color: WalletLook.ink,
                          stroke: 2.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: WalletQrImage(source),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
