import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_pressable.dart';
import '../../../../athlete_training/domain/public_professor.dart';
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import '../class_directory_widgets.dart';
import 'class_look.dart';

/// Card de arena ou CT na lista (H2).
class ClassPlaceCard extends StatelessWidget {
  ClassPlaceCard({
    required this.item,
    required this.slot,
    required this.onTap,
    this.athleteLevel,
  }) : super(key: Key('class-directory-${item.kind.wireId}-${item.id}'));

  final ClassProvider item;

  /// Turma em destaque (já escolhida conforme os filtros).
  final DirectorySlot? slot;

  /// Código do nível do atleta (`intermediario`): a turma dele acende o pé.
  final String? athleteLevel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final s = slot;
    final level = athleteLevel;
    final isMyLevel =
        s != null && level != null && directoryLevelMatches(s.level, {level});
    final spots = s?.openSpots ?? item.openSpots;
    final distance =
        item.distanceKm == null ? '' : directoryDistance(item.distanceKm!);
    final people = [
      if (item.professorCount > 0)
        '${item.professorCount} '
            '${item.professorCount == 1 ? 'professor' : 'professores'}',
      '${item.classCount} ${item.classCount == 1 ? 'turma' : 'turmas'}'
          '${item.kind == ClassProviderKind.center ? ' nos programas' : ''}',
    ].join(' · ');
    final line1 = s == null ? '' : directorySlotLabel(s);
    final line2 = [
      spots > 0
          ? '${directorySpotsLabel(spots)}${s == null ? ' no total' : ''}'
          : 'Turmas lotadas · lista de espera',
      if (item.trial != null) directoryTrialInlineLabel(item.trial!),
    ].join(' · ');

    return _CardFrame(
      item: item,
      where: [
        if (distance.isNotEmpty) (distance, true),
        if (item.city.isNotEmpty) (item.city, false),
      ],
      people: people,
      faces: item.professors,
      line1: line1,
      line2: line2,
      line2Color: spots > 0 ? colors.win : colors.pending,
      unit: '/mês',
      lit: isMyLevel,
      onTap: onTap,
    );
  }
}

/// Card de professor independente na lista (H2).
class ClassProfessorCard extends StatelessWidget {
  ClassProfessorCard({required this.item, required this.onTap})
      : super(key: Key('class-directory-professor-${item.id}'));

  final ClassProvider item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final places = item.places;
    return _CardFrame(
      item: item,
      where: [
        if (item.distanceKm != null)
          (directoryDistance(item.distanceKm!), true)
        else if (item.city.isNotEmpty)
          (item.city, false),
      ],
      people: places.isEmpty
          ? ''
          : 'Dá aula em ${places.take(2).join(' · ')}'
              '${places.length > 2 ? ' +${places.length - 2}' : ''}',
      peopleIcon: Icons.location_on_outlined,
      line1: 'Particular',
      line2: item.acceptsPrivate
          ? 'Horários abertos para agendar'
          : 'Pedir contato pelo perfil',
      line2Color: item.acceptsPrivate ? colors.win : ClassLook.quiet(colors),
      unit: '/aula',
      onTap: onTap,
    );
  }
}

/// O card comum: marca e nome, esportes e gente, e o pé com turma e preço.
class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.item,
    required this.where,
    required this.people,
    required this.line1,
    required this.line2,
    required this.line2Color,
    required this.unit,
    required this.onTap,
    this.peopleIcon,
    this.faces = const [],
    this.lit = false,
  });

  final ClassProvider item;

  /// Distância e cidade; `true` é o trecho em destaque.
  final List<(String, bool)> where;
  final String people;
  final IconData? peopleIcon;
  final List<DirectoryPerson> faces;
  final String line1;
  final String line2;
  final Color line2Color;
  final String unit;
  final bool lit;
  final VoidCallback onTap;

  String get _semanticLabel {
    final rating = item.rating;
    final price = item.priceFromReais;
    return [
      '${item.name}, ${item.kind.tagLabel}',
      if (rating != null)
        'Nota ${professorRatingLabel(rating)}'
            '${item.ratingCount > 0 ? ', ${item.ratingCount} '
                '${item.ratingCount == 1 ? 'avaliação' : 'avaliações'}' : ''}',
      for (final (text, _) in where) text,
      if (item.sports.isNotEmpty) item.sports.join(' · '),
      if (people.isNotEmpty) people,
      if (line1.isNotEmpty) '$line1${lit ? ', do seu nível' : ''}',
      line2,
      if (price != null) 'A partir de ${directoryPrice(price)}$unit',
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = ClassOriginTone.of(item.kind, colors);
    final hasMiddle = item.sports.isNotEmpty || people.isNotEmpty;

    return JogarPressable(
      semanticLabel: _semanticLabel,
      onTap: onTap,
      radius: ClassLook.cardRadius,
      edge: JogarEdgeLight(
        radius: BorderRadius.circular(ClassLook.cardRadius),
        top: tone.base.withValues(alpha: colors.isDark ? 0.50 : 0.60),
        bottom: colors.isDark
            ? AppColors.white.withValues(alpha: 0.07)
            : colors.onSurface.withValues(alpha: 0.10),
        reach: ClassLook.cardRadius,
      ),
      background: _CardGround(tone: tone),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _Head(item: item, tone: tone, where: where),
            ),
            if (hasMiddle)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                child: _Middle(
                  sports: item.sports.join(' · '),
                  people: people,
                  icon: peopleIcon,
                  faces: faces,
                ),
              ),
            const SizedBox(height: 12),
            _Footer(
              tone: tone,
              lit: lit,
              line1: line1,
              line2: line2,
              line2Color: line2Color,
              price: item.priceFromReais,
              unit: unit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Fundo do card, com a luz da origem no canto da marca.
class _CardGround extends StatelessWidget {
  const _CardGround({required this.tone});

  final ClassOriginTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      painter: _GroundPainter(
        ground: ClassLook.card(colors),
        light: tone.base.withValues(alpha: colors.isDark ? 0.13 : 0.10),
      ),
    );
  }
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter({required this.ground, required this.light});

  final List<Color> ground;
  final Color light;

  static const double _width = 230;
  static const double _height = 130;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: ground,
          ).createShader(rect),
      )
      ..save()
      ..clipRect(rect)
      ..scale(1, _height / _width)
      ..drawCircle(
        Offset.zero,
        _width,
        Paint()
          ..shader = RadialGradient(
            colors: [light, light.withValues(alpha: 0)],
          ).createShader(
            Rect.fromCircle(center: Offset.zero, radius: _width),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.ground != ground || old.light != light;
}

class _Head extends StatelessWidget {
  const _Head({required this.item, required this.tone, required this.where});

  final ClassProvider item;
  final ClassOriginTone tone;
  final List<(String, bool)> where;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final rating = item.rating;
    final strong = SumulaType.sora(
      12.5,
      line: 18,
      weight: FontWeight.w600,
      color: colors.onSurface,
    );
    final soft = SumulaType.sora(
      12.5,
      line: 18,
      color: ClassLook.soft(colors),
    );
    final facts = [
      if (rating != null)
        TextSpan(
          children: [
            TextSpan(
              text: professorRatingLabel(rating),
              style: strong.copyWith(fontWeight: FontWeight.w700),
            ),
            if (item.ratingCount > 0) TextSpan(text: ' (${item.ratingCount})'),
          ],
        ),
      for (final (text, isStrong) in where)
        TextSpan(text: text, style: isStrong ? strong : null),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClassMark(item: item, tone: tone),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SumulaType.sora(
                  17,
                  line: 21,
                  weight: FontWeight.w800,
                  spacing: -0.5,
                  color: colors.onSurface,
                ),
              ),
              if (facts.isNotEmpty) ...[
                const SizedBox(height: 1),
                Row(
                  children: [
                    if (rating != null) ...[
                      Icon(Icons.star_rounded, size: 14, color: _star(colors)),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            for (final (i, fact) in facts.indexed) ...[
                              if (i > 0) const TextSpan(text: ' · '),
                              fact,
                            ],
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: soft,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 2),
              Text(
                item.kind.tagLabel.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SumulaType.mono(
                  10.5,
                  line: 16,
                  spacing: 0.8,
                  color: tone.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// A estrela é sempre laranja, também no card azul do professor.
  static Color _star(AppThemeColors colors) =>
      ClassOriginTone.of(ClassProviderKind.arena, colors).ink;
}

/// Marca cheia na cor da origem, com o logo (ou a foto do professor) por cima.
class ClassMark extends StatelessWidget {
  const ClassMark({super.key, required this.item, required this.tone});

  final ClassProvider item;
  final ClassOriginTone tone;

  static const double _size = 56;
  static const double _corner = 18;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      item.kind == ClassProviderKind.professor ? _size / 2 : _corner,
    );
    final initials = classProviderInitials(item.kind, item.name);
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.34, -1),
          end: const Alignment(0.34, 1),
          colors: tone.mark,
          stops: const [0, 0.7],
        ),
      ),
      child: Center(
        child: Text(
          initials,
          // A marca tem tamanho fixo: a letra não cresce para fora dela.
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            initials.length > 2 ? 17 : 20,
            line: 24,
            weight: FontWeight.w800,
            spacing: -0.4,
            color: JogarLook.onVivid,
          ),
        ),
      ),
    );
    final url = item.logoUrl;

    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: radius,
        top: AppColors.white.withValues(alpha: 0.42),
        bottom: AppColors.white.withValues(alpha: 0),
        reach: _corner,
      ),
      child: ClipRRect(
        borderRadius: radius,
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

/// Esportes e contagem à esquerda, os professores à direita.
class _Middle extends StatelessWidget {
  const _Middle({
    required this.sports,
    required this.people,
    required this.icon,
    required this.faces,
  });

  final String sports;
  final String people;
  final IconData? icon;
  final List<DirectoryPerson> faces;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final soft = ClassLook.soft(colors);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sports.isNotEmpty)
                Text(
                  sports,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SumulaType.sora(
                    12.5,
                    line: 19,
                    weight: FontWeight.w600,
                    spacing: -0.1,
                    color: ClassLook.strong(colors),
                  ),
                ),
              if (people.isNotEmpty)
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 14, color: soft),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: Text(
                        people,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SumulaType.sora(
                          12,
                          line: 19,
                          spacing: -0.15,
                          color: soft,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (faces.isNotEmpty) ...[
          const SizedBox(width: 4),
          _Faces(faces.take(3).toList()),
        ],
      ],
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces(this.people);

  final List<DirectoryPerson> people;

  static const double _size = 32;
  static const double _step = 24;
  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      width: _size + (people.length - 1) * _step,
      height: _size,
      child: Stack(
        children: [
          for (final (i, person) in people.indexed)
            Positioned(
              left: i * _step,
              child: Container(
                width: _size,
                height: _size,
                padding: const EdgeInsets.all(_ring),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // O anel é do fundo do card: recorta um disco do outro.
                  color: Color.lerp(
                    ClassLook.card(colors).first,
                    ClassLook.card(colors).last,
                    0.4,
                  ),
                ),
                child: _face(colors, person),
              ),
            ),
        ],
      ),
    );
  }

  Widget _face(AppThemeColors colors, DirectoryPerson person) {
    final fallback = ColoredBox(
      color: ClassLook.avatar(colors),
      child: Center(
        child: Text(
          arenaClassInitials(person.name),
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            10.5,
            line: 14,
            weight: FontWeight.w700,
            spacing: -0.1,
            color: colors.onSurface,
          ),
        ),
      ),
    );
    final url = person.photoUrl;
    return ClipOval(
      child: url == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}

/// Turma (ou condição) à esquerda e "A PARTIR DE R$ X/mês" à direita. Acende
/// na cor da origem quando a turma é do nível do atleta.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.tone,
    required this.lit,
    required this.line1,
    required this.line2,
    required this.line2Color,
    required this.price,
    required this.unit,
  });

  final ClassOriginTone tone;
  final bool lit;
  final String line1;
  final String line2;
  final Color line2Color;
  final double? price;
  final String unit;

  static const double _minHeight = 62;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: lit ? const Key('class-directory-footer-lit') : null,
      constraints: const BoxConstraints(minHeight: _minHeight),
      // Com o fio de 1 ponto, o texto fica a 13 da borda.
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: lit
            ? tone.base.withValues(alpha: colors.isDark ? 0.16 : 0.10)
            : ClassLook.fill(colors),
        borderRadius: BorderRadius.circular(ClassLook.footerRadius),
        border: Border.all(
          color: lit
              ? tone.base.withValues(alpha: colors.isDark ? 0.42 : 0.55)
              : ClassLook.fillEdge(colors),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final title = TextSpan(
            text: line1,
            style: SumulaType.sora(
              14,
              line: 20,
              weight: lit ? FontWeight.w800 : FontWeight.w600,
              spacing: -0.35,
              color: colors.onSurface,
            ),
          );
          final slot = _slot(title);
          final price = this.price;
          if (price == null) {
            return Align(alignment: Alignment.centerLeft, child: slot);
          }
          final cost = _cost(colors, price);
          // Fonte grande ou tela estreita: o preço desce, para o dia e a hora
          // da turma não serem cortados.
          final fits = sumulaTextWidth(context, title) +
                  _gap +
                  sumulaTextWidth(context, cost) <=
              constraints.maxWidth;
          if (fits) {
            return Row(
              children: [
                Expanded(child: slot),
                const SizedBox(width: _gap),
                _price(colors, cost, CrossAxisAlignment.end),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              slot,
              const SizedBox(height: _gap),
              _price(colors, cost, CrossAxisAlignment.start),
            ],
          );
        },
      ),
    );
  }

  Widget _slot(TextSpan title) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (line1.isNotEmpty) ...[
            Text(
              line1,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: title.style,
            ),
            const SizedBox(height: 1),
          ],
          Text(
            line2,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SumulaType.sora(
              11.5,
              line: 17,
              weight: FontWeight.w600,
              spacing: -0.25,
              color: line2Color,
            ),
          ),
        ],
      );

  /// "R$ 180/mês".
  TextSpan _cost(AppThemeColors colors, double price) => TextSpan(
        children: [
          TextSpan(
            text: directoryPrice(price),
            style: SumulaType.sora(
              18,
              line: 22,
              weight: FontWeight.w800,
              spacing: -0.7,
              color: colors.onSurface,
            ),
          ),
          TextSpan(
            text: unit,
            style: SumulaType.sora(
              11.5,
              line: 22,
              spacing: -0.2,
              color: ClassLook.quiet(colors),
            ),
          ),
        ],
      );

  Widget _price(
    AppThemeColors colors,
    TextSpan cost,
    CrossAxisAlignment align,
  ) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align,
        children: [
          Text(
            'A PARTIR DE',
            style: SumulaType.mono(
              9.5,
              line: 14,
              spacing: 0.3,
              color: ClassLook.soft(colors),
            ),
          ),
          const SizedBox(height: 1),
          Text.rich(cost, maxLines: 1),
        ],
      );
}

/// Aviso no lugar da lista: nada encontrado.
class ClassEmptyCard extends StatelessWidget {
  const ClassEmptyCard(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      foregroundPainter: JogarEdgeLight.card(colors),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        decoration: BoxDecoration(
          color: colors.isDark ? colors.surfaceRaised : colors.surfaceCard,
          borderRadius: BorderRadius.circular(ClassLook.cardRadius),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: SumulaType.sora(14, line: 21, color: ClassLook.quiet(colors)),
        ),
      ),
    );
  }
}
