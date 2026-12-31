import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// A foto de perfil decodificada para a peça, que é desenhada sem widgets.
class OnboardingCredentialPhoto {
  OnboardingCredentialPhoto({required this.onChanged});

  /// A foto chegou depois de [show]; já em cache, ela está em [image] na volta.
  final VoidCallback onChanged;

  /// O maior lado do disco na tela, com folga para telas densas.
  static const int _side = 420;

  Uint8List? _bytes;
  ImageStream? _stream;
  ui.Image? _image;
  bool _isResolving = false;

  late final ImageStreamListener _listener = ImageStreamListener(
    _onImage,
    // Bytes que não abrem deixam o vulto no disco; o envio trata da foto.
    onError: (_, _) {},
  );

  ui.Image? get image => _image;

  void show(Uint8List? bytes) {
    if (identical(bytes, _bytes)) return;
    _bytes = bytes;
    _stream?.removeListener(_listener);
    _stream = null;
    if (bytes == null) {
      _replace(null);
      return;
    }
    _isResolving = true;
    _stream = ResizeImage(
      MemoryImage(bytes),
      width: _side,
      height: _side,
      policy: ResizeImagePolicy.fit,
    ).resolve(ImageConfiguration.empty)
      ..addListener(_listener);
    _isResolving = false;
  }

  void _onImage(ImageInfo info, bool _) {
    final image = info.image.clone();
    info.dispose();
    _replace(image);
    if (!_isResolving) onChanged();
  }

  void _replace(ui.Image? image) {
    _image?.dispose();
    _image = image;
  }

  void dispose() {
    _stream?.removeListener(_listener);
    _replace(null);
  }
}
