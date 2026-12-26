import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../domain/athlete_training.dart' show trainingFirstName;
import '../../domain/public_professor.dart';
import 'find_professor_card_layout.dart';
import 'find_professor_card_parts.dart';
import 'find_professor_style.dart';

/// Carta do professor: nota gigante, nome, onde dá aula e as duas ações.
class FindProfessorCard extends StatelessWidget {
  const FindProfessorCard({
    super.key,
    required this.professor,
    required this.current,
    required this.requested,
    required this.sending,
    required this.onOpen,
    required this.onContact,
    required this.motion,
    required this.offset,
  });

  final PublicProfessor professor;

  /// Só a carta da frente tem botões; tocar na que espia traz ela.
  final bool current;
  final bool requested;
  final bool sending;
  final VoidCallback onOpen;
  final VoidCallback? onContact;

  /// Movimento do baralho e a distância desta carta até a frente (em cartas):
  /// o disco anda um pouco mais que a carta.
  final Listenable motion;
  final ValueGetter<double> offset;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: FindProfessorCardShell(
        child: LayoutBuilder(
          builder: (context, box) {
            final layout = FindProfessorCardLayout.of(
              width: box.maxWidth,
              height: box.maxHeight,
              textScale: textScale,
              rated: professor.rating != null,
              nameLines: findProfessorTwoLines(professor.name).length,
              hasModalities: professor.modalities.isNotEmpty,
              hasFacts: _factsOf(professor).isNotEmpty,
            );
            return Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    container: true,
                    button: true,
                    label: _semanticLabel(),
                    onTap: onOpen,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onOpen,
                      child: _content(context, layout),
                    ),
                  ),
                ),
                if (layout.actions)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: IgnorePointer(
                      ignoring: !current,
                      child: _actions(),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, FindProfessorCardLayout layout) {
    final colors = context.themeColors;
    final p = professor;
    final tone = requested ? colors.pending : colors.invite;
    final link = findProfessorLinkLabel(p);
    final k = layout.scale;
    final d = layout.discScale;
    final nameScale = layout.nameScale;
    final nameLines =
        layout.nameInOneLine ? [p.name] : findProfessorTwoLines(p.name);
    return Stack(
      children: [
        Positioned(
          right: -36 * d,
          top: -36 * d + layout.discShift,
          child: AnimatedBuilder(
            animation: motion,
            builder: (_, child) => Transform.translate(
              offset: Offset(offset().clamp(-1.0, 1.0) * 70, 0),
              child: child,
            ),
            child: FindProfessorDisc(
              initials: arenaClassInitials(p.name),
              photoUrl: p.photoUrl,
              size: 256 * d,
              tone: tone,
              photoShade: colors.deckCard,
              initialsPadding: EdgeInsets.only(right: 18 * d),
              initialsStyle: AppTypography.soraRegular(
                fontSize: 86 * d,
                fontWeight: FontWeight.w800,
                letterSpacing: -4 * d,
                height: 92 / 86,
              ),
            ),
          ),
        ),
        Positioned.fill(
          bottom: layout.footer,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Container(
              height: layout.contentHeight,
              padding: EdgeInsets.fromLTRB(20, layout.top, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          link,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: findProfessorSora(
                              13, 18, FontWeight.w700, colors.onSurface),
                        ),
                      ),
                      if (layout.compact) ...[
                        if (link.isNotEmpty) const SizedBox(width: 10),
                        Icon(
                          p.rating == null
                              ? Icons.star_outline_rounded
                              : Icons.star_rounded,
                          size: 16,
                          color: p.rating == null
                              ? colors.onSurfaceMuted
                              : colors.onSurface,
                        ),
                        const SizedBox(width: 2),
                        if (p.rating == null)
                          Text('Sem nota',
                              style: findProfessorSora(13, 18, FontWeight.w600,
                                  colors.onSurfaceMuted))
                        else
                          Text(
                            professorRatingLabel(p.rating!),
                            key: Key(
                                'find-professor-rating-small-${p.professorUid}'),
                            style: AppTypography.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              height: 18 / 13,
                              color: colors.onSurface,
                            ),
                          ),
                      ],
                    ],
                  ),
                  Expanded(
                    child: layout.compact
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: EdgeInsets.only(
                              top: FindProfessorCardLayout.clearance,
                              bottom: FindProfessorCardLayout.ratingGap(
                                      rated: p.rating != null) *
                                  k,
                            ),
                            child: p.rating == null
                                ? FindProfessorUnrated(scale: k)
                                : FindProfessorRating(professor: p, scale: k),
                          ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: layout.nameReserve),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in nameLines)
                            Text(
                              line,
                              softWrap: false,
                              textScaler: TextScaler.noScaling,
                              style: findProfessorSora(
                                  46 * nameScale,
                                  46 * nameScale,
                                  FontWeight.w800,
                                  colors.onSurface,
                                  spacing: -2.2 * nameScale),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (layout.modalities && p.modalities.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      p.modalities.join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: findProfessorSora(
                          14, 19, FontWeight.w600, colors.onSurfaceMuted),
                    ),
                  ],
                  ..._facts(colors, layout.facts),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _facts(AppThemeColors colors, FindProfessorFacts mode) {
    final facts = _factsOf(professor);
    if (facts.isEmpty || mode == FindProfessorFacts.none) return const [];
    if (mode == FindProfessorFacts.line) {
      return [
        const SizedBox(height: 4),
        Text(
          [facts.first.label, facts.first.value]
              .where((t) => t.isNotEmpty)
              .join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              findProfessorSora(12, 16, FontWeight.w600, colors.onSurfaceMuted),
        ),
      ];
    }
    return [
      const SizedBox(height: 15),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, fact) in facts.indexed) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(child: fact),
          ],
        ],
      ),
    ];
  }

  static List<FindProfessorFact> _factsOf(PublicProfessor p) {
    final arena = p.arenas.firstOrNull;
    final others = p.arenas.length - 1;
    return [
      if (arena != null) _arenaFact(arena.arenaName, arena),
      if (p.priceFromReais != null)
        FindProfessorFact('a partir de', findProfessorPrice(p.priceFromReais!),
            mono: true)
      else if (others > 0)
        _arenaFact('+$others · ${p.arenas[1].arenaName}', p.arenas[1])
      else if (p.acceptsPrivate)
        const FindProfessorFact('Particular', 'Disponível'),
    ];
  }

  static FindProfessorFact _arenaFact(
      String label, PublicProfessorArena arena) {
    final km = arena.distanceKm;
    return km == null
        ? FindProfessorFact(label, arena.city)
        : FindProfessorFact(label, professorDistanceLabel(km), mono: true);
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            layoutBuilder: (child, previous) => Stack(
              alignment: Alignment.center,
              children: [
                for (final p in previous) Positioned.fill(child: p),
                if (child != null)
                  SizedBox(width: double.infinity, child: child),
              ],
            ),
            child: requested
                ? FindProfessorRequested(
                    name: trainingFirstName(professor.name))
                : FindProfessorPillButton(
                    key:
                        Key('find-professor-contact-${professor.professorUid}'),
                    label: 'Pedir contato',
                    primary: true,
                    loading: sending,
                    onPressed: onContact,
                  ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 100,
          child: FindProfessorPillButton(
            key: Key('find-professor-profile-${professor.professorUid}'),
            label: 'Ver perfil',
            semanticLabel: 'Ver perfil de ${professor.name}',
            fontSize: 14,
            onPressed: onOpen,
          ),
        ),
      ],
    );
  }

  String _semanticLabel() {
    final p = professor;
    final arena = p.arenas.firstOrNull;
    final others = p.arenas.length - 1;
    final link = findProfessorLinkLabel(p);
    return [
      p.name,
      if (p.rating == null)
        'sem avaliações ainda'
      else
        'nota ${professorRatingLabel(p.rating!)}, ${p.ratingCount} '
            '${findProfessorReviews(p.ratingCount)}',
      if (p.modalities.isNotEmpty) p.modalities.join(' e '),
      if (arena != null)
        [
          arena.arenaName,
          if (arena.distanceKm != null)
            'a ${professorDistanceLabel(arena.distanceKm!)}'
          else if (arena.city.isNotEmpty)
            'em ${arena.city}',
        ].join(' '),
      if (others > 0) 'e mais $others ${others == 1 ? 'arena' : 'arenas'}',
      if (p.priceFromReais != null)
        'a partir de ${findProfessorPrice(p.priceFromReais!)}'
      else if (p.acceptsPrivate)
        'particular disponível',
      if (link.isNotEmpty) link,
      if (requested) 'contato pedido',
    ].join(', ');
  }
}
