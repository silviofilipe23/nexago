import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/deep_link/app_deep_link_logic.dart';
import 'package:nexago_app/features/year_recap/data/year_recap_repository.dart';
import 'package:nexago_app/features/year_recap/domain/year_recap.dart';
import 'package:nexago_app/features/year_recap/domain/year_recap_slides.dart';

import 'year_recap_fixtures.dart';

void main() {
  group('YearRecapBundle.fromResponse', () {
    test('lê todas as seções de um ano cheio', () {
      final bundle = bundleOf(fullRecapResponse());
      final recap = bundle.recap;

      expect(recap.year, 2026);
      expect(recap.tier, YearRecapTier.full);
      expect(recap.time.hours, 186);
      expect(recap.time.hoursByMonth, hasLength(12));
      expect(recap.arena?.topWeekday, 3);
      expect(recap.tournaments?.highlights, hasLength(3));
      expect(recap.tournaments?.highlights.last.placement, isNull);
      expect(recap.matches?.tightestSet?.mine, 22);
      expect(recap.rival?.results, [true, false, true, true, false, true]);
      expect(recap.evolution?.delta, 175);
      expect(recap.style.code, YearRecapStyleCode.ratoDeQuadra);
      expect(bundle.me.name, 'Marina Duarte');
      expect(bundle.personOf('bia').name, 'Bia Rocha');
    });

    test('seção nula continua nula e listas curtas são completadas', () {
      final recap = bundleOf(lightRecapResponse()).recap;

      expect(recap.arena, isNull);
      expect(recap.matches, isNull);
      expect(recap.time.hoursByMonth, hasLength(12));
      expect(recap.time.hoursByMonth[2], 4);
    });

    test('resposta vazia ou torta não quebra', () {
      final bundle = YearRecapBundle.fromResponse(
        const {'recap': 'x', 'people': 3},
        uid: kRecapUid,
      );

      expect(bundle.recap.tier, YearRecapTier.empty);
      expect(bundle.me.name, 'Atleta');
      expect(bundle.personOf('ninguem').name, 'Atleta');
    });

    test('estilo desconhecido cai no padrão', () {
      expect(
        YearRecapStyleCode.fromCode('novo_estilo'),
        YearRecapStyleCode.almaDaResenha,
      );
    });
  });

  group('yearRecapSlides', () {
    test('ano cheio mostra as dez telas na ordem', () {
      expect(
        yearRecapSlides(bundleOf(fullRecapResponse()).recap),
        YearRecapSlide.values,
      );
    });

    test('quem só reservou vê a versão curta', () {
      expect(yearRecapSlides(bundleOf(lightRecapResponse()).recap), [
        YearRecapSlide.opening,
        YearRecapSlide.time,
        YearRecapSlide.style,
        YearRecapSlide.summary,
      ]);
    });

    test('ano sem atividade não tem tela', () {
      expect(yearRecapSlides(bundleOf(emptyRecapResponse()).recap), isEmpty);
    });
  });

  group('textos', () {
    test('número ganha ponto de milhar e sinal', () {
      expect(yearRecapNumber(1942), '1.942');
      expect(yearRecapNumber(86), '86');
      expect(yearRecapNumber(1234567), '1.234.567');
      expect(yearRecapSigned(175), '+175');
      expect(yearRecapSigned(-20), '-20');
      expect(yearRecapSigned(0), '0');
    });

    test('contagem concorda no singular e no plural', () {
      expect(yearRecapCount(1, 'torneio', 'torneios'), '1 torneio');
      expect(yearRecapCount(9, 'torneio', 'torneios'), '9 torneios');
    });

    test('todo estilo tem título, etiqueta e descrição', () {
      final recap = bundleOf(fullRecapResponse()).recap;
      for (final code in YearRecapStyleCode.values) {
        expect(yearRecapStyleTitle(code), contains('\n'));
        expect(yearRecapStyleTag(code), isNot(contains('.')));
      }
      expect(
          yearRecapStyleTag(YearRecapStyleCode.ratoDeQuadra), 'RATO DE QUADRA');
      expect(yearRecapStyleBlurb(recap), contains('94 dias de jogo'));
    });

    test('rótulo do esporte vem do catálogo; código desconhecido fica vazio',
        () {
      expect(yearRecapSportLabel('VOLEI_PRAIA'), isNotEmpty);
      expect(yearRecapSportLabel('XADREZ'), '');
    });
  });

  group('campanha e deep link', () {
    test('ano ativo só com a flag ligada e o ano preenchido', () {
      expect(yearRecapActiveYear({'enabled': true, 'year': 2026}), 2026);
      expect(yearRecapActiveYear({'enabled': false, 'year': 2026}), isNull);
      expect(yearRecapActiveYear({'enabled': true}), isNull);
      expect(yearRecapActiveYear(null), isNull);
    });

    test('nexago://retrospectiva/2026 abre a retrospectiva do ano', () {
      expect(
        resolveAppDeepLinkPath(Uri.parse('nexago://retrospectiva/2026')),
        '/athlete/retrospectiva/2026',
      );
      expect(
        resolveAppDeepLinkPath(Uri.parse('nexago://retrospectiva')),
        isNull,
      );
      expect(
        resolveAppDeepLinkPath(Uri.parse('nexago://retrospectiva/abc')),
        isNull,
      );
    });
  });
}
