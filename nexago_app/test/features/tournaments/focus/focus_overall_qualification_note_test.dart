import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/overall_qualifiers_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_grupo_section.dart';

/// Linha de situação da dupla na seção Grupo do Focus, no modo "melhores
/// campanhas": nunca afirma classificada/eliminada pela colocação no grupo.
void main() {
  Future<void> pump(WidgetTester tester, OverallQualification status) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusOverallQualificationNote(
            status: status,
            overallQualifiers: 8,
          ),
        ),
      ),
    );
  }

  testWidgets('em aberto: diz de onde a vaga sai', (tester) async {
    await pump(tester, OverallQualification.open);

    expect(
      find.text('A vaga sai da classificação geral entre os grupos.'),
      findsOneWidget,
    );
  });

  testWidgets('já no mata-mata: avançou', (tester) async {
    await pump(tester, OverallQualification.qualified);

    expect(find.text('Você avançou para o mata-mata.'), findsOneWidget);
  });

  testWidgets('chave fechada sem a dupla: quantas passavam', (tester) async {
    await pump(tester, OverallQualification.eliminated);

    expect(
      find.text('Passavam as 8 melhores campanhas entre todos os grupos.'),
      findsOneWidget,
    );
  });
}
