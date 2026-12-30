import 'package:flutter/foundation.dart';

import 'credential_format.dart';
import 'credential_front.dart';
import 'credential_models.dart';
import 'credential_stage.dart';

/// O que a pessoa pode fazer nesta tela.
enum CredentialAction {
  // O botão principal.
  callToPay,
  pay,
  invite,
  followInvite,
  resume,
  focus,
  chooseUniform,
  contactOrganizer,

  // Os redondos.
  directions,
  calendar,
  bracket,
  share,
  tournament,

  // O verso.
  swapAthlete,
  followSwap,
  cancel,
  leaveTeam,
}

@immutable
class CredentialButton {
  const CredentialButton(this.action, this.label, this.glyph, {this.spoken});

  final CredentialAction action;
  final String label;
  final CredentialGlyph glyph;
  final String? spoken;
}

/// O que fica embaixo da credencial: no máximo um botão laranja.
@immutable
class CredentialDock {
  const CredentialDock({this.main, this.others = const []});

  final CredentialButton? main;
  final List<CredentialButton> others;
}

CredentialDock credentialDock(
  RegistrationCredential c,
  CredentialStage stage,
  CredentialUniformState? uniform,
) {
  final directions = c.venue.trim().isEmpty && c.city.trim().isEmpty
      ? null
      : const CredentialButton(
          CredentialAction.directions,
          'Como chegar',
          CredentialGlyph.route,
        );
  final calendar = c.start == null
      ? null
      : const CredentialButton(
          CredentialAction.calendar,
          'Calendário',
          CredentialGlyph.calendar,
          spoken: 'Adicionar ao calendário',
        );
  final bracket = c.isBracketPublished
      ? const CredentialButton(
          CredentialAction.bracket,
          'Ver a chave',
          CredentialGlyph.bracket,
        )
      : null;
  const share = CredentialButton(
    CredentialAction.share,
    'Compartilhar',
    CredentialGlyph.share,
    spoken: 'Compartilhar inscrição',
  );
  const tournament = CredentialButton(
    CredentialAction.tournament,
    'Ver o torneio',
    CredentialGlyph.trophy,
  );
  const organizer = CredentialButton(
    CredentialAction.contactOrganizer,
    'Organizador',
    CredentialGlyph.chat,
    spoken: 'Falar com o organizador',
  );

  switch (stage) {
    case CredentialStage.left:
      return const CredentialDock(others: [tournament]);
    case CredentialStage.over:
      return CredentialDock(others: [tournament, ?bracket, share]);
    case CredentialStage.waitlist:
      return CredentialDock(
        main: c.isPaid && !c.isPartnerPending
            ? null
            : const CredentialButton(
                CredentialAction.resume,
                'Continuar inscrição',
                CredentialGlyph.pencil,
              ),
        others: [?directions, organizer],
      );
    case CredentialStage.tournamentCancelled:
      return const CredentialDock(
        main: CredentialButton(
          CredentialAction.contactOrganizer,
          'Falar com o organizador',
          CredentialGlyph.chat,
        ),
      );
    case CredentialStage.today:
      return CredentialDock(
        main: const CredentialButton(
          CredentialAction.focus,
          'Abrir o Modo Focus',
          CredentialGlyph.clock,
        ),
        others: [?directions, bracket ?? share],
      );
    case CredentialStage.openSeat:
    case CredentialStage.unpaid:
    case CredentialStage.myShare:
    case CredentialStage.othersShare:
      return CredentialDock(
        main: _pendingAction(c, stage),
        others: [?directions, ?calendar],
      );
    case CredentialStage.bracket:
    case CredentialStage.confirmed:
      if (uniform != null && uniform.isOpen && !uniform.isChosen) {
        return CredentialDock(
          main: const CredentialButton(
            CredentialAction.chooseUniform,
            'Escolher uniforme',
            CredentialGlyph.shirt,
          ),
          others: [?directions, bracket ?? share],
        );
      }
      return CredentialDock(others: [?directions, ?calendar, ?bracket, share]);
  }
}

CredentialButton _pendingAction(
  RegistrationCredential c,
  CredentialStage stage,
) {
  if (stage == CredentialStage.openSeat) {
    return c.invite != null
        ? const CredentialButton(
            CredentialAction.followInvite,
            'Acompanhar o convite',
            CredentialGlyph.clock,
          )
        : CredentialButton(
            CredentialAction.invite,
            c.kind == CredentialKind.team
                ? 'Completar a equipe'
                : 'Convidar para a dupla',
            CredentialGlyph.plus,
          );
  }
  if (stage == CredentialStage.othersShare) {
    final verb = c.isFree ? 'confirmar' : 'pagar';
    final missing = c.unpaidOthers;
    final name = missing.length == 1 ? missing.single.firstName : '';
    return CredentialButton(
      CredentialAction.callToPay,
      name.isEmpty ? 'Chamar quem falta $verb' : 'Chamar $name para $verb',
      CredentialGlyph.share,
    );
  }
  return CredentialButton(
    CredentialAction.pay,
    c.isFree
        ? 'Confirmar a inscrição'
        : stage == CredentialStage.myShare
        ? 'Pagar ${credentialMoney(c.share)}'
        : 'Ir para o pagamento',
    CredentialGlyph.wallet,
  );
}
