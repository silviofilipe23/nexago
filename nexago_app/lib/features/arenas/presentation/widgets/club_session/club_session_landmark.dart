import 'package:flutter/widgets.dart';

/// Marca um pedaço da rolagem para o cabeçalho saber onde ele está na tela. A
/// altura muda com a fonte do sistema e com a faixa de cancelada, então não dá
/// para fixar o ponto da rolagem.
class ClubSessionLandmark {
  final GlobalKey key = GlobalKey();

  /// Alto do pedaço na tela agora. Nulo antes do primeiro layout.
  double? get top {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }
}
