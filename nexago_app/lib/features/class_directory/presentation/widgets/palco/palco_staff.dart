import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_directory.dart';
import '../imersiva/class_look.dart';
import 'palco_look.dart';

/// Professores em colunas iguais num cartão só; quando não cabem, a linha
/// rola de lado. Quem tem conta abre o perfil.
class PalcoStaff extends StatelessWidget {
  const PalcoStaff({
    super.key,
    required this.people,
    required this.tone,
    required this.onOpenProfile,
  });

  final List<DirectoryStaff> people;
  final ClassOriginTone tone;
  final ValueChanged<String> onOpenProfile;

  static const double _inset = 6;
  static const double _minColumn = 104;

  /// Com fonte grande a coluna alarga até aqui; daí o nome quebra linha.
  static const double _maxColumnScale = 1.8;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final least = _minColumn * scale.clamp(1.0, _maxColumnScale);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Professores',
      child: PalcoPanel(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room = constraints.maxWidth - 2 * _inset;
            final column = math.max(least, room / people.length);
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: _inset),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in people)
                    SizedBox(
                      width: column,
                      child: _Person(
                        person: p,
                        tone: tone,
                        onOpenProfile: onOpenProfile,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({
    required this.person,
    required this.tone,
    required this.onOpenProfile,
  });

  final DirectoryStaff person;
  final ClassOriginTone tone;
  final ValueChanged<String> onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final uid = person.professorUid;
    final who = [person.name, person.role].where((s) => s.isNotEmpty);
    final body = _body(context.themeColors, opensProfile: uid != null);
    if (uid == null) {
      return Semantics(
        container: true,
        label: who.join(', '),
        excludeSemantics: true,
        child: body,
      );
    }
    return SumulaPressable(
      key: Key('class-staff-$uid'),
      label: 'Ver perfil de ${who.join(', ')}',
      radius: PalcoLook.cardRadius,
      onTap: () => onOpenProfile(uid),
      child: body,
    );
  }

  Widget _body(AppThemeColors colors, {required bool opensProfile}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 14),
        child: Column(
          children: [
            _Portrait(person: person),
            const SizedBox(height: 10),
            _line(
              person.name,
              SumulaType.sora(
                13,
                line: 18,
                weight: FontWeight.w600,
                spacing: -0.2,
                color: colors.onSurface,
              ),
            ),
            if (person.role.isNotEmpty) ...[
              const SizedBox(height: 1),
              _line(
                person.role,
                SumulaType.sora(12, line: 18, color: PalcoLook.quiet(colors)),
              ),
            ],
            if (opensProfile) ...[
              const SizedBox(height: 1),
              _line(
                'Ver perfil',
                SumulaType.sora(
                  12,
                  line: 18,
                  weight: FontWeight.w600,
                  color: tone.ink,
                ),
              ),
            ],
          ],
        ),
      );

  static Widget _line(String text, TextStyle style) => Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: style,
      );
}

/// A foto, ou as iniciais num disco neutro.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.person});

  final DirectoryStaff person;

  static const double _size = 64;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.44, -1.2),
          end: const Alignment(0.44, 1.2),
          colors: PalcoLook.portrait(colors),
        ),
      ),
      child: Center(
        child: Text(
          arenaClassInitials(person.name),
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            19,
            line: 24,
            weight: FontWeight.w700,
            spacing: -0.4,
            color: colors.onSurface,
          ),
        ),
      ),
    );
    final url = person.photoUrl;
    return CustomPaint(
      foregroundPainter: PalcoLook.edge(
        colors,
        radius: _size / 2,
        top: 0.24,
        bottom: 0,
      ),
      child: ClipOval(
        child: SizedBox.square(
          dimension: _size,
          child: url == null
              ? fallback
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => fallback,
                  errorWidget: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }
}
