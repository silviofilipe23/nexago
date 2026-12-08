import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_labels.dart';

import '../support/raffle_fixtures.dart';

String _label(Map<String, Object?> map) =>
    raffleRequirementLabel(RaffleRequirement.fromMap(map)!);

void main() {
  group('raffleRequirementLabel (tabela do contrato)', () {
    test('automáticos', () {
      expect(
        _label(requirementMap('a', 'profile_complete')),
        'Ter cadastro completo no nexaGO',
      );
      expect(
        _label(requirementMap('a', 'phone_verified')),
        'Ter o telefone verificado',
      );
      expect(
        _label(requirementMap('a', 'sport', sports: ['beachTennis'])),
        'Jogar Beach tennis',
      );
      expect(
        _label(
          requirementMap(
            'a',
            'sport',
            sports: ['beachTennis', 'beachVolleyball', 'footvolley'],
          ),
        ),
        'Jogar Beach tennis, Vôlei de praia ou Futevôlei',
      );
      expect(
        _label(requirementMap('a', 'location', state: 'GO', city: 'Goiânia')),
        'Morar em Goiânia/GO',
      );
      expect(
        _label(requirementMap('a', 'location', state: 'GO')),
        'Morar no GO',
      );
      expect(
        _label(requirementMap('a', 'min_tournaments', min: 1)),
        'Ter jogado 1 torneio pelo nexaGO',
      );
      expect(
        _label(requirementMap('a', 'min_tournaments', min: 3)),
        'Ter jogado 3 torneios pelo nexaGO',
      );
      expect(
        _label(requirementMap('a', 'min_bookings', min: 1)),
        'Ter feito 1 reserva de quadra pelo nexaGO',
      );
      expect(
        _label(requirementMap('a', 'min_bookings', min: 5)),
        'Ter feito 5 reservas de quadra pelo nexaGO',
      );
      expect(
        _label(
          requirementMap('a', 'account_before', before: DateTime(2026, 12, 1)),
        ),
        'Ter conta no nexaGO criada até 01/12/2026',
      );
      expect(
        _label(requirementMap('a', 'gender', gender: 'M')),
        'Ser do gênero masculino no cadastro',
      );
      expect(
        _label(requirementMap('a', 'gender', gender: 'F')),
        'Ser do gênero feminino no cadastro',
      );
    });

    test('declarados', () {
      expect(
        _label(requirementMap('d', 'follow', handle: '@dropshotbrasil')),
        'Seguir @dropshotbrasil',
      );
      expect(
        _label(requirementMap('d', 'post_tag', handle: '@nexago.app')),
        'Postar e marcar @nexago.app',
      );
      expect(
        _label(
          requirementMap('d', 'comment', url: 'https://instagram.com/p/abc'),
        ),
        'Comentar no post (https://instagram.com/p/abc)',
      );
      expect(
        _label(requirementMap('d', 'custom', text: 'Usar a camisa do evento')),
        'Usar a camisa do evento',
      );
    });

    test('observação só fora de custom', () {
      final follow = RaffleRequirement.fromMap(
        requirementMap('d', 'follow', handle: '@x', text: 'Perfil oficial'),
      )!;
      final custom = RaffleRequirement.fromMap(
        requirementMap('d', 'custom', text: 'Fazer X'),
      )!;
      expect(raffleRequirementNote(follow), 'Perfil oficial');
      expect(raffleRequirementNote(custom), isNull);
    });
  });

  test('número da sorte com 4 dígitos', () {
    expect(formatRaffleLuckyNumber(7), '0007');
    expect(formatRaffleLuckyNumber(427), '0427');
    expect(formatRaffleLuckyNumber(12345), '12345');
  });

  test('resumo: prêmios pela quantidade, prazo e sorteio', () {
    expect(
      raffleSummaryLabel(raffleOf()),
      '3 prêmios · até 20/12 · sorteio 21/12',
    );
  });

  test('contagem regressiva', () {
    final closesAt = DateTime(2026, 12, 20, 12);
    expect(
      raffleCountdownLabel(closesAt, DateTime(2026, 12, 17, 11)),
      'Encerra em 3 dias',
    );
    expect(
      raffleCountdownLabel(closesAt, DateTime(2026, 12, 20, 7)),
      'Encerra em 5 h',
    );
    expect(
      raffleCountdownLabel(closesAt, DateTime(2026, 12, 20, 11, 48)),
      'Encerra em 12 min',
    );
    expect(raffleCountdownLabel(closesAt, DateTime(2026, 12, 20, 13)), isNull);
  });

  test('chances e teto da indicação', () {
    final raffle = raffleOf();
    expect(
      raffleTicketsExplanation(entryOf(tickets: 3)),
      '1 por participar + 2 de amigos que entraram pelo seu link.',
    );
    expect(raffleTicketsExplanation(entryOf(tickets: 1)), '1 por participar.');
    expect(
      raffleBonusLeftLabel(raffle, entryOf(tickets: 3)),
      'Ainda dá para ganhar mais 8.',
    );
    expect(
      raffleBonusLeftLabel(raffle, entryOf(tickets: 11)),
      'Você chegou ao máximo de chances extras.',
    );
    expect(raffleBonusLeftLabel(raffleOf(referral: false), entryOf()), isNull);
  });

  test('data e hora do sorteio', () {
    expect(raffleDateTimeLabel(DateTime(2026, 12, 21, 20)), '21/12, às 20h');
    expect(
      raffleDateTimeLabel(DateTime(2026, 12, 21, 20, 30)),
      '21/12, às 20h30',
    );
  });
}
