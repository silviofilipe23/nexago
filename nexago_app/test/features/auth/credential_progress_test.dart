import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/auth/domain/credential_identity.dart';
import 'package:nexago_app/features/auth/domain/credential_progress.dart';
import 'package:nexago_app/features/auth/domain/post_login_step.dart';

AthleteProfile _profile({
  String name = 'Bia Martins',
  String? nickname = 'Bia',
  String level = 'Intermediário 1',
  bool completed = true,
}) =>
    AthleteProfile(
      id: 'u1',
      name: name,
      nickname: nickname,
      city: '',
      level: level,
      sport: '',
      onboardingCompleted: completed,
    );

List<CredentialPunch> _punches(CredentialProgress progress) => [
      for (final step in PostLoginStep.values) progress.punchOf(step),
    ];

const _account = CredentialIdentity(accountName: 'Bia Martins');

void main() {
  const start = CredentialProgress();
  final one = start.finish(PostLoginStep.account, 300);
  final two = one.finish(PostLoginStep.access, 800);
  final three = two.finish(PostLoginStep.profile, 1300);

  group('picotes', () {
    test('cada passo feito corta o seu e passa a vez ao seguinte', () {
      const pending = CredentialPunch.pending;
      const active = CredentialPunch.active;
      const done = CredentialPunch.done;

      expect(_punches(start), [active, pending, pending]);
      expect(_punches(one), [done, active, pending]);
      expect(_punches(two), [done, done, active]);
      expect(_punches(three), [done, done, done]);
      expect(three.isComplete, isTrue);
      expect(two.isComplete, isFalse);
    });

    test('a falha marca só o passo em que parou', () {
      const missed = CredentialPunch.missed;

      expect(_punches(start.fail(500)).first, missed);
      expect(_punches(one.fail(900)), [
        CredentialPunch.done,
        missed,
        CredentialPunch.pending,
      ]);
      expect(_punches(two.fail(900)).last, missed);
    });

    test('um passo refeito mantém o corte do primeiro', () {
      expect(one.finish(PostLoginStep.account, 9000).accountDoneAt, 300);
    });

    test('tentar de novo tira a falha e a demora e guarda os cortes', () {
      final again = one.slowDown(5000).fail(6000).resume(7000);

      expect(again.hasFailed, isFalse);
      expect(again.isSlow, isFalse);
      expect(again.resumedAt, 7000);
      expect(again.punchOf(PostLoginStep.account), CredentialPunch.done);
      expect(again.current, PostLoginStep.access);
    });

    test('depois da falha não há mais "está demorando"', () {
      expect(one.fail(900).slowDown(5000).isSlow, isFalse);
    });
  });

  group('linha de estado', () {
    CredentialLine line(CredentialProgress p, CredentialIdentity i) =>
        credentialLineOf(p, i);

    test('diz o passo em curso, e o papel só depois de conferido', () {
      final athlete = _account.withRole(AppMobileRole.athlete);

      expect(line(start, _account).text, 'Conectando');
      expect(line(one, _account).text, 'Conferindo seu acesso');
      // Papel conhecido de uma sessão anterior ainda não foi conferido.
      expect(line(one, athlete).text, 'Conferindo seu acesso');
      expect(line(two, athlete), (
        text: 'Atleta',
        tone: CredentialLineTone.fact,
      ));
      expect(line(two, _account).text, 'Carregando seu perfil');
    });

    test('com os três passos feitos mostra papel e nível', () {
      final athlete = _account.withRole(AppMobileRole.athlete);

      expect(
        line(three, athlete.withProfile(_profile())).text,
        'Atleta · Intermediário 1',
      );
      expect(
          line(three, athlete.withProfile(_profile(level: ''))).text, 'Atleta');
      expect(
        line(
          three,
          _account.withRole(AppMobileRole.organizer).withProfile(null),
        ).text,
        'Organizador de torneio',
      );
    });

    test('sem papel definido não inventa um', () {
      expect(line(three, _account.withProfile(null)).text, 'Tudo pronto');
    });

    test('atleta sem cadastro completo é avisado', () {
      final athlete = _account.withRole(AppMobileRole.athlete);

      expect(
        line(three, athlete.withProfile(null)).text,
        'Falta só o seu cadastro',
      );
      expect(
        line(three, athlete.withProfile(_profile(completed: false))).text,
        'Falta só o seu cadastro',
      );
    });

    test('a falha diz o que ficou faltando', () {
      const missed = CredentialLineTone.missed;

      expect(line(start.fail(1), _account), (
        text: 'Conta não conferida',
        tone: missed,
      ));
      expect(line(one.fail(1), _account).text, 'Acesso não conferido');
      expect(line(two.fail(1), _account).text, 'Perfil não carregado');
      expect(line(three.fail(1), _account).text, 'Abertura não concluída');
    });
  });

  group('identidade', () {
    test('sem nome na conta convida, sem inventar', () {
      for (final name in [null, '', '   ']) {
        final identity = CredentialIdentity(accountName: name);
        expect(identity.hasName, isFalse);
        expect(identity.nameLines, ['Sua', 'credencial', 'começa aqui']);
        expect(identity.initials, isNull);
      }
    });

    test('nome comprido fica com o primeiro e o último', () {
      const identity = CredentialIdentity(
        accountName: '  Maximiliano José de  Albuquerque Vasconcellos ',
      );
      expect(identity.nameLines, ['Maximiliano', 'Vasconcellos']);
    });

    test('nome de uma palavra só ocupa uma linha', () {
      expect(const CredentialIdentity(accountName: 'Bia').nameLines, ['Bia']);
    });

    test('iniciais, apelido e nível só chegam com o perfil', () {
      final before = const CredentialIdentity(
        accountName: 'Beatriz Martins',
      ).withRole(AppMobileRole.athlete);
      expect(before.initials, isNull);
      expect(before.level, isNull);
      expect(before.nameLines, ['Beatriz', 'Martins']);

      final after = before.withProfile(_profile(name: 'Beatriz Martins'));
      expect(after.initials, 'BI');
      expect(after.level, 'Intermediário 1');
      expect(after.nameLines, ['Bia', 'Martins']);
    });

    test('nível de atleta não aparece em outro papel', () {
      final arena =
          _account.withRole(AppMobileRole.arena).withProfile(_profile());
      expect(arena.level, isNull);
      expect(arena.needsSignup, isFalse);
    });

    test('conta sem nome usa o do perfil quando ele chega', () {
      final identity = const CredentialIdentity().withProfile(_profile());
      expect(identity.nameLines, ['Bia', 'Martins']);
    });
  });
}
