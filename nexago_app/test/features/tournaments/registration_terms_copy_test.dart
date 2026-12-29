import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/registration_terms_copy.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

TournamentCategoryOffer categoria({int? teamSize}) => TournamentCategoryOffer(
  id: 'c1',
  name: 'Masc. Intermediário',
  entryFee: 220,
  teamSize: teamSize,
);

void main() {
  test('dupla obrigatória: não oferece seguir sem parceiro', () {
    final copy = registrationTermsCopy(
      category: categoria(),
      requireFormedPair: true,
      hasReceivedInvite: false,
    );

    expect(copy.eyebrow, 'DUPLA OBRIGATÓRIA');
    expect(copy.title, 'Este torneio só aceita inscrição com dupla');
    expect(copy.ctaLabel, 'Definir meu parceiro');
    expect(copy.allowsSolo, isFalse);
  });

  test('dupla com reserva solo: oferece guardar a vaga sozinho', () {
    final copy = registrationTermsCopy(
      category: categoria(),
      requireFormedPair: false,
      hasReceivedInvite: false,
    );

    expect(copy.allowsSolo, isTrue);
    expect(copy.ctaLabel, 'Escolher meu parceiro');
    expect(copy.secondaryLabel, 'Guardar minha vaga sem parceiro');
  });

  test('equipe trio+: fala em elenco, não em dupla', () {
    final copy = registrationTermsCopy(
      category: categoria(teamSize: 4),
      requireFormedPair: false,
      hasReceivedInvite: false,
    );

    expect(copy.title, 'Esta categoria é disputada em equipe de 4');
    expect(copy.ctaLabel, 'Montar meu elenco');
    expect(copy.allowsSolo, isFalse);
  });

  test('convite recebido: a tela vira o aceite', () {
    final copy = registrationTermsCopy(
      category: categoria(),
      requireFormedPair: true,
      hasReceivedInvite: true,
      inviterName: 'Bia Souza',
    );

    expect(copy.eyebrow, 'CONVITE RECEBIDO');
    expect(copy.title, 'Bia Souza quer jogar com você');
    expect(copy.ctaLabel, 'Aceitar convite');
  });

  test(
    'convite recebido de EQUIPE: fala em elenco, não em "jogar com você"',
    () {
      // `isTeamInvite` vem do CONVITE (`TournamentPartnerInvite.isTeamInvite`),
      // não da categoria — por isso `teamSize` aqui nem precisa estar
      // preenchido para o ramo de equipe disparar.
      final copy = registrationTermsCopy(
        category: categoria(teamSize: 4),
        requireFormedPair: true,
        hasReceivedInvite: true,
        inviterName: 'Bia Souza',
        isTeamInvite: true,
      );

      expect(copy.eyebrow, 'CONVITE RECEBIDO');
      expect(copy.title, 'Bia Souza te chamou para o elenco');
      expect(copy.ctaLabel, 'Aceitar convite');
      expect(copy.title, isNot(contains('jogar com você')));
    },
  );

  group('o que cada saída faz e quando se paga', () {
    RegistrationTermsCopy copyOf({
      int? teamSize,
      bool requireFormedPair = false,
      bool hasReceivedInvite = false,
      bool isTeamInvite = false,
    }) => registrationTermsCopy(
      category: categoria(teamSize: teamSize),
      requireFormedPair: requireFormedPair,
      hasReceivedInvite: hasReceivedInvite,
      inviterName: 'Bia Souza',
      isTeamInvite: isTeamInvite,
    );

    test('dupla: convida agora e paga depois do aceite', () {
      final copy = copyOf();

      expect(copy.ctaHint, 'Convide agora e pague após o aceite');
      expect(
        copy.guarantee,
        'Nada é cobrado enquanto a dupla não estiver formada',
      );
      expect(copy.guardsMoney, isTrue);
      // A decisão está nos dois botões: não sobra parágrafo.
      expect(copy.body, isNull);
    });

    test('dupla obrigatória: explica numa frase', () {
      final copy = copyOf(requireFormedPair: true);

      expect(copy.ctaHint, 'Convide agora e pague após o aceite');
      expect(
        copy.body,
        'O organizador não abre vaga individual nesta categoria.',
      );
      expect(copy.secondaryLabel, isNull);
    });

    test('equipe: elenco, nunca dupla nem os dois', () {
      final copy = copyOf(teamSize: 4);

      expect(copy.ctaHint, 'Convide agora e pague depois');
      expect(
        copy.guarantee,
        'Nada é cobrado enquanto o elenco não estiver completo',
      );
      final texts = [
        copy.eyebrow,
        copy.title,
        copy.body ?? '',
        copy.ctaLabel,
        copy.ctaHint,
        copy.guarantee,
      ].join(' ').toLowerCase();
      expect(texts, isNot(contains('dupla')));
      expect(texts, isNot(contains('os dois')));
      expect(texts, isNot(contains('parceiro')));
    });

    test('individual: o botão reserva a vaga e abre o pagamento', () {
      final copy = copyOf(teamSize: 1);

      expect(copy.ctaHint, 'Reserva a vaga e abre o pagamento');
      expect(
        copy.guarantee,
        'A vaga fica reservada assim que você se inscreve',
      );
      expect(copy.guardsMoney, isFalse);
    });

    test('convite: o botão abre o convite, não aceita sozinho', () {
      final pair = copyOf(hasReceivedInvite: true);
      final team = copyOf(hasReceivedInvite: true, isTeamInvite: true);

      expect(pair.ctaHint, 'Abre o convite para você responder');
      expect(team.ctaHint, 'Abre o convite para você responder');
      expect(pair.isInvite, isTrue);
      expect(
        team.guarantee,
        'Nada é cobrado enquanto o elenco não estiver completo',
      );
    });
  });

  test('guardar a vaga diz até quando dá para convidar', () {
    expect(
      registrationTermsSoloHint('qua, 13 jan · 23h59'),
      'Convide depois, até qua, 13 jan · 23h59',
    );
    expect(
      registrationTermsSoloHint(null),
      'Convide depois, com as inscrições abertas',
    );
  });

  test('a regra do nível não diz que cabe quem ainda não cabe', () {
    expect(
      registrationTermsLevelRule('Dupla Masculina', fitsCategory: true),
      'Nível compatível com Dupla Masculina',
    );
    expect(
      registrationTermsLevelRule('Dupla Masculina', fitsCategory: false),
      'O nível precisa caber na categoria Dupla Masculina',
    );
  });
}
