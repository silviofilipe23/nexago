import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';

const safeTop = 59.0;
const safeBottom = 34.0;

/// Tela de [width] × [height] com as áreas seguras de um iPhone.
void useScreen(
  WidgetTester tester, {
  double width = 390,
  double height = 844,
  double top = safeTop,
  double bottom = safeBottom,
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  final insets = FakeViewPadding(top: top, bottom: bottom);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// O app em volta: tema, escala de texto de 90% e "reduzir movimento".
Widget scoreboardApp(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: AppTextScale(child: child ?? const SizedBox.shrink()),
  ),
  home: Scaffold(body: child),
);

/// Sora e JetBrains Mono reais: a fonte de teste é bem mais larga e acusaria
/// estouro que não existe no aparelho. Chamar no `setUpAll`.
Future<void> loadScoreboardFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  await Future.wait([sora.load(), mono.load()]);
}

/// Deixa passar tempo sem `pumpAndSettle`: o ponto ao vivo pulsa para sempre.
Future<void> settleFor(WidgetTester tester, [int milliseconds = 1200]) async {
  for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
