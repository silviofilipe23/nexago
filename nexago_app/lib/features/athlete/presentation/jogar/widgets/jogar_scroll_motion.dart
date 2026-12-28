import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show ScrollController;

/// Onde ficam as peças do cabeçalho, da barra de status para baixo. O palco
/// usa as mesmas contas para começar logo depois dele.
@immutable
class JogarHeaderMetrics {
  const JogarHeaderMetrics({required this.safeTop, required this.scaler});

  final double safeTop;

  /// Já com o teto de [maxTextScale].
  final TextScaler scaler;

  /// O cabeçalho é fixo e tem altura contada, como a `AppBar`: acima disto o
  /// texto dele para de crescer.
  static const double maxTextScale = 1.3;

  static const double capsuleHeight = 52;
  static const double citySize = 12;
  static const double cityHeight = 1.25;
  static const double titleSize = 38;
  static const double titleHeight = 46 / 38;

  double get capsuleTop => safeTop + 8;
  double get capsuleCenter => capsuleTop + capsuleHeight / 2;
  double get cityTop => safeTop + 9;
  double get titleTop => cityTop + scaler.scale(citySize) * cityHeight - 3;
  double get titleLine => scaler.scale(titleSize) * titleHeight;

  /// Fim do cabeçalho aberto: daqui para baixo é o conteúdo do palco.
  double get extent => titleTop + titleLine + 5;

  /// Quanto o título sobe até o meio da cápsula.
  double get titleTravel => capsuleCenter - (titleTop + titleLine / 2);

  /// Até onde vai o véu atrás da cápsula.
  double get scrimHeight => capsuleTop + capsuleHeight + 22;
}

/// O que a rolagem do hub move: título que vira cápsula, palco mais lento que
/// o conteúdo e a superfície que passa por baixo do cabeçalho. Tudo sai do
/// deslocamento, nada anda por tempo.
///
/// Só junta o controller da aba (que o toque na aba ativa usa para voltar ao
/// topo) com a altura do palco, medida no layout porque muda com a fonte do
/// sistema e com o próximo jogo.
class JogarScrollMotion extends ChangeNotifier {
  JogarScrollMotion(this._controller) {
    _controller.addListener(notifyListeners);
  }

  final ScrollController _controller;

  static const double _condenseDistance = 48;
  static const double _stageLag = 0.35;
  static const double _photoLag = 0.12;
  static const double _maxShade = 0.55;
  static const double _shadeDistance = 700;

  double? _stageHeight;

  void updateStageHeight(double height) {
    if (_stageHeight == height) return;
    _stageHeight = height;
    notifyListeners();
  }

  /// Negativo enquanto a lista é puxada para baixo do topo.
  double get offset => _controller.hasClients && _controller.position.hasPixels
      ? _controller.offset
      : 0;

  double get _scrolled => math.max(0, offset);

  /// 0 = cabeçalho aberto, 1 = cápsula.
  double get condensed => (_scrolled / _condenseDistance).clamp(0, 1);

  double get stageShift => _scrolled * _stageLag;
  double get photoShift => _scrolled * _photoLag;

  /// Escurece o palco enquanto a superfície o cobre.
  double get stageShade => math.min(_maxShade, _scrolled / _shadeDistance);

  /// Quanto a lista foi puxada além do topo: a foto estica para cobrir.
  double get pull => math.max(0, -offset);

  /// 0 enquanto o alto da superfície está abaixo de [from]; 1 quando passou
  /// de [to] (pontos da tela, [from] > [to]).
  double surfaceOver({required double from, required double to}) {
    final height = _stageHeight;
    if (height == null) return 0;
    final surfaceTop = height - offset;
    // Sem barra de status (safe area zero) os dois pontos coincidem.
    if (from <= to) return surfaceTop <= to ? 1 : 0;
    return ((from - surfaceTop) / (from - to)).clamp(0, 1);
  }

  @override
  void dispose() {
    _controller.removeListener(notifyListeners);
    super.dispose();
  }
}
