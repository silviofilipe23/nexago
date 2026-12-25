import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';

/// Apoio comum dos testes da seção Ranking dos palpites: fontes reais, casca
/// com o tamanho do aparelho e pessoas de exemplo (nomes fictícios).

/// Chamar em `setUpAll`: dentro do `testWidgets` o aviso de fonte nova deixa
/// um callback de quadro pendente e derruba o teste.
Future<void> loadRankingFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono')
    ..addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
    );
  await Future.wait([sora.load(), mono.load()]);
}

/// iPhone de 390 × 844 com as áreas seguras de um aparelho com Dynamic Island.
const Size kRankingPhone = Size(390, 844);
const EdgeInsets kRankingPhoneInsets = EdgeInsets.only(top: 59, bottom: 34);

/// Monta [child] no tema escuro, num aparelho de [size].
Future<void> pumpRanking(
  WidgetTester tester,
  Widget child, {
  Size size = kRankingPhone,
  EdgeInsets insets = EdgeInsets.zero,
  bool disableAnimations = false,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: insets,
          viewPadding: insets,
          disableAnimations: disableAnimations,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    ),
  );
}

/// Uma pessoa a partir do nome: id, primeiro nome e iniciais saem dele.
PredictionRankingPerson rankingPerson(String name, {String? userId}) {
  final words = name.trim().split(RegExp(r'\s+'));
  final initials = words.length == 1
      ? words.first[0]
      : '${words.first[0]}${words.last[0]}';
  return PredictionRankingPerson(
    userId: userId ?? name.toLowerCase().replaceAll(' ', '-'),
    name: name,
    firstName: words.first,
    initials: initials.toUpperCase(),
  );
}
