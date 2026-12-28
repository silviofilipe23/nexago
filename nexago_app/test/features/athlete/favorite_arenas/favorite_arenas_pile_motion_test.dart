import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import 'package:nexago_app/features/athlete/presentation/favorite_arenas/favorite_arenas_pile_motion.dart';

const _frame = FavoritePileViewport(height: 844, topInset: 54, bottomInset: 34);
const _six = ['a', 'b', 'c', 'd', 'e', 'f'];

void main() {
  late FavoritePileMotion motion;
  setUp(() => motion = FavoritePileMotion());
  tearDown(() => motion.dispose());

  bool update({
    List<String> order = _six,
    String? open,
    FavoritePileViewport viewport = _frame,
    bool reduceMotion = false,
  }) =>
      motion.update(
        order: order,
        openId: open,
        viewport: viewport,
        exitX: -430,
        reduceMotion: reduceMotion,
      );

  /// Anda até parar; falha se não parar em dois segundos.
  void settle() {
    for (var i = 0; i < 120; i++) {
      if (!motion.tick(1 / 60)) return;
    }
    fail('a pilha não assentou');
  }

  void expectAtRest() {
    for (final MapEntry(:key, :value) in motion.layout.poses.entries) {
      final pose = motion.poseOf(key)!;
      expect(pose.y, closeTo(value.y, 0.3));
      expect(pose.height, closeTo(value.height, 0.3));
      expect(pose.x, closeTo(0, 0.3));
    }
  }

  test('a primeira arrumação já nasce no lugar', () {
    expect(update(open: 'b'), isFalse);
    expectAtRest();
    expect(motion.condense, 1);
  });

  test('chamar de novo com o mesmo não religa o movimento', () {
    update();
    expect(update(), isFalse);
    update(order: ['a']);
    settle();
    expect(update(order: ['a']), isFalse);
  });

  test('abrir anda aos poucos e assenta no lugar', () {
    update();
    expect(update(open: 'c'), isTrue);
    motion.tick(1 / 60);
    final openness = motion.poseOf('c')!.openness;
    expect(openness, greaterThan(0));
    expect(openness, lessThan(0.5));
    settle();
    expectAtRest();
    expect(motion.poseOf('c')!.openness, 1);
    expect(motion.condense, 1);
  });

  test('trocar no meio do movimento segue de onde estava', () {
    update();
    update(open: 'c');
    for (var i = 0; i < 6; i++) {
      motion.tick(1 / 60);
    }
    final before = motion.poseOf('c')!.y;
    update(open: 'e');
    expect(motion.poseOf('c')!.y, before);
    settle();
    expectAtRest();
  });

  test('quem sai desliza para fora, quem volta entra pelo mesmo lado', () {
    update(open: 'c');
    final rest = [..._six]..remove('c');
    update(order: rest);
    expect(motion.leaving, ['c']);
    motion.tick(1 / 60);
    expect(motion.poseOf('c')!.x, lessThan(0));
    settle();
    expect(motion.leaving, isEmpty);
    expect(motion.poseOf('c'), isNull);

    update(open: 'c');
    expect(motion.poseOf('c')!.x, -430);
    settle();
    expectAtRest();
  });

  test('reduzir movimento troca direto', () {
    update(reduceMotion: true);
    expect(update(open: 'c', reduceMotion: true), isFalse);
    expectAtRest();
    expect(
      update(order: [..._six]..remove('c'), reduceMotion: true),
      isFalse,
    );
    expect(motion.leaving, isEmpty);
    expectAtRest();
  });

  test('girar a tela arruma sem animar; o aviso anima', () {
    update();
    const lifted = FavoritePileViewport(
      height: 844,
      topInset: 54,
      bottomInset: 34,
      footLift: 88,
    );
    expect(update(viewport: lifted), isTrue);
    const wide =
        FavoritePileViewport(height: 390, topInset: 0, bottomInset: 21);
    expect(update(viewport: wide), isFalse);
    expectAtRest();
  });

  test('a rolagem que pula desloca as poses o mesmo tanto', () {
    update();
    final before = motion.poseOf('c')!.y;
    motion.rebase(-120, condense: 0.8);
    expect(motion.poseOf('c')!.y, before - 120);
    expect(motion.condense, 0.8);
  });

  group('arrastar', () {
    FavoritePileRelease drag(String id, double distance, {double speed = 0}) {
      motion
        ..dragStart(id)
        ..dragUpdate(distance);
      return motion.dragEnd(speed);
    }

    test('puxar a faixa para cima abre a partir de 64 ou num toque rápido', () {
      update();
      expect(drag('c', -40), FavoritePileRelease.settle);
      expect(drag('c', -80), FavoritePileRelease.open);
      expect(drag('c', -20, speed: -900), FavoritePileRelease.open);
      expect(drag('c', 120), FavoritePileRelease.settle);
    });

    test('puxar o aberto para baixo fecha', () {
      update(open: 'c');
      expect(drag('c', 50), FavoritePileRelease.settle);
      expect(drag('c', 100), FavoritePileRelease.close);
      expect(drag('c', 20, speed: 900), FavoritePileRelease.close);
      expect(drag('c', -200), FavoritePileRelease.settle);
    });

    test('arrastar enquanto outro sai não deixa o que sai parado', () {
      update();
      update(order: [..._six]..remove('c'));
      motion.tick(1 / 60);
      motion
        ..dragStart('d')
        ..dragUpdate(-30);
      expect(motion.leaving, isEmpty);
      expect(motion.poseOf('c'), isNull);
    });

    test('uma favorita só estica, mas não fecha', () {
      update(order: ['a']);
      expect(drag('a', 300, speed: 2000), FavoritePileRelease.settle);
    });

    test('o cartão acompanha o dedo e volta se soltar antes', () {
      update();
      motion
        ..dragStart('c')
        ..dragUpdate(-50);
      expect(motion.isDragging, isTrue);
      expect(motion.poseOf('c')!.y, lessThan(motion.layout.poses['c']!.y));
      expect(motion.tick(1 / 60), isFalse);
      motion.dragCancel();
      settle();
      expectAtRest();
    });
  });
}
