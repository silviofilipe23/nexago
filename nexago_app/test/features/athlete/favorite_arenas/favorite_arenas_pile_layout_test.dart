import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/favorite_arenas/favorite_arenas_pile_layout.dart';

/// O quadro do desenho: 390 × 844, com 54 em cima e 34 embaixo.
const _frame = FavoritePileViewport(height: 844, topInset: 54, bottomInset: 34);

List<String> _ids(int count) => [for (var i = 0; i < count; i++) 'a$i'];

FavoritePileLayout _layout(
  int count, {
  String? open,
  FavoritePileViewport viewport = _frame,
}) =>
    layoutFavoritePile(ids: _ids(count), openId: open, viewport: viewport);

/// Topo de cada cartão, na ordem.
List<double> _tops(FavoritePileLayout layout, Iterable<String> ids) =>
    [for (final id in ids) layout.poses[id]!.y];

void main() {
  group('pilha fechada', () {
    test('seis favoritas batem com o desenho', () {
      final layout = _layout(6);
      expect(layout.openId, isNull);
      expect(layout.scrolls, isFalse);
      expect(_tops(layout, _ids(6)), [160, 252, 344, 436, 528, 620]);
      expect(layout.poses['a5']!.height, 190);
      // Termina na área segura, sem encostar no indicador.
      expect(620 + 190, _frame.foot);
    });

    test('com poucas favoritas as faixas crescem até preencher', () {
      for (final count in [2, 3, 4, 5]) {
        final layout = _layout(count);
        final last = layout.poses['a${count - 1}']!;
        expect(layout.scrolls, isFalse, reason: '$count favoritas');
        expect(last.y + last.height, closeTo(_frame.foot, count.toDouble()));
        expect(layout.strips['a0'], greaterThan(92));
      }
    });

    test('os de trás são mais estreitos que o da frente', () {
      final scales = [
        for (final id in _ids(6)) _layout(6).poses[id]!.scale,
      ];
      expect(scales.last, 1);
      for (var i = 1; i < scales.length; i++) {
        expect(scales[i], greaterThan(scales[i - 1]));
      }
      // Numa pilha longa o estreitamento para, senão o fundo viraria um risco.
      expect(_layout(12).poses['a0']!.scale, _layout(6).poses['a0']!.scale);
    });

    test('sem caber, rola e a faixa não passa do mínimo', () {
      final layout = _layout(12);
      expect(layout.scrolls, isTrue);
      expect(layout.strips['a0'], 92);
      expect(layout.contentHeight, 160 + 11 * 92 + 190 + 34);
    });

    test('fonte grande aumenta as faixas', () {
      final layout = _layout(
        6,
        viewport: const FavoritePileViewport(
          height: 844,
          topInset: 54,
          bottomInset: 34,
          textGrowth: 1.5,
        ),
      );
      expect(layout.strips['a0'], 92 + 22);
      expect(layout.scrolls, isTrue);
    });

    test('sem indicador de início sobra folga embaixo', () {
      const viewport =
          FavoritePileViewport(height: 640, topInset: 24, bottomInset: 0);
      expect(viewport.foot, 640 - 16);
    });
  });

  group('um cartão aberto', () {
    test('seis favoritas batem com o desenho', () {
      final layout = _layout(6, open: 'a2');
      expect(layout.openId, 'a2');
      expect(layout.scrolls, isFalse);
      final open = layout.poses['a2']!;
      expect((open.y, open.height, open.openness), (114, 404, 1));
      // As outras descem juntas, na mesma ordem, com 12 de vão.
      expect(
        _tops(layout, ['a0', 'a1', 'a3', 'a4', 'a5']),
        [530, 586, 642, 698, 754],
      );
      expect(layout.poses['a0']!.compactness, 1);
    });

    test('com poucas o vão continua 12 e o conjunto preenche a tela', () {
      for (final count in [2, 3, 4]) {
        final layout = _layout(count, open: 'a0');
        final open = layout.poses['a0']!;
        expect(layout.poses['a1']!.y - (open.y + open.height), 12);
        final last = 'a${count - 1}';
        expect(
          layout.poses[last]!.y + layout.strips[last]!,
          closeTo(_frame.foot, 0.01),
        );
      }
    });

    test('doze rolam com faixas de 56', () {
      final layout = _layout(12, open: 'a6');
      expect(layout.scrolls, isTrue);
      expect(layout.strips['a0'], 56);
      expect(layout.poses['a6']!.y, _frame.openTop);
    });

    test('tela baixa encolhe o cartão até o mínimo e rola', () {
      final layout = _layout(
        6,
        open: 'a0',
        viewport: const FavoritePileViewport(
            height: 568, topInset: 20, bottomInset: 0),
      );
      expect(layout.poses['a0']!.height, FavoritePileMetrics.openHeightMin);
      expect(layout.scrolls, isTrue);
    });

    test('id que não está na lista deixa a pilha fechada', () {
      expect(_layout(3, open: 'outra').openId, isNull);
    });
  });

  test('uma favorita só fica aberta, com o espaço de buscar embaixo', () {
    final layout = _layout(1);
    expect(layout.openId, 'a0');
    final open = layout.poses['a0']!;
    expect(layout.searchTop, open.y + open.height + 12);
    expect(layout.searchTop! + 92, _frame.foot);
    expect(layout.scrolls, isFalse);
  });

  test('sem favoritas não há o que arrumar', () {
    final layout = _layout(0);
    expect(layout.poses, isEmpty);
    expect(layout.openId, isNull);
    expect(layout.scrolls, isFalse);
  });

  test('o aviso de desfazer sobe o pé, com a mesma janela', () {
    const lifted = FavoritePileViewport(
      height: 844,
      topInset: 54,
      bottomInset: 34,
      footLift: 88,
    );
    expect(lifted.sameFrameAs(_frame), isTrue);
    expect(lifted, isNot(_frame));
    final last = _layout(5, viewport: lifted).poses['a4']!;
    expect(last.y + last.height, lessThanOrEqualTo(_frame.foot - 88));
  });

  group('rolagem ao fechar', () {
    double reveal(String id, double previous, {int count = 12}) =>
        favoritePileRevealOffset(
          closed: _layout(count),
          id: id,
          viewport: _frame,
          previous: previous,
        );

    test('volta para onde estava se a arena já aparece ali', () {
      expect(reveal('a5', 200), 200);
    });

    test('anda o bastante para mostrar a arena que estava aberta', () {
      final layout = _layout(12);
      final offset = reveal('a11', 0);
      final last = layout.poses['a11']!;
      expect(last.y + last.height - offset, _frame.foot);
      expect(reveal('a0', 500), layout.poses['a0']!.y - _frame.openTop);
    });

    test('pilha que cabe não rola', () {
      expect(reveal('a5', 300, count: 6), 0);
    });
  });
}
