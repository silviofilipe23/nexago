import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A folha do perfil público é a própria rolagem da tela: os primeiros
/// [range] pontos movem a folha do repouso ao alto; daí em diante rolam o
/// conteúdo. É isso que faz um só gesto subir a folha e continuar na lista, e
/// o inverso na volta.
///
/// Quem se desenha conforme a folha (capa, avatar, nome, ranking) ouve [scroll] e lê
/// [progress].
class PublicProfileSheetController {
  PublicProfileSheetController() {
    scroll.addListener(_noticeDetent);
  }

  static const _slideDuration = Duration(milliseconds: 420);
  static const _slideCurve = Cubic(0.16, 1, 0.3, 1);

  /// Diferença que o olho não vê: já está no detente.
  static const _tolerance = 0.5;

  /// Quanto do curso basta arrastar para trocar de detente.
  static const _switchShare = 0.24;

  /// Quanto à frente, em segundos, a velocidade do dedo conta.
  static const _flingReach = 0.19;

  /// Curso a partir do qual a tela já se comporta como folha aberta.
  static const _raisedShare = 0.5;

  final scroll = ScrollController(keepScrollOffset: false);
  final _raised = ValueNotifier(false);

  late final ScrollPhysics physics = _PublicProfileSheetPhysics(
    this,
    parent: const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    ),
  );

  /// "Reduzir movimento": a folha troca de detente sem deslizar.
  bool reduceMotion = false;

  double _range = 0;
  bool _isExpanded = false;

  /// Detente para onde a folha está indo sozinha. Se o conteúdo mudar de altura
  /// no caminho, o `Scrollable` refaz a simulação com a velocidade da hora; sem
  /// guardar o destino, a volta de uma puxada viraria impulso para expandir.
  bool? _settlesExpanded;

  double get range => _range;

  double get offset =>
      scroll.hasClients && scroll.position.hasPixels ? scroll.offset : 0;

  /// 0 em repouso, 1 expandida.
  double get progress =>
      _range <= 0 ? 0 : (offset / _range).clamp(0.0, 1.0).toDouble();

  /// [progress] para o paralaxe da capa: parado com movimento reduzido.
  double get motion => reduceMotion ? 0 : progress;

  /// Quanto a folha foi puxada para baixo além do repouso.
  double get pull => offset < 0 ? -offset : 0;

  /// Quanto o conteúdo rolou, com a folha já no alto.
  double get contentOffset => offset > _range ? offset - _range : 0;

  /// Quanto a folha subiu a partir do repouso (negativo quando puxada).
  double get lift => offset > _range ? _range : offset;

  /// Último detente em que a folha encostou.
  bool get isExpanded => _isExpanded;

  /// A folha passou da metade do curso: a barra compacta assume o lugar da
  /// capa, e tocar nela volta ao topo em vez de ampliar a foto.
  ValueListenable<bool> get raised => _raised;

  void dispose() {
    scroll.dispose();
    _raised.dispose();
  }

  /// Medida nova (aparelho girou): a folha segue no detente em que estava e o
  /// conteúdo na altura em que era lido. Chamado antes do layout.
  void updateRange(double next) {
    final previous = _range;
    if (previous == next) return;
    final depth = offset - previous;
    _range = next;
    if (!_isExpanded || !scroll.hasClients || !scroll.position.hasPixels) {
      return;
    }
    scroll.position.correctPixels(next + (depth > 0 ? depth : 0));
  }

  void toggle() => _slideTo(expanded: !_isExpanded);

  /// Folha no alto e conteúdo no começo: o que trocar de aba pede.
  void showContentStart() {
    if (!scroll.hasClients) return;
    if (offset > _range) {
      scroll.jumpTo(_range);
    } else {
      _slideTo(expanded: true);
    }
  }

  void _slideTo({required bool expanded}) {
    if (!scroll.hasClients) return;
    final target = expanded ? _range : 0.0;
    _settlesExpanded = expanded;
    if ((target - offset).abs() < _tolerance) return;
    if (reduceMotion) {
      scroll.jumpTo(target);
      return;
    }
    unawaited(
      scroll.animateTo(target, duration: _slideDuration, curve: _slideCurve),
    );
  }

  void _noticeDetent() {
    if (_range <= 0) return;
    _raised.value = progress > _raisedShare;
    final expanded = _isExpanded
        ? offset > _tolerance
        : offset >= _range - _tolerance;
    if (expanded == _isExpanded) return;
    _isExpanded = expanded;
    HapticFeedback.selectionClick();
  }

  /// Para onde vai a folha solta no meio do caminho.
  double _releaseTarget(double pixels, double velocity) {
    final landing = (pixels + velocity * _flingReach) / _range;
    final threshold = _isExpanded ? 1 - _switchShare : _switchShare;
    final expanded = _settlesExpanded ??= landing > threshold;
    return expanded ? _range : 0;
  }
}

/// Mola entre os detentes, com a velocidade do dedo; inércia normal dentro do
/// conteúdo, que para no começo dele em vez de derrubar a folha.
///
/// Lê o controlador, e não valores: o `Scrollable` guarda a primeira física
/// que viu, então medidas passadas por valor ficariam velhas.
class _PublicProfileSheetPhysics extends ScrollPhysics {
  const _PublicProfileSheetPhysics(this.sheet, {super.parent});

  final PublicProfileSheetController sheet;

  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 29,
  );

  @override
  _PublicProfileSheetPhysics applyTo(ScrollPhysics? ancestor) =>
      _PublicProfileSheetPhysics(sheet, parent: buildParent(ancestor));

  /// Só o dedo passa por aqui: ele tira a folha do caminho em que estava.
  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    sheet._settlesExpanded = null;
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final range = sheet.range;
    final pixels = position.pixels;
    if (range <= 0 || position.outOfRange) {
      if (pixels < 0) sheet._settlesExpanded = false;
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);

    if (pixels >= range - PublicProfileSheetController._tolerance) {
      if (velocity.abs() < tolerance.velocity) return null;
      return BouncingScrollSimulation(
        spring: spring,
        position: pixels,
        velocity: velocity,
        leadingExtent: range,
        trailingExtent: position.maxScrollExtent,
        tolerance: tolerance,
      );
    }

    final target = sheet._releaseTarget(pixels, velocity);
    if ((target - pixels).abs() < tolerance.distance) return null;
    if (sheet.reduceMotion) return _Arrived(target);
    return ScrollSpringSimulation(
      _spring,
      pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

/// Já chegou: com movimento reduzido a folha não desliza.
class _Arrived extends Simulation {
  _Arrived(this.target);

  final double target;

  @override
  double x(double time) => target;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}
