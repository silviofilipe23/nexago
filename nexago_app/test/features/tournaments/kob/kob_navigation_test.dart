import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_tabs_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';

void main() {
  group('visão da categoria', () {
    test('troca Grupos e Chave por Tabela e Fases', () {
      final views = visibleCategoryViews(
        hasMatches: true,
        hasGroups: false,
        isKingOfBeach: true,
      );

      expect(views, [
        TournamentCategoryView.tabela,
        TournamentCategoryView.partidas,
        TournamentCategoryView.fases,
      ]);
    });

    test('antes do sorteio só há Fases', () {
      final views = visibleCategoryViews(
        hasMatches: false,
        hasGroups: false,
        isKingOfBeach: true,
      );

      expect(views, [TournamentCategoryView.fases]);
    });

    test('abre na Tabela enquanto a pontuação muda', () {
      final view = defaultCategoryView(const [
        TournamentCategoryView.tabela,
        TournamentCategoryView.partidas,
        TournamentCategoryView.fases,
      ]);

      expect(view, TournamentCategoryView.tabela);
    });

    test('abre em Fases quando a final já tem elenco', () {
      final view = defaultCategoryView(
        const [
          TournamentCategoryView.tabela,
          TournamentCategoryView.partidas,
          TournamentCategoryView.fases,
        ],
        isKobFinalSet: true,
      );

      expect(view, TournamentCategoryView.fases);
    });

    test('os outros formatos não ganham a aba', () {
      final views = visibleCategoryViews(hasMatches: true, hasGroups: true);

      expect(views, isNot(contains(TournamentCategoryView.tabela)));
      expect(views, isNot(contains(TournamentCategoryView.fases)));
    });
  });

  group('Modo Focus', () {
    test('mostra Fases no lugar de Grupo e Chave', () {
      final sections = visibleFocusSections(
        isDoubleElimination: false,
        isKingOfBeach: true,
      );

      expect(sections, [
        FocusSection.agora,
        FocusSection.fases,
        FocusSection.arena,
        FocusSection.palpites,
      ]);
    });

    test('os outros formatos não ganham a seção', () {
      for (final isDouble in [true, false]) {
        expect(
          visibleFocusSections(isDoubleElimination: isDouble),
          isNot(contains(FocusSection.fases)),
        );
      }
    });

    test('o link direto da seção resolve', () {
      expect(focusSectionFromSlug('fases'), FocusSection.fases);
    });
  });
}
