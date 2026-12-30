import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/class_wallet.dart';
import 'wallet_look.dart';

/// As alturas da pilha com um ingresso à frente: as bordas de trás, o corpo e
/// o tamanho da hora.
@immutable
class WalletPileLayout {
  const WalletPileLayout({
    required this.edges,
    required this.front,
    required this.hour,
  });

  /// Da borda logo atrás do ingresso da frente para o fundo.
  final List<double> edges;

  /// O ingresso da frente inteiro, com o canhoto.
  final double front;
  final double hour;
}

/// Quanto cabe na tela com esta fonte. Aperta primeiro as bordas, depois
/// mostra menos delas; se nem o ingresso da frente cabe, a pilha rola.
@immutable
class WalletMetrics {
  const WalletMetrics._({
    required this.height,
    required this.stub,
    required this.scrolls,
    required this.isLarge,
    required this.isNarrow,
    required double edgeMin,
    required double body,
    required double notice,
  }) : _edgeMin = edgeMin,
       _body = body,
       _notice = notice;

  factory WalletMetrics.of(
    BuildContext context, {
    required double height,
    required Iterable<WalletTicket> tickets,
  }) {
    final text = WalletTextScale.of(context);
    final stub = _stubHeight(text);
    final notice = tickets.any((t) => t.training.locationChanged)
        ? text.line(13, 18) + 8 + 12
        : 0.0;
    final body = _bodyHeight(text) + notice;
    final edgeMin = math.max(44.0, text.line(16, 26) + 14);
    final least = stub + body + _hours.last + _gapTop + gapBottom;
    final scrolls = height < least;
    return WalletMetrics._(
      height: scrolls
          ? least +
                _scrollHour -
                _hours.last +
                edgeMin * _scrollEdges +
                _slivers
          : height,
      stub: stub,
      scrolls: scrolls,
      isLarge: text.isLarge,
      isNarrow: MediaQuery.sizeOf(context).width < _narrow,
      edgeMin: edgeMin,
      body: body,
      notice: notice,
    );
  }

  /// A área da pilha: a da tela ou, quando rola, a que a pilha pede.
  final double height;
  final double stub;
  final bool scrolls;
  final bool isLarge;
  final bool isNarrow;
  final double _edgeMin;

  /// O corpo do ingresso sem a hora, já com a fita de "Local diferente"
  /// quando algum tem.
  final double _body;
  final double _notice;

  /// O que aparece de cada uma das duas últimas, só um fio.
  static const double sliver = 6;
  static const double gapBottom = 8;
  static const double _gapTop = 8;
  static const double _slivers = sliver * 2;
  static const int _scrollEdges = 2;
  static const double _scrollHour = 82;

  /// Quanto o ingresso da frente pode crescer além do desenho.
  static const double _stretch = 60;
  static const List<double> _hours = [108, 94, 82, 72, 64, 52];

  /// A maior hora que não cobre a foto do esporte.
  static const double _maxOverArt = 94;
  static const double _maxOverArtNarrow = 72;
  static const double _narrow = 360;

  /// As medidas do desenho, por quantas bordas aparecem.
  static const List<(double, List<double>)> _drawn = [
    (500, []),
    (480, [88]),
    (452, [76, 68]),
    (428, [60, 56, 52]),
    (412, [52, 48, 44, 44]),
  ];

  static double _stubHeight(WalletTextScale text) {
    final button = math.max(52.0, text.line(17, 22) + 8);
    final hint = text.line(12, 17) * (text.isLarge ? 4 : 2);
    return math.max(118.0, 14 + button + 8 + hint + 10);
  }

  static double _bodyHeight(WalletTextScale text) {
    final pair = text.line(14, 18) + text.line(12, 16);
    final people = math.max(WalletLook.avatar, pair);
    return math.max(WalletLook.band, text.line(12, 16) + 16) +
        12 +
        text.line(22, 26) +
        4 +
        text.line(15, 20) +
        12 +
        text.line(20, 26) * (text.isLarge ? 2 : 1) +
        8 +
        (text.isLarge ? people + 8 + pair : people) +
        16 +
        4;
  }

  /// A pilha com [ticket] à frente e [behind] ingressos atrás.
  WalletPileLayout layout(WalletTicket ticket, int behind) {
    final room = height - gapBottom - _gapTop;
    final least = stub + _body + _hours.last;
    var shown = math.min(_drawn.length - 1, behind);
    double left(int k) =>
        room - sliver * math.min(2, behind - k) - _edgeMin * k;
    while (shown > 0 && left(shown) < least) {
      shown--;
    }
    final (drawn, edges) = _drawn[shown];
    final free = left(shown) + _edgeMin * shown;
    final edgesDrawn = edges.fold<double>(0, (sum, e) => sum + e);
    final front = (free - edgesDrawn).clamp(
      least,
      math.max<double>(least, drawn + _stretch),
    );
    final hasNotice = ticket.training.locationChanged;
    final hourRoom = front - stub - _body + (hasNotice ? 0 : _notice);
    final overArt = isNarrow ? _maxOverArtNarrow : _maxOverArt;
    final most = shown >= 3
        ? math.min(82.0, overArt)
        : ticket.paper == WalletPaper.arena
        ? overArt
        : _hours.first;
    return WalletPileLayout(
      edges: _share(edges, math.min(free - front, edgesDrawn * 1.25)),
      front: front,
      hour: _hours.firstWhere(
        (h) => h <= math.min(hourRoom, most),
        orElse: () => _hours.last,
      ),
    );
  }

  /// [total] entre as bordas: o mínimo de cada uma e, do resto, mais para as
  /// da frente.
  List<double> _share(List<double> drawn, double total) {
    if (drawn.isEmpty) return const [];
    final extra = math.max(0.0, total - _edgeMin * drawn.length);
    final weights = [for (final e in drawn) e - drawn.last + 4];
    final sum = weights.fold<double>(0, (a, b) => a + b);
    return [for (final w in weights) _edgeMin + extra * w / sum];
  }

  @override
  bool operator ==(Object other) =>
      other is WalletMetrics &&
      other.height == height &&
      other.stub == stub &&
      other.scrolls == scrolls &&
      other.isNarrow == isNarrow &&
      other._edgeMin == _edgeMin &&
      other._body == _body &&
      other._notice == _notice;

  @override
  int get hashCode =>
      Object.hash(height, stub, scrolls, _edgeMin, _body, _notice);
}
