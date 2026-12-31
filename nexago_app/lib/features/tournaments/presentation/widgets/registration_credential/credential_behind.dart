import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_actions.dart';
import '../../../domain/registration_credential/credential_format.dart';
import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import '../../../domain/registration_credential/credential_stage.dart';
import 'credential_atoms.dart';
import 'credential_dashed_border.dart';
import 'credential_icon.dart';
import 'credential_layout.dart';
import 'credential_look.dart';

/// As credenciais de quem joga junto, penduradas atrás da minha.
class CredentialBehind extends StatelessWidget {
  const CredentialBehind({
    super.key,
    required this.scene,
    required this.height,
    required this.onPerson,
    required this.onAction,
  });

  final CredentialScene scene;
  final double height;
  final ValueChanged<String> onPerson;
  final ValueChanged<CredentialAction> onAction;

  static const int _mostInTeam = 3;

  /// Com mais de uma atrás, a da frente recua para todas aparecerem.
  /// Sem ninguém atrás, ela fica no meio.
  static double nudge(CredentialScene scene) {
    final c = scene.credential;
    return switch (c.kind) {
      CredentialKind.individual => CredentialLayout.alone,
      CredentialKind.duo when c.others.isEmpty && scene.stage.isClosed =>
        CredentialLayout.alone,
      CredentialKind.duo => c.swap == null ? 0 : -8,
      CredentialKind.team => -8,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = scene.credential;
    return Stack(
      clipBehavior: Clip.none,
      children: switch (c.kind) {
        CredentialKind.individual => const [],
        CredentialKind.duo => _duo(c),
        CredentialKind.team => _team(c),
      },
    );
  }

  List<Widget> _team(RegistrationCredential c) {
    final cards = <Widget>[
      for (final person in c.others)
        _Sheet(edge: person.label, isSolid: _hasPaid(c, person)),
      for (var i = 0; i < c.openSeats; i++)
        const _Sheet(edge: 'Lugar aberto', isSolid: false),
    ].take(_mostInTeam).toList();
    return [
      for (final (i, card) in cards.indexed.toList().reversed)
        _place(card, 22.0 + i * 19, 4.0 + i * 7, -0.5 * (i + 1)),
    ];
  }

  List<Widget> _duo(RegistrationCredential c) {
    final other = c.others.firstOrNull;
    final swap = c.swap;
    final hasSwap = swap != null && !scene.stage.isClosed;
    final card = other == null ? _openSeat(c) : _person(c, other);
    if (card == null) return const [];
    return [
      if (hasSwap)
        _place(
          _Sheet(edge: swap.inName.split(' ').first, isSolid: false),
          67,
          6,
          -1.4,
        ),
      hasSwap ? _place(card, 49, 18, -1.2) : _place(card, 54, 20, -1.6),
    ];
  }

  Widget? _openSeat(RegistrationCredential c) {
    if (scene.stage.isClosed) return null;
    final invite = c.invite;
    return _Sheet.full(
      person: null,
      name: invite == null ? 'Lugar aberto' : invite.name,
      status: invite == null ? 'Convidar' : 'Sem resposta',
      glyph: invite == null ? CredentialGlyph.plus : CredentialGlyph.clock,
      tone: CredentialTone.warning,
      isSolid: false,
      label: invite == null
          ? 'Convidar alguém para a dupla'
          : 'Acompanhar o convite de ${invite.name}',
      onTap: () => onAction(
        invite == null
            ? CredentialAction.invite
            : CredentialAction.followInvite,
      ),
    );
  }

  Widget _person(RegistrationCredential c, CredentialPerson person) {
    final hasPaid = _hasPaid(c, person);
    final isQueue = scene.stage == CredentialStage.waitlist;
    final (status, tone) = hasPaid
        ? (
            c.entryFee > 0 ? 'Pago' : 'Dentro',
            scene.stage == CredentialStage.tournamentCancelled
                ? CredentialTone.neutral
                : CredentialTone.good,
          )
        : isQueue || scene.stage == CredentialStage.left
        ? ('Sem vaga', CredentialTone.neutral)
        : scene.stage.isClosed
        ? ('Não pago', CredentialTone.neutral)
        : (
            c.isFree ? 'Falta confirmar' : 'Falta ${credentialMoney(c.share)}',
            CredentialTone.warning,
          );
    final name = person.name.trim().isEmpty ? person.label : person.name.trim();
    return _Sheet.full(
      person: person,
      name: name,
      status: status,
      glyph: hasPaid ? CredentialGlyph.check : CredentialGlyph.clock,
      tone: tone,
      isSolid: hasPaid,
      label: 'Abrir o perfil de $name. $status',
      onTap: () => onPerson(person.uid),
    );
  }

  static bool _hasPaid(RegistrationCredential c, CredentialPerson person) =>
      c.isPaid || person.hasPaid;

  Widget _place(Widget card, double dx, double dy, double degrees) =>
      Positioned(
        left: 0,
        top: 0,
        width: CredentialLook.front.width,
        height: height,
        child: Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.translationValues(dx, dy, 0)
            ..rotateZ(degrees * 3.1415926 / 180),
          child: card,
        ),
      );
}

/// Uma credencial de trás: laminada, ou papel tracejado de quem não pagou.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.edge, required this.isSolid})
    : person = null,
      name = '',
      status = '',
      glyph = CredentialGlyph.check,
      tone = CredentialTone.neutral,
      label = '',
      onTap = null;

  const _Sheet.full({
    required this.person,
    required this.name,
    required this.status,
    required this.glyph,
    required this.tone,
    required this.isSolid,
    required this.label,
    required this.onTap,
  }) : edge = null;

  /// Só o nome na beirada, quando há várias.
  final String? edge;
  final CredentialPerson? person;
  final String name;
  final String status;
  final CredentialGlyph glyph;
  final CredentialTone tone;
  final bool isSolid;
  final String label;
  final VoidCallback? onTap;

  static const double _radius = 28;
  static const List<Color> _solid = [
    Color(0xFF55555F),
    Color(0xFF303036),
    Color(0xFF232328),
  ];
  static const Color _bare = Color(0xFF111113);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: _paper()),
      if (edge != null) _thinName(edge!) else _side(),
    ],
  );

  Widget _paper() => isSolid
      ? DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: const Color(0x6BFFFFFF), width: 1.5),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              stops: [0, .4, 1],
              colors: _solid,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x8C000000),
                offset: Offset(0, 20),
                blurRadius: 34,
              ),
            ],
          ),
        )
      : DecoratedBox(
          decoration: BoxDecoration(
            color: _bare,
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: CredentialDashedBorder(
            color: edge != null || tone == CredentialTone.warning
                ? CredentialLook.amber
                : const Color(0xFF8A8A94),
            radius: _radius,
          ),
        );

  Widget _thinName(String text) => Positioned(
    right: 7,
    bottom: 32,
    child: RotatedBox(
      quarterTurns: 1,
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: _edgeStyle(CredentialLook.textSoft),
      ),
    ),
  );

  Widget _side() => Positioned(
    right: 0,
    top: 0,
    bottom: 0,
    width: 60,
    child: CredentialPressable(
      label: label,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 26, 6, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: CredentialAvatar(
                person: person,
                size: 40,
                fill: isSolid ? CredentialLook.disc : const [_bare],
                ink: isSolid ? CredentialLook.ink : CredentialLook.textSoft,
                showsPhoto: isSolid,
                border: Border.all(
                  color: isSolid
                      ? const Color(0xBFFFFFFF)
                      : CredentialLook.tone(tone),
                  width: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 7),
                child: RotatedBox(quarterTurns: 1, child: _nameAndStatus()),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 11),
              child: CredentialIcon(
                glyph,
                size: 24,
                color: CredentialLook.tone(tone),
                stroke: 2.4,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _nameAndStatus() => Row(
    children: [
      Expanded(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: CredentialLook.sora(
            25,
            weight: FontWeight.w800,
            color: isSolid ? CredentialLook.text : const Color(0xFFC9C9D1),
            spacing: -0.8,
            line: 32,
          ).copyWith(fontSize: 25, height: 32 / 25),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        status,
        textScaler: TextScaler.noScaling,
        style: _edgeStyle(CredentialLook.tone(tone)),
      ),
    ],
  );

  static TextStyle _edgeStyle(Color color) => CredentialLook.sora(
    13,
    color: color,
    line: 18,
  ).copyWith(fontSize: 13, height: 18 / 13);
}
