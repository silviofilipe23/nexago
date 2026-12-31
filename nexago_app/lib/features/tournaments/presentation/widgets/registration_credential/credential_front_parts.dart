import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import '../../../domain/registration_credential/credential_format.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import 'credential_atoms.dart';
import 'credential_icon.dart';
import 'credential_look.dart';

/// A fenda por onde passa a presilha.
class CredentialSlot extends StatelessWidget {
  const CredentialSlot({super.key, this.edge = const Color(0x47FFFFFF)});

  final Color edge;

  @override
  Widget build(BuildContext context) => Container(
    width: 58,
    height: 12,
    decoration: BoxDecoration(
      color: CredentialLook.slot,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: edge,
        width: 1.5,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    ),
  );
}

class CredentialHeading extends StatelessWidget {
  const CredentialHeading({super.key, required this.scene});

  final CredentialScene scene;

  static final TextStyle _detail = CredentialLook.sora(
    13,
    weight: FontWeight.w600,
    color: const Color(0xFFE3DDD9),
    line: 18,
  );

  @override
  Widget build(BuildContext context) {
    final c = scene.credential;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            c.tournamentName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CredentialLook.sora(
              16.5,
              color: CredentialLook.text,
              spacing: -0.45,
              line: 21,
            ),
          ),
        ),
        const SizedBox(height: 2),
        // A data nunca some: quem encolhe é o nome da categoria.
        MergeSemantics(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  c.categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _detail,
                ),
              ),
              if (c.dateLabel.trim().isNotEmpty)
                Text(' · ${c.dateLabel}', maxLines: 1, style: _detail),
            ],
          ),
        ),
      ],
    );
  }
}

class CredentialBadgeChip extends StatelessWidget {
  const CredentialBadgeChip({super.key, required this.badge});

  final CredentialBadge badge;

  static (Color fill, Color ink) _colors(CredentialTone tone) => switch (tone) {
    CredentialTone.good => (CredentialLook.green, const Color(0xFF06140C)),
    CredentialTone.warning => (CredentialLook.amber, const Color(0xFF171204)),
    CredentialTone.danger => (CredentialLook.red, const Color(0xFF1C0506)),
    CredentialTone.neutral => (const Color(0xFF3A3A40), CredentialLook.text),
  };

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = _colors(badge.tone);
    return AnimatedContainer(
      duration: CredentialLook.motion(context, CredentialLook.tint),
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.fromLTRB(9, 3, 12, 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          if (badge.tone != CredentialTone.neutral)
            BoxShadow(
              color: fill.withValues(alpha: 0.26),
              offset: const Offset(0, 4),
              blurRadius: 14,
            ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CredentialIcon(badge.glyph, size: 17, color: ink, stroke: 3),
          const SizedBox(width: 6),
          Text(
            badge.text,
            style: CredentialLook.sora(
              13.5,
              color: ink,
              spacing: -0.25,
              line: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// Quem joga: os nomes ao lado dos retratos ou, com jogo marcado, contra quem.
class CredentialPeopleRow extends StatelessWidget {
  const CredentialPeopleRow({super.key, required this.scene});

  final CredentialScene scene;

  bool get _hasOpponents =>
      !scene.stage.isClosed &&
      scene.stage.isConfirmed &&
      (scene.credential.match?.opponents.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.only(top: 13),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Color(0x21FFFFFF))),
    ),
    child: _hasOpponents ? _versus() : _team(),
  );

  Widget _team() {
    final c = scene.credential;
    final isTeam = c.kind == CredentialKind.team;
    final missing = c.openSeats;
    return Row(
      children: [
        CredentialFaces(people: c.ordered),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _name(credentialNames(c), 16, 21),
              if (isTeam)
                Text(
                  missing > 0
                      ? '${c.people.length} de ${c.size} atletas'
                      : '${c.people.length} atletas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CredentialLook.sora(
                    13,
                    weight: FontWeight.w600,
                    color: CredentialLook.textSoft,
                    line: 18,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _versus() {
    final c = scene.credential;
    final rivals = c.match!.opponents;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _side(c.ordered, credentialNames(c), isEnd: false)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'contra',
            style: CredentialLook.sora(
              13,
              weight: FontWeight.w600,
              color: CredentialLook.support,
              line: 40,
            ),
          ),
        ),
        Expanded(
          child: _side(
            rivals,
            credentialList([for (final p in rivals) p.label]),
            isEnd: true,
          ),
        ),
      ],
    );
  }

  Widget _side(
    List<CredentialPerson> people,
    String name, {
    required bool isEnd,
  }) => Column(
    crossAxisAlignment: isEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      CredentialFaces(people: people, isRival: isEnd),
      const SizedBox(height: 6),
      _name(name, 15, 19),
    ],
  );

  static Widget _name(String text, double px, double line) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: CredentialLook.sora(
      px,
      color: CredentialLook.text,
      spacing: -0.4,
      line: line,
    ),
  );
}

/// Os retratos, um sobre o outro. O primeiro fica por cima.
class CredentialFaces extends StatelessWidget {
  const CredentialFaces({
    super.key,
    required this.people,
    this.isRival = false,
  });

  final List<CredentialPerson> people;
  final bool isRival;

  static const double _size = 40;
  static const double _step = 33;
  static const int _most = 4;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(_most).toList();
    if (shown.isEmpty) return const SizedBox(height: _size);
    return SizedBox(
      width: _size + _step * (shown.length - 1),
      height: _size,
      child: Stack(
        children: [
          for (final (i, person) in shown.indexed.toList().reversed)
            Positioned(left: i * _step, child: _face(person)),
        ],
      ),
    );
  }

  Widget _face(CredentialPerson person) => CredentialAvatar(
    person: person,
    size: _size,
    fill: person.isMe
        ? CredentialLook.disc
        : [isRival ? const Color(0xFF1B1B1F) : const Color(0xFF3A3A42)],
    ink: person.isMe ? CredentialLook.ink : CredentialLook.text,
    border: isRival
        ? Border.all(color: const Color(0xFF8A8A94), width: 1.5)
        : Border.all(color: CredentialLook.ink, width: 2),
  );
}

/// A faixa de baixo, que diz o que há no verso.
class CredentialStripButton extends StatelessWidget {
  const CredentialStripButton({
    super.key,
    required this.strip,
    required this.onTap,
  });

  final CredentialStrip strip;
  final VoidCallback onTap;

  static Color _fill(CredentialTone tone) => switch (tone) {
    CredentialTone.warning => const Color(0x29F4C543),
    CredentialTone.danger => const Color(0x2BFF5A5F),
    _ => const Color(0x16FFFFFF),
  };

  @override
  Widget build(BuildContext context) {
    final hasTone =
        strip.tone == CredentialTone.warning ||
        strip.tone == CredentialTone.danger;
    return CredentialPressable(
      label: '${strip.title}. ${strip.detail}. Virar a credencial',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
        decoration: BoxDecoration(
          color: _fill(strip.tone),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x17FFFFFF)),
        ),
        child: Row(
          children: [
            CredentialIcon(
              strip.glyph,
              size: 22,
              color: hasTone
                  ? CredentialLook.tone(strip.tone)
                  : CredentialLook.text,
            ),
            const SizedBox(width: 10),
            Expanded(child: _texts()),
            const SizedBox(width: 10),
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x1FFFFFFF),
              ),
              child: const CredentialIcon(
                CredentialGlyph.flip,
                size: 20,
                color: CredentialLook.text,
                stroke: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        strip.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CredentialLook.sora(
          13.5,
          color: CredentialLook.text,
          spacing: -0.3,
          line: 18,
        ),
      ),
      Text(
        strip.detail,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CredentialLook.sora(
          12,
          weight: FontWeight.w500,
          color: CredentialLook.support,
          spacing: -0.15,
          line: 16,
        ),
      ),
    ],
  );
}
