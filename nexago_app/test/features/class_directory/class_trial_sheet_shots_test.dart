import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';

import 'class_provider_palco_test_support.dart';
import 'class_trial_test_support.dart';

/// Só gera imagem, para comparar com o desenho "Folha" a olho:
///
/// `CLASS_TRIAL_SHOTS=/caminho flutter test <este arquivo>`
///
/// `CLASS_TRIAL_COVER=/foto.webp` põe a capa da Arena CFC atrás da folha; sem
/// ela, a arte padrão.
void main() {
  final outDir = Platform.environment['CLASS_TRIAL_SHOTS'];
  final cover = Platform.environment['CLASS_TRIAL_COVER'];

  setUpAll(loadClassDirectoryFonts);

  /// Põe a foto do disco no cache, no lugar da que viria da rede.
  Future<void> seedCover(WidgetTester tester) => tester.runAsync(() async {
        final codec =
            await ui.instantiateImageCodec(await File(cover!).readAsBytes());
        final image = (await codec.getNextFrame()).image;
        PaintingBinding.instance.imageCache.putIfAbsent(
          const CachedNetworkImageProvider(palcoCoverUrl),
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
      });

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await settlePalco(tester);
    final layer = tester.binding.rootElement!.renderObject!.debugLayer;
    final view = tester.binding.renderViews.first;
    await tester.runAsync(() async {
      final image = await (layer! as OffsetLayer).toImage(
        Offset.zero & view.size,
        pixelRatio: 2,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDir!).create(recursive: true);
      await File('$outDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  void shot(
    String name, {
    ClassProviderDetail? detail,
    ClassTrialOptions? data,
    String classId = 't2',
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    bool loading = false,
    Future<void> Function(WidgetTester tester, FakeTrialRepository repo)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (cover != null) await seedCover(tester);
      final repo = FakeTrialRepository(
        data ?? ClassTrialOptions(bookInApp: true, options: trialCfcOptions),
      );
      if (loading) repo.reload = Completer();
      await pumpTrial(
        tester,
        detail:
            detail ?? palcoCfc(coverUrl: cover == null ? null : palcoCoverUrl),
        repo: repo,
        classId: classId,
        brightness: brightness,
        size: size,
        safeArea: safeArea,
        textScale: textScale,
      );
      await act?.call(tester, repo);
      await settlePalco(tester);
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settlePalco(tester);
  }

  Future<void> thursday(WidgetTester tester, FakeTrialRepository _) async {
    await tapKey(tester, 'class-trial-day-2026-12-31');
    // Com fonte grande o segundo cartão está abaixo da dobra.
    await tester.ensureVisible(
      find.byKey(const Key('class-trial-option-1231-t4')),
    );
    await settlePalco(tester);
    await tapKey(tester, 'class-trial-option-1231-t4');
  }

  Future<void> submit(WidgetTester tester, FakeTrialRepository _) =>
      tapKey(tester, 'class-trial-submit');

  Future<void> fail(WidgetTester tester, FakeTrialRepository repo) async {
    await thursday(tester, repo);
    repo
      ..bookError = const ClassDirectoryException('A aula está sem vaga.')
      ..data = ClassTrialOptions(
        bookInApp: true,
        options: [
          for (final o in trialCfcOptions)
            if (o.sessionId != '1231-t4') o,
        ],
      );
    await submit(tester, repo);
  }

  /// Uma aula só, e nem o pedido nem a lista nova chegam.
  Future<void> offline(WidgetTester tester, FakeTrialRepository repo) {
    repo
      ..bookError = const ClassDirectoryException(
        'Não foi possível agendar a experimental. Tente novamente.',
        code: 'unavailable',
      )
      ..loadError = const ClassDirectoryException('Sem conexão.');
    return submit(tester, repo);
  }

  Future<void> askCancel(WidgetTester tester, FakeTrialRepository _) =>
      tapKey(tester, 'class-trial-cancel');

  final pending = ClassTrialOptions(
    bookInApp: true,
    booked: trialCtBooked,
    bookedStatus: 'pending',
    bookingId: 'b1',
  );
  final confirmed = ClassTrialOptions(
    bookInApp: true,
    booked: trialCtBooked,
    bookedStatus: 'confirmed',
    bookingId: 'b1',
  );
  final single = ClassTrialOptions(
    bookInApp: true,
    options: [trialCfcOption('2026-12-31', 't4', 1)],
  );
  const empty = ClassTrialOptions(bookInApp: true);

  // As cenas do desenho.
  shot('abrir');
  shot('quinta', act: thursday);
  shot('marcada', act: submit);
  shot('erro', act: fail);
  shot('ct', detail: trialCt, data: pending);
  shot('ct-desmarcar', detail: trialCt, data: pending, act: askCancel);
  shot('vazio', data: empty);

  const light = Brightness.light;
  shot('abrir-claro', brightness: light);
  shot('quinta-claro', brightness: light, act: thursday);
  shot('marcada-claro', brightness: light, act: submit);
  shot('erro-claro', brightness: light, act: fail);
  shot(
    'ct-desmarcar-claro',
    brightness: light,
    detail: trialCt,
    data: pending,
    act: askCancel,
  );
  shot('vazio-claro', brightness: light, data: empty);

  // Fora do desenho.
  shot('erro-sem-rede', data: single, act: offline);
  shot('ct-confirmada', detail: trialCt, data: confirmed);
  shot('abrir-fonte-grande', textScale: 2);
  shot('quinta-fonte-grande', textScale: 2, act: thursday);
  shot('marcada-fonte-grande', textScale: 2, act: submit);
  shot('abrir-fonte-130', textScale: 1.3);
  shot('carregando', loading: true);
  shot(
    'salvando',
    act: (tester, repo) async {
      repo.gate = Completer();
      await submit(tester, repo);
    },
  );
  shot(
    'falha',
    act: (tester, repo) async {
      await tapKey(tester, 'class-trial-close');
      repo.loadError = const ClassDirectoryException(
        'Não foi possível carregar os horários da experimental.',
      );
      await openTrial(tester, classId: 't2');
    },
  );
  shot(
    'tres-aulas',
    data: ClassTrialOptions(
      bookInApp: true,
      options: [
        ...trialCfcOptions,
        trialOption(
          'x3',
          'x',
          '2026-12-31',
          '21:30',
          end: '22:30',
          name: 'Vôlei Noturno',
          level: 'intermediario',
          teacher: 'Rafa Dias',
          place: 'Quadra 3',
        ),
      ],
    ),
    act: (tester, repo) => tapKey(tester, 'class-trial-day-2026-12-31'),
  );
  shot(
    'recusada-recarregando',
    data: single,
    act: (tester, repo) async {
      repo
        ..bookError = const ClassDirectoryException('A aula está sem vaga.')
        ..reload = Completer();
      await submit(tester, repo);
    },
  );
  shot(
    'ultima-semana',
    act: (tester, repo) async {
      for (var i = 0; i < 3; i++) {
        await tapKey(tester, 'class-trial-week-next');
      }
    },
  );
  shot(
    'servidor-antigo',
    data: ClassTrialOptions(bookInApp: false, options: trialCfcOptions),
  );
  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);
  shot('tela-320', size: small, safeArea: smallSafe);
  shot('tela-320-quinta', size: small, safeArea: smallSafe, act: thursday);
  shot('tela-320-marcada', size: small, safeArea: smallSafe, act: submit);
  shot(
    'tela-320-erro-sem-rede',
    size: small,
    safeArea: smallSafe,
    data: single,
    act: offline,
  );
  shot('tablet', size: const Size(1024, 1366));
}
