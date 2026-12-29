import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/registration_consent.dart';

/// Regras puras da tela de consentimento da inscrição.
void main() {
  group('o que falta autorizar', () {
    test('sem nenhum aceite faltam os dois', () {
      final missing = missingConsents(const {});
      expect(missing, ConsentTerm.values);
      expect(consentPrompt(missing), (
        title: 'Faltam 2 autorizações',
        subtitle: 'Uso dos meus dados e da minha imagem',
      ));
    });

    test('com um dado, diz qual falta', () {
      expect(consentPrompt(missingConsents(const {ConsentTerm.data})), (
        title: 'Falta 1 autorização',
        subtitle: 'Uso da minha imagem',
      ));
      expect(consentPrompt(missingConsents(const {ConsentTerm.image})), (
        title: 'Falta 1 autorização',
        subtitle: 'Uso dos meus dados',
      ));
    });

    test('depois de um toque na doca, explica por que não segue', () {
      expect(
        consentPrompt(missingConsents(const {}), calling: true).subtitle,
        'Sem elas, a inscrição não segue',
      );
      expect(
        consentPrompt(
          missingConsents(const {ConsentTerm.data}),
          calling: true,
        ).subtitle,
        'Necessária para seguir',
      );
    });

    test('com os dois não falta nada', () {
      expect(missingConsents(ConsentTerm.values.toSet()), isEmpty);
    });
  });

  group('opt-in de marketing', () {
    test('sem leitura fica desligado e não tem o que gravar', () {
      const choice = MarketingOptInChoice();
      expect(choice.value, isFalse);
      expect(choice.pendingWrite, isNull);
    });

    test('abre com o valor salvo e não regrava o que não mudou', () {
      const choice = MarketingOptInChoice(saved: true);
      expect(choice.value, isTrue);
      expect(choice.pendingWrite, isNull);
    });

    test('grava só o que difere do salvo', () {
      const saved = MarketingOptInChoice(saved: true);
      expect(saved.toggled().pendingWrite, isFalse);
      expect(saved.toggled().toggled().pendingWrite, isNull);
    });

    test('valor que chega depois não desfaz o toque', () {
      final chosen = const MarketingOptInChoice().toggled().chosen;
      expect(MarketingOptInChoice(chosen: chosen).pendingWrite, isTrue);
      final late = MarketingOptInChoice(saved: false, chosen: chosen);
      expect(late.value, isTrue);
      expect(late.pendingWrite, isTrue);
      expect(
        MarketingOptInChoice(saved: true, chosen: chosen).pendingWrite,
        isNull,
      );
    });
  });

  group('o que o organizador recebe', () {
    AthleteProfile perfil({
      String name = 'Beatriz Martins',
      String? nickname = 'Bia',
      String? phone = '+5548999990142',
      String level = 'Iniciante 1',
      Map<String, String> levels = const {'VOLEI_PRAIA': 'intermediario_1'},
    }) => AthleteProfile(
      id: 'a1',
      name: name,
      nickname: nickname,
      phoneNumber: phone,
      sport: '',
      level: level,
      city: '',
      levelsBySportFirestore: levels,
    );

    test('apelido, telefone mascarado e nível no esporte do torneio', () {
      final shared = OrganizerSharedData.of(
        perfil(),
        tournamentSport: 'beachVolleyball',
      );
      expect(shared.displayName, 'Bia');
      expect(shared.names, 'Bia · Beatriz Martins');
      expect(shared.maskedPhone, '(48) •••••-0142');
      expect(shared.phone, '(48) 99999-0142');
      expect(shared.level, 'Intermediário 1');
    });

    test('sem apelido o nome completo não se repete', () {
      final shared = OrganizerSharedData.of(perfil(nickname: null));
      expect(shared.displayName, 'Beatriz Martins');
      expect(shared.names, 'Beatriz Martins');
    });

    test('perfil incompleto ou ausente não inventa valor', () {
      final empty = OrganizerSharedData.of(
        perfil(name: '', nickname: null, phone: '4899', level: '', levels: {}),
        tournamentSport: 'beachVolleyball',
      );
      for (final shared in [empty, OrganizerSharedData.of(null)]) {
        expect(shared.displayName, isNull);
        expect(shared.names, isNull);
        expect(shared.maskedPhone, isNull);
        expect(shared.phone, isNull);
        expect(shared.level, isNull);
      }
    });
  });

  test('marketingOptIn é lido do perfil; ausente é desligado', () {
    expect(
      AthleteProfile.fromMap('a1', {'marketingOptIn': true}).marketingOptIn,
      isTrue,
    );
    final absent = AthleteProfile.fromMap('a1', const {});
    expect(absent.marketingOptIn, isFalse);
    expect(absent.copyWith(name: 'X').marketingOptIn, isFalse);
    // Quem grava é só `saveMarketingOptIn`: salvar o perfil inteiro não pode
    // devolver um valor velho.
    expect(
      AthleteProfile.fromMap('a1', {
        'marketingOptIn': true,
      }).copyWith(name: 'X').marketingOptIn,
      isTrue,
    );
    expect(absent.toFirestore().containsKey('marketingOptIn'), isFalse);
  });
}
