import 'package:flutter/widgets.dart';

import '../../../domain/arena_review.dart';

/// De onde "Avaliar a arena" se abre: a ilha da Agenda. Vai no `extra` da rota;
/// sem ele (link, push, detalhe da reserva) a tela entra como qualquer outra.
@immutable
class ArenaReviewOrigin {
  const ArenaReviewOrigin({
    required this.island,
    required this.radius,
    required this.photoWidth,
    required this.screen,
    required this.review,
    required this.rating,
  });

  /// A cápsula na tela, e a largura da foto à esquerda dela.
  final Rect island;
  final double radius;
  final double photoWidth;

  /// Tamanho da tela na abertura: girou, a posição guardada não vale mais.
  final Size screen;

  /// A reserva que a ilha já tinha lida, com a capa: a tela abre pronta.
  final PendingArenaReview review;
  final int rating;
}
