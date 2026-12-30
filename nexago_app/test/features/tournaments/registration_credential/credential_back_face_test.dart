import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_actions.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_back.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_models.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_scene.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_uniform_selection.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_credential/credential_atoms.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_credential/credential_back_face.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_credential/credential_back_mode.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_credential/credential_shirt.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts;
import 'credential_samples.dart';

/// Guarda o modo, como a página faz, e anota o que foi pedido.
class _Host extends StatefulWidget {
  const _Host({
    super.key,
    required this.credential,
    required this.answer,
    required this.initial,
  });

  final RegistrationCredential credential;
  final Future<bool> Function() answer;
  final CredentialBackMode initial;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late CredentialBackMode mode = widget.initial;
  final saved = <TournamentUniformSelection>[];
  final reasons = <String>[];
  final actions = <CredentialAction>[];
  int flips = 0;

  @override
  Widget build(BuildContext context) => CredentialBackFace(
    scene: CredentialScene.of(widget.credential, credentialNow),
    mode: mode,
    onMode: (next) => setState(() => mode = next),
    onFlip: () => flips++,
    onAction: actions.add,
    onSaveUniform: (selection) {
      saved.add(selection);
      return widget.answer();
    },
    onCancel: (reason) {
      reasons.add(reason);
      return widget.answer();
    },
    glare: const AlwaysStoppedAnimation(0),
  );
}

Future<_HostState> _pump(
  WidgetTester tester,
  RegistrationCredential credential, {
  CredentialBackMode mode = CredentialBackMode.summary,
  Future<bool> Function()? answer,
  Size size = const Size(358, 690),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final key = GlobalKey<_HostState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => AppTextScale(child: child!),
      home: Scaffold(
        body: Center(
          child: SizedBox.fromSize(
            size: size,
            child: _Host(
              key: key,
              credential: credential,
              answer: answer ?? () async => true,
              initial: mode,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is CredentialPressable && w.label == label);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(_button(label));
  await tester.pumpAndSettle();
  await tester.tap(_button(label));
  await tester.pumpAndSettle();
}

CredentialPerson _teammate(int i, {bool paid = true}) => CredentialPerson(
  uid: 'p$i',
  name: 'Pessoa$i Silva',
  initials: 'P$i',
  hasPaid: paid,
);

RegistrationCredential _team({bool isPaid = true}) => sampleCredential(
  size: 6,
  entryFee: 540,
  teamName: 'Maré Alta',
  isPaid: isPaid,
  isPartnerPending: true,
  people: [
    mari(paid: isPaid),
    for (var i = 0; i < 4; i++) _teammate(i, paid: isPaid),
  ],
);

final _unpaid = sampleCredential(
  isPaid: false,
  people: [mari(paid: false), bia(paid: false)],
);

void main() {
  setUpAll(loadSpotFonts);

  group('resumo', () {
    testWidgets('vira, abre os formulários e repassa as ações', (tester) async {
      final host = await _pump(tester, sampleCredential());

      await _tap(tester, 'Virar para a frente');
      await _tap(tester, 'Falar com o organizador');
      await _tap(tester, 'Trocar atleta da dupla');
      expect(host.flips, 1);
      expect(host.actions, [
        CredentialAction.contactOrganizer,
        CredentialAction.swapAthlete,
      ]);

      await _tap(tester, 'Cancelar a inscrição');
      expect(host.mode, CredentialBackMode.cancel);
      await _tap(tester, 'Fechar sem mudar');
      expect(host.mode, CredentialBackMode.summary);

      await _tap(tester, 'Trocar meu uniforme');
      expect(host.mode, CredentialBackMode.uniform);
      expect(host.flips, 1);
      expect(host.actions, hasLength(2));
    });

    testWidgets('o botão do recado pede a sua ação', (tester) async {
      final host = await _pump(
        tester,
        sampleCredential(
          swap: const CredentialSwap(
            inviteId: 'i1',
            inName: 'Carla Nunes',
            outName: 'Bia Martins',
          ),
        ),
      );

      await _tap(tester, 'Ver troca');

      expect(host.actions, [CredentialAction.followSwap]);
    });

    testWidgets('mostra todos os recados', (tester) async {
      await _pump(
        tester,
        sampleCredential(
          request: const CredentialRequest(isPending: true),
          history: const [CredentialPastSwap(inName: 'Bia', outName: 'Ana')],
        ),
      );

      expect(find.text('Cancelamento pedido'), findsOneWidget);
      expect(find.text('Bia entrou no lugar de Ana'), findsOneWidget);
    });

    testWidgets('lê os uniformes e as partes', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, sampleCredential());

      expect(find.bySemanticsLabel('Verso da credencial'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Uniforme de Mari, Camisa M e short P, número 10, nome MARI',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Você, R\$.90,00 pago$')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('uniforme pela metade ainda não foi escolhido', (tester) async {
      final half = CredentialPerson(
        uid: 'mari',
        name: 'Mari Costa',
        initials: 'MC',
        isMe: true,
        hasPaid: true,
        uniform: const TournamentUniformSelection(sizeTop: 'M'),
      );
      await _pump(tester, sampleCredential(people: [half, bia()]));

      expect(find.text('Sem uniforme'), findsOneWidget);
      expect(find.text('Escolher meu uniforme'), findsOneWidget);
      final shirt = tester.widget<CredentialShirt>(
        find.byType(CredentialShirt).first,
      );
      expect(shirt.isEmpty, isTrue);
    });

    testWidgets('lugar aberto tem a sua camisa vazia', (tester) async {
      await _pump(
        tester,
        sampleCredential(people: [mari()], isPartnerPending: true),
      );

      expect(find.text('Quem entrar escolhe'), findsOneWidget);
      expect(find.text('Lugar aberto'), findsNWidgets(2));
    });

    testWidgets('sem uniforme na categoria não há camisa', (tester) async {
      await _pump(
        tester,
        sampleCredential(hasUniform: false),
        size: const Size(358, 540),
      );

      expect(find.byType(CredentialShirt), findsNothing);
      expect(find.text('Trocar meu uniforme'), findsNothing);
      expect(find.text('Tudo pago'), findsOneWidget);
    });

    testWidgets('equipe de seis cabe em duas linhas', (tester) async {
      await _pump(tester, _team());

      expect(find.byType(CredentialShirt), findsOneWidget);
      final first = tester.getTopLeft(find.text('Você'));
      final third = tester.getTopLeft(find.text('Pessoa1'));
      final last = tester.getTopLeft(find.text('Lugar aberto'));
      expect(third.dy, first.dy);
      expect(last.dy, greaterThan(first.dy + 60));
    });
  });

  group('uniforme', () {
    const uniform = CredentialBackMode.uniform;

    testWidgets('edita, salva e volta ao resumo', (tester) async {
      final host = await _pump(tester, sampleCredential(), mode: uniform);

      await _tap(tester, 'Aumentar o número');
      await tester.enterText(find.byType(TextField).last, 'maricota');
      await _tap(tester, 'Camisa GG');
      await _tap(tester, 'Salvar uniforme');

      final saved = host.saved.single;
      expect(saved.jerseyNumber, 11);
      expect(saved.jerseyName, 'MARICOTA');
      expect(saved.sizeTop, 'GG');
      expect(saved.sizeShorts, 'P');
      expect(host.mode, CredentialBackMode.summary);
    });

    testWidgets('o número vai de 1 a 99 e dá a volta', (tester) async {
      await _pump(
        tester,
        sampleCredential(people: [mari(uniform: false), bia()]),
        mode: uniform,
      );
      String number() => tester
          .widget<TextField>(find.byType(TextField).first)
          .controller!
          .text;

      expect(number(), '');
      await _tap(tester, 'Aumentar o número');
      expect(number(), '1');
      await _tap(tester, 'Diminuir o número');
      expect(number(), '99');
      await _tap(tester, 'Aumentar o número');
      expect(number(), '1');
    });

    testWidgets('diz o que falta e não salva', (tester) async {
      final semantics = tester.ensureSemantics();
      final host = await _pump(tester, sampleCredential(), mode: uniform);

      await tester.enterText(find.byType(TextField).first, '0');
      await _tap(tester, 'Salvar uniforme');

      final error = find.text('Escolha um número de 1 a 99');
      expect(error, findsOneWidget);
      expect(tester.getSemantics(error), isSemantics(isLiveRegion: true));
      expect(host.saved, isEmpty);

      await tester.enterText(find.byType(TextField).first, '7');
      await tester.pumpAndSettle();
      expect(error, findsNothing);

      await tester.enterText(find.byType(TextField).last, ' ');
      await _tap(tester, 'Salvar uniforme');
      expect(find.text('Escreva o nome para a camisa'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('trava enquanto salva e guarda o digitado se falhar', (
      tester,
    ) async {
      final pending = Completer<bool>();
      final host = await _pump(
        tester,
        sampleCredential(),
        mode: uniform,
        answer: () => pending.future,
      );

      await tester.enterText(find.byType(TextField).first, '23');
      await _tap(tester, 'Salvar uniforme');
      expect(find.text('Salvando'), findsOneWidget);
      await tester.tap(_button('Salvando'), warnIfMissed: false);
      await tester.tap(_button('Fechar sem mudar'));
      expect(host.saved, hasLength(1));
      expect(host.mode, uniform);

      pending.complete(false);
      await tester.pumpAndSettle();
      expect(host.mode, uniform);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('Salvar uniforme'), findsOneWidget);
    });

    testWidgets('só pede o que a categoria pede', (tester) async {
      final base = sampleCredential();
      final credential = RegistrationCredential(
        registrationId: base.registrationId,
        tournamentId: base.tournamentId,
        tournamentName: base.tournamentName,
        categoryId: base.categoryId,
        categoryName: base.categoryName,
        size: 2,
        entryFee: 180,
        people: base.people,
        start: base.start,
        end: base.end,
        isPaid: true,
        uniformRules: const CredentialUniformRules(
          hasShorts: false,
          hasNumber: false,
          hasName: false,
          shirtSizes: ['P', 'M', 'Baby look P', 'Baby look M', 'Infantil 12'],
          shortsSizes: ['M'],
        ),
      );
      final host = await _pump(tester, credential, mode: uniform);

      expect(find.byType(TextField), findsNothing);
      expect(find.text('Short'), findsNothing);
      await _tap(tester, 'Camisa Baby look M');
      await _tap(tester, 'Salvar uniforme');
      expect(host.saved.single.toCallableMap(), {'sizeTop': 'Baby look M'});
    });
  });

  group('cancelar', () {
    const cancel = CredentialBackMode.cancel;

    testWidgets('o pedido só sai com motivo', (tester) async {
      final host = await _pump(tester, sampleCredential(), mode: cancel);

      expect(find.text(kCredentialRefundNotice), findsOneWidget);
      await _tap(tester, 'Escreva o motivo para enviar');
      await tester.enterText(find.byType(TextField), '   ');
      await _tap(tester, 'Escreva o motivo para enviar');
      expect(host.reasons, isEmpty);

      await tester.enterText(find.byType(TextField), ' Lesão no treino ');
      await tester.pump();
      await _tap(tester, 'Enviar pedido');
      expect(host.reasons, ['Lesão no treino']);
      expect(host.mode, CredentialBackMode.summary);
    });

    testWidgets('se falhar, o motivo continua escrito', (tester) async {
      final host = await _pump(
        tester,
        sampleCredential(),
        mode: cancel,
        answer: () async => false,
      );

      await tester.enterText(find.byType(TextField), 'Lesão');
      await tester.pump();
      await _tap(tester, 'Enviar pedido');

      expect(host.mode, cancel);
      expect(find.text('Lesão'), findsOneWidget);
      expect(find.text('Enviar pedido'), findsOneWidget);
    });

    testWidgets('sem pagamento sai na hora, ou fica', (tester) async {
      final pending = Completer<bool>();
      final host = await _pump(
        tester,
        _unpaid,
        mode: cancel,
        answer: () => pending.future,
      );

      expect(find.byType(TextField), findsNothing);
      await _tap(tester, 'Cancelar inscrição');
      expect(find.text('Saindo'), findsOneWidget);
      await _tap(tester, 'Manter');
      expect(host.mode, cancel);

      pending.complete(true);
      await tester.pumpAndSettle();
      expect(host.reasons, ['']);
      expect(host.mode, CredentialBackMode.summary);
    });

    testWidgets('manter volta ao resumo', (tester) async {
      final host = await _pump(tester, _unpaid, mode: cancel);

      await _tap(tester, 'Manter');

      expect(host.reasons, isEmpty);
      expect(host.mode, CredentialBackMode.summary);
    });
  });

  group('não estoura', () {
    final scenes = {
      'dupla': sampleCredential(
        request: CredentialRequest(isPending: false, answer: 'Não dá. ' * 30),
        history: const [CredentialPastSwap(inName: 'Bia', outName: 'Ana')],
      ),
      'equipe': _team(isPaid: false),
      'sem uniforme': sampleCredential(hasUniform: false, entryFee: 12345),
      'sem pagamento': _unpaid,
    };
    for (final MapEntry(key: name, value: credential) in scenes.entries) {
      for (final mode in CredentialBackMode.values) {
        for (final height in [250.0, 430.0]) {
          testWidgets('$name, ${mode.name}, $height, texto 1.3', (
            tester,
          ) async {
            await _pump(
              tester,
              credential,
              mode: mode,
              size: Size(358, height),
              textScale: 1.3,
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('as saídas ficam ao alcance rolando', (tester) async {
      final host = await _pump(
        tester,
        sampleCredential(),
        size: const Size(358, 430),
        textScale: 1.3,
      );

      await _tap(tester, 'Falar com o organizador');

      expect(host.actions, [CredentialAction.contactOrganizer]);
    });
  });
}
