import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/partner_invite_seat/partner_invite_copy.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/partner_invite_seat/partner_invite_uniform_step.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'partner_invite_page_test_support.dart';
import 'partner_invite_test_support.dart';

const _levelTitle = 'Confirme seu nível';
const _levelYes = 'Confirmar e continuar';
const _levelNo = 'Ajustar nível';
const _formed = 'Sua dupla está formada';

void main() {
  setUpAll(loadSpotFonts);

  Future<void> confirmLevel(WidgetTester tester) async {
    await tester.tap(find.text(_levelYes));
    await settleSpot(tester);
  }

  /// Do convite até a chamada: termo, marca, confirmação e nível.
  Future<void> accept(WidgetTester tester) async {
    await tapInvite(tester, invitePrimary);
    await tapInvite(tester, inviteTermCheck);
    await tapInvite(tester, inviteConfirm);
    await confirmLevel(tester);
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settleSpot(tester);
  }

  Future<void> dragDisc(WidgetTester tester, double dy) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(inviteDisc)),
    );
    await finger.moveBy(const Offset(0, -30));
    await finger.moveBy(Offset(0, dy + 30));
    await settleSpot(tester);
    await finger.up();
    await settleSpot(tester);
  }

  group('convite aberto', () {
    testWidgets('diz quem chamou, onde, quanto e até quando', (tester) async {
      await pumpInvite(tester, invite: sampleInvite());

      expect(find.text('Bia chamou você'), findsOneWidget);
      expect(find.text('Vence em 42 horas'), findsOneWidget);
      expect(find.text('16–17 Jan'), findsOneWidget);
      expect(find.text('Feminino Intermediário'), findsOneWidget);
      expect(find.textContaining('90,00'), findsOneWidget);
      expect(find.textContaining('30 min para pagar'), findsOneWidget);
      expect(find.text('Aceitar e formar dupla'), findsOneWidget);
    });

    testWidgets('o botão e o toque no disco abrem o termo', (tester) async {
      for (final key in [invitePrimary, inviteDisc]) {
        await pumpInvite(tester, invite: sampleInvite());
        await tapInvite(tester, key);
        expect(find.byKey(inviteTermCheck), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('arrastar o disco até o lugar abre o termo', (tester) async {
      await pumpInvite(tester, invite: sampleInvite());

      await dragDisc(tester, -230);

      expect(find.byKey(inviteTermCheck), findsOneWidget);
    });

    testWidgets('soltar no meio do caminho devolve o disco', (tester) async {
      await pumpInvite(tester, invite: sampleInvite());
      final before = tester.getCenter(find.byKey(inviteDisc));

      await dragDisc(tester, -90);

      expect(find.byKey(inviteTermCheck), findsNothing);
      expect(tester.getCenter(find.byKey(inviteDisc)), before);
    });

    testWidgets('em tela baixa o disco arrasta e o resto rola', (tester) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        size: const Size(360, 640),
        safeArea: EdgeInsets.zero,
      );
      final date = find.text('16–17 Jan');
      final before = tester.getCenter(date);

      await dragDisc(tester, -60);
      expect(tester.getCenter(date), before);

      await tester.drag(date, const Offset(0, -80));
      await settleSpot(tester);
      expect(tester.getCenter(date).dy, lessThan(before.dy));
    });

    testWidgets('o disco tem nome e toque para o leitor de tela', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpInvite(tester, invite: sampleInvite());

      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'Seu disco. Tocar ou arrastar até o lugar para aceitar',
          ),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('quem convidou abre o perfil', (tester) async {
      await pumpInvite(tester, invite: sampleInvite());
      await tapInvite(tester, const Key('partner-invite-inviter'));
      expect(find.text('rota: perfil {userId: bia}'), findsOneWidget);
    });

    testWidgets('o torneio abre pelo nome e pela capa', (tester) async {
      for (final key in ['partner-invite-tournament', 'spot-cover']) {
        await pumpInvite(tester, invite: sampleInvite());
        await tapInvite(tester, Key(key));
        expect(find.textContaining('rota: torneio'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('voltar sai; aberto por link, vai para o Competir', (
      tester,
    ) async {
      await pumpInvite(tester, invite: sampleInvite());
      await tester.tap(
        find.bySemanticsLabel('Voltar. O convite continua valendo'),
      );
      await settleSpot(tester);
      expect(find.text('rota: origem'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await pumpInvite(tester, invite: sampleInvite(), isFirstRoute: true);
      await tester.tap(
        find.bySemanticsLabel('Voltar. O convite continua valendo'),
      );
      await settleSpot(tester);
      expect(find.text('rota: competir'), findsOneWidget);
    });
  });

  group('termo e nível', () {
    testWidgets('sem marcar não segue, e diz onde marcar', (tester) async {
      final server = FakeInviteServer();
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await tapInvite(tester, invitePrimary);

      await tapInvite(tester, inviteConfirm);

      expect(find.textContaining('Marque aqui para seguir.'), findsOneWidget);
      expect(find.text(_levelTitle), findsNothing);
      expect(server.accepted, isEmpty);
    });

    testWidgets('o botão e o voltar do sistema levam ao convite', (
      tester,
    ) async {
      await pumpInvite(tester, invite: sampleInvite());
      await tapInvite(tester, invitePrimary);
      await tapInvite(tester, inviteTermBack);
      expect(find.byKey(inviteTermCheck), findsNothing);

      await tapInvite(tester, invitePrimary);
      await systemBack(tester);
      expect(find.byKey(inviteTermCheck), findsNothing);
      expect(find.text('Bia chamou você'), findsOneWidget);
    });

    testWidgets('recusar o nível fica no termo e não aceita', (tester) async {
      final server = FakeInviteServer();
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await tapInvite(tester, invitePrimary);
      await tapInvite(tester, inviteTermCheck);
      await tapInvite(tester, inviteConfirm);
      expect(find.text(_levelTitle), findsOneWidget);

      await tester.tap(find.text(_levelNo));
      await settleSpot(tester);

      expect(find.textContaining('rota: níveis'), findsOneWidget);
      expect(server.accepted, isEmpty);
    });
  });

  group('aceite', () {
    testWidgets('chama o servidor uma vez e mostra a dupla formada', (
      tester,
    ) async {
      final server = FakeInviteServer();
      await pumpInvite(tester, invite: sampleInvite(), server: server);

      await accept(tester);

      expect(server.accepted, [(id: 'i1', uniform: null, lgpd: true)]);
      expect(find.text(_formed), findsOneWidget);
      expect(find.text('Bia e Mari · Feminino Intermediário'), findsOneWidget);
    });

    testWidgets('com a resposta no ar nada se repete nem sai', (tester) async {
      final server = FakeInviteServer(pending: Completer());
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await accept(tester);

      expect(find.text('Formando a dupla'), findsOneWidget);
      await systemBack(tester);
      expect(find.text('Formando a dupla'), findsOneWidget);

      server.pending!.complete();
      await settleSpot(tester);
      expect(find.text(_formed), findsOneWidget);
      expect(server.accepted, hasLength(1));
    });

    testWidgets('o convite aceito no stream não troca a dupla formada', (
      tester,
    ) async {
      final invites = StreamController<TournamentPartnerInvite?>();
      addTearDown(invites.close);
      final server = FakeInviteServer(pending: Completer());
      invites.add(sampleInvite());
      await pumpInvite(tester, invites: invites.stream, server: server);
      await accept(tester);

      invites.add(sampleInvite(status: 'accepted'));
      await settleSpot(tester);
      expect(find.text('Convite já aceito.'), findsNothing);
      expect(find.text('Formando a dupla'), findsOneWidget);

      server.pending!.complete();
      await settleSpot(tester);
      invites.add(null);
      await settleSpot(tester);
      expect(find.text(_formed), findsOneWidget);
    });

    testWidgets('segue para o pagamento com os dados do aceite', (
      tester,
    ) async {
      await pumpInvite(tester, invite: sampleInvite());
      await accept(tester);

      await tester.tap(find.text('Ir para o pagamento'));
      await settleSpot(tester);

      expect(
        find.text(
          'rota: inscrição {registrationId: reg, categoryId: c1, '
          'inviteId: i1, step: waiting}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('o prazo de pagar é o da inscrição, quando ela chega', (
      tester,
    ) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        registration: Stream.value(
          TournamentRegistrationSnapshot(
            registrationId: 'reg',
            isPaid: false,
            paidAmount: 0,
            holdExpiresAt: inviteNow.add(const Duration(minutes: 12)),
          ),
        ),
      );
      await accept(tester);

      expect(find.text('12 min'), findsOneWidget);
      expect(find.text('30 min'), findsNothing);
    });

    testWidgets('dá para sair da dupla formada', (tester) async {
      await pumpInvite(tester, invite: sampleInvite());
      await accept(tester);
      await systemBack(tester);
      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('o erro fica na tela e tentar de novo vai direto', (
      tester,
    ) async {
      final server = FakeInviteServer(acceptError: Exception('rede'));
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await accept(tester);

      expect(find.text(PartnerInviteCopy.acceptFailed), findsOneWidget);
      expect(find.textContaining('rede'), findsNothing);

      server.acceptError = null;
      await tester.tap(find.text('Tentar de novo'));
      await settleSpot(tester);
      expect(find.byKey(inviteTermCheck), findsNothing);
      await confirmLevel(tester);

      expect(server.accepted, hasLength(2));
      expect(find.text(_formed), findsOneWidget);
    });

    testWidgets('o motivo do servidor não promete que o convite vale', (
      tester,
    ) async {
      final server = FakeInviteServer(
        acceptError: TournamentPartnerInviteException('Categoria lotada.'),
      );
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await accept(tester);

      expect(find.text('Categoria lotada.'), findsOneWidget);
      expect(find.textContaining('continua valendo'), findsNothing);
    });

    testWidgets('quem já tem inscrição vê o aviso de conflito', (tester) async {
      final server = FakeInviteServer(
        acceptError: TournamentPartnerInviteException(
          'Você já possui inscrição nesta categoria.',
        ),
      );
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await accept(tester);

      expect(find.textContaining('já possui inscrição'), findsWidgets);
      expect(find.text(_formed), findsNothing);
    });
  });

  testWidgets('categoria com uniforme passa por ele antes do termo', (
    tester,
  ) async {
    final server = FakeInviteServer();
    await pumpInvite(
      tester,
      invite: sampleInvite(),
      server: server,
      tournament: inviteTournament(category: inviteCategory(hasUniform: true)),
    );
    expect(find.text('Pede uniforme'), findsOneWidget);
    await tapInvite(tester, invitePrimary);
    expect(find.byType(PartnerInviteUniformStep), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Bia chamou você'), findsOneWidget);

    await tapInvite(tester, invitePrimary);
    await tester.tap(find.text('Continuar'));
    await settleSpot(tester);
    await tapInvite(tester, inviteTermCheck);
    await tapInvite(tester, inviteConfirm);
    await confirmLevel(tester);

    expect(server.accepted.single.uniform, isNotNull);
    expect(find.text(_formed), findsOneWidget);
  });

  group('recusa', () {
    testWidgets('desistir volta ao convite sem chamar o servidor', (
      tester,
    ) async {
      final server = FakeInviteServer();
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await tapInvite(tester, inviteAskRefuse);
      expect(find.text('Recusar o convite de Bia?'), findsOneWidget);
      await tapInvite(tester, inviteKeep);
      expect(find.text('Recusar o convite de Bia?'), findsNothing);

      await tapInvite(tester, inviteAskRefuse);
      await systemBack(tester);
      expect(find.text('Recusar o convite de Bia?'), findsNothing);
      expect(server.declined, isEmpty);
    });

    testWidgets('confirmada, vira convite recusado', (tester) async {
      final server = FakeInviteServer();
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await tapInvite(tester, inviteAskRefuse);
      await tapInvite(tester, inviteRefuse);

      expect(server.declined, ['i1']);
      expect(find.text('Convite recusado'), findsOneWidget);
      expect(find.textContaining('organizador'), findsNothing);
      await tester.tap(find.text('Ver o torneio'));
      await settleSpot(tester);
      expect(find.textContaining('rota: torneio'), findsOneWidget);
    });

    testWidgets('com erro qualquer, avisa e deixa tentar de novo', (
      tester,
    ) async {
      final server = FakeInviteServer(declineError: Exception('rede'));
      await pumpInvite(tester, invite: sampleInvite(), server: server);
      await tapInvite(tester, inviteAskRefuse);
      await tapInvite(tester, inviteRefuse);
      expect(find.text(PartnerInviteCopy.refuseFailed), findsOneWidget);
      expect(find.textContaining('rede'), findsNothing);

      server.declineError = null;
      await tapInvite(tester, inviteRefuse);
      expect(find.text('Convite recusado'), findsOneWidget);
      expect(server.declined, hasLength(2));
    });
  });

  group('perfil incompleto', () {
    testWidgets('diz o que falta e leva a completar', (tester) async {
      final server = FakeInviteServer();
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        server: server,
        access: InviteAccess.missing,
      );
      expect(find.text('Falta no seu perfil'), findsOneWidget);
      await dragDisc(tester, -230);
      expect(find.byKey(inviteTermCheck), findsNothing);

      await tester.tap(find.text('Completar perfil'));
      await settleSpot(tester);
      expect(find.textContaining('rota: completar perfil'), findsOneWidget);
      expect(server.accepted, isEmpty);
    });

    testWidgets('sem o cadastro inicial, continua por ele', (tester) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        access: InviteAccess.noOnboarding,
      );
      await tester.tap(find.text('Continuar cadastro'));
      await settleSpot(tester);
      expect(find.text('rota: cadastro'), findsOneWidget);
    });
  });

  group('tipos de convite', () {
    testWidgets('equipe nunca fala em dupla nem promete minutos', (
      tester,
    ) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(isTeamInvite: true, teamName: 'Areia Forte'),
      );
      expect(find.text('Convite de equipe'), findsOneWidget);
      expect(find.text('Equipe Areia Forte'), findsOneWidget);
      expect(find.textContaining('dupla'), findsNothing);
      expect(find.textContaining('30 min'), findsNothing);
    });

    testWidgets('substituição mostra quem sai e nenhum valor', (tester) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(
          isSubstitutionInvite: true,
          replacedName: 'Ana Souza',
        ),
      );
      expect(find.text('Ana Souza'), findsOneWidget);
      expect(find.text('Sua parte'), findsNothing);

      await accept(tester);
      expect(find.text('A vaga é sua'), findsOneWidget);
      expect(find.text('Ver inscrição'), findsOneWidget);
    });

    testWidgets('gratuita não fala em cobrança nem em prazo', (tester) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        tournament: inviteTournament(category: inviteCategory(entryFee: 0)),
      );
      expect(find.text('Grátis'), findsOneWidget);
      expect(find.textContaining('cobrado'), findsNothing);
      await accept(tester);
      expect(find.text('Para pagar'), findsNothing);
      expect(find.text('Ver inscrição'), findsOneWidget);
    });

    testWidgets('sem prazo no torneio, nenhum minuto aparece', (tester) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(),
        tournament: inviteTournament(holdEnabled: false),
      );
      expect(find.textContaining(' min'), findsNothing);
      await accept(tester);
      expect(find.text('Para pagar'), findsNothing);
      expect(find.text('Ir para o pagamento'), findsOneWidget);
    });

    testWidgets('torneio que não carregou não inventa valor', (tester) async {
      await pumpInvite(tester, invite: sampleInvite(), hasTournament: false);
      expect(find.text('Bia chamou você'), findsOneWidget);
      expect(find.textContaining(r'R$'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('convite que não vale mais', () {
    testWidgets('vence com a tela aberta', (tester) async {
      var now = inviteSentAt.add(const Duration(hours: 47, minutes: 59));
      await pumpInvite(tester, invite: sampleInvite(), clock: () => now);
      await tapInvite(tester, invitePrimary);
      expect(find.byKey(inviteTermCheck), findsOneWidget);

      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      await settleSpot(tester);

      expect(find.text('Convite expirado'), findsOneWidget);
      expect(find.byKey(inviteTermCheck), findsNothing);
      expect(find.text('Ver o torneio'), findsOneWidget);
    });

    testWidgets('vencido, cancelado e recusado dizem coisas diferentes', (
      tester,
    ) async {
      for (final (status, sentAt, title) in [
        ('pending', DateTime(2026, 12, 1), 'Convite expirado'),
        ('cancelled', null, 'Convite indisponível'),
        ('declined', null, 'Convite recusado'),
      ]) {
        await pumpInvite(
          tester,
          invite: sampleInvite(status: status, sentAt: sentAt),
        );
        expect(find.text(title), findsOneWidget, reason: status);
        expect(find.byKey(inviteDisc).hitTestable(), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('já aceito leva à inscrição, mesmo depois de vencer', (
      tester,
    ) async {
      await pumpInvite(
        tester,
        invite: sampleInvite(status: 'accepted', sentAt: DateTime(2026, 12, 1)),
      );
      expect(find.text('Convite já aceito.'), findsOneWidget);
      await tester.tap(find.text('Ir para inscrição'));
      await settleSpot(tester);
      expect(find.textContaining('registrationId: reg'), findsOneWidget);
    });

    testWidgets('inexistente e com falha de carga têm saída', (tester) async {
      await pumpInvite(tester);
      expect(find.text('Convite não encontrado.'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await settleSpot(tester);
      expect(find.text('rota: origem'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await pumpInvite(tester, invites: Stream.error(Exception('rede')));
      expect(find.text('Não foi possível carregar o convite.'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsOneWidget);
    });
  });

  testWidgets('animações ligadas assentam sem erro ao fechar', (tester) async {
    await pumpInvite(tester, invite: sampleInvite(), isStill: false);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
