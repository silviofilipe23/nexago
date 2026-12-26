import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../../athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../ranking/presentation/widgets/ranking_pressable.dart';
import '../../../domain/public_professor.dart';
import 'professor_profile_style.dart';

/// Capa do perfil: aberta no topo, vira a barra compacta conforme a lista
/// sobe, e estica quando a pessoa puxa além do topo.
class ProfessorProfileCoverDelegate extends SliverPersistentHeaderDelegate {
  ProfessorProfileCoverDelegate({
    required this.professor,
    required this.requested,
    required this.safeTop,
    required this.inset,
    required this.onBack,
  });

  /// Quanto a lista sobe até a capa virar barra.
  static const double travel = 356;

  /// Altura da barra compacta abaixo da área segura.
  static const double barHeight = 61;

  final PublicProfessor professor;

  /// Contato pedido: o disco passa para o tom de pendente.
  final bool requested;
  final double safeTop;

  /// Folga lateral da coluna de leitura em tela larga.
  final double inset;
  final VoidCallback onBack;

  @override
  double get minExtent => safeTop + barHeight;

  @override
  double get maxExtent => minExtent + travel;

  @override
  final OverScrollHeaderStretchConfiguration stretchConfiguration =
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scrolled = shrinkOffset.clamp(0.0, travel);
    return LayoutBuilder(
      builder: (_, box) => _Cover(
        professor: professor,
        requested: requested,
        safeTop: safeTop,
        inset: inset,
        width: box.maxWidth - inset * 2,
        scrolled: scrolled,
        pull: math.max(0, box.maxHeight - (maxExtent - scrolled)),
        onBack: onBack,
      ),
    );
  }

  @override
  bool shouldRebuild(ProfessorProfileCoverDelegate old) =>
      old.professor != professor ||
      old.requested != requested ||
      old.safeTop != safeTop ||
      old.inset != inset;
}

/// Trecho [a]–[b] de [v] em 0–1.
double _span(double v, double a, double b) =>
    ((v - a) / (b - a)).clamp(0.0, 1.0);

double _mix(double a, double b, double t) => lerpDouble(a, b, t)!;

class _Cover extends StatefulWidget {
  const _Cover({
    required this.professor,
    required this.requested,
    required this.safeTop,
    required this.inset,
    required this.width,
    required this.scrolled,
    required this.pull,
    required this.onBack,
  });

  final PublicProfessor professor;
  final bool requested;
  final double safeTop;
  final double inset;
  final double width;
  final double scrolled;
  final double pull;
  final VoidCallback onBack;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  // As medidas verticais vêm do desenho, feito com 47 de área segura; `_y`
  // leva cada uma para a área segura do aparelho.
  static const double _designSafeTop = 47;
  static const double _disc = 340;
  static const double _avatar = 36;
  static const double _nameSize = 64;
  static const double _barNameSize = 17;
  static const double _barNameX = 118;
  static const double _ratingSize = 92;

  // O `letterSpacing` negativo puxa a primeira letra para fora da margem por
  // metade dele. Estes dois devolvem nome e nota à margem do desenho.
  static const double _nameInk = 0.05 * _nameSize / 2;
  static const double _ratingInk = 11;
  static const double _barRatingSize = 16;

  /// Larguras das linhas do nome em 64 px e do espaço entre elas: medidas
  /// uma vez por nome, não a cada quadro da rolagem.
  late double _firstWidth;
  late double _restWidth;
  late double _spaceWidth;
  late ({String first, String rest}) _name;

  PublicProfessor get _p => widget.professor;
  double get _st => widget.scrolled;
  double get _pull => widget.pull;
  double get _w => widget.width;

  @override
  void initState() {
    super.initState();
    _measureName();
  }

  @override
  void didUpdateWidget(_Cover old) {
    super.didUpdateWidget(old);
    if (old.professor.name != _p.name) _measureName();
  }

  void _measureName() {
    double widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: _nameStyle(_nameSize, null)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    _name = professorNameLines(_p.name);
    _firstWidth = widthOf(_name.first);
    _restWidth = _name.rest.isEmpty ? 0 : widthOf(_name.rest);
    _spaceWidth = _name.rest.isEmpty
        ? 0
        : widthOf('${_name.first} ${_name.rest}') - _firstWidth - _restWidth;
  }

  static TextStyle _nameStyle(double size, Color? color) =>
      ProfessorProfileStyle.text(
        size,
        line: size,
        weight: FontWeight.w800,
        spacing: -0.05 * size,
        color: color ?? AppColors.black,
      ).copyWith(wordSpacing: 0.08 * size);

  double _y(double design) => design + widget.safeTop - _designSafeTop;

  /// Peça posicionada por translação e escala a partir do canto.
  Widget _at(double x, double y, double scale, Widget child) => Positioned(
    left: 0,
    top: 0,
    child: IgnorePointer(
      child: Transform(
        transform: Matrix4.identity()
          ..translateByDouble(x, y, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1),
        child: child,
      ),
    ),
  );

  /// Peça que só existe na capa aberta: sobe com a lista e some.
  Widget _flow({
    required double left,
    required double top,
    required double opacity,
    required Widget child,
    double? maxWidth,
  }) => Positioned(
    left: left,
    top: top + _pull - _st,
    width: maxWidth,
    child: IgnorePointer(
      child: Opacity(opacity: opacity, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = _mix(32, 0, _span(_st, 238, 356));
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
      child: ColoredBox(
        color: colors.surfaceRaised,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.inset),
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                ..._discLayers(colors),
                ..._nameLayers(colors),
                ..._ratingLayers(colors),
                Positioned(
                  left: 16,
                  top: _y(54),
                  child: RankingPressable(
                    semanticLabel: 'Voltar',
                    onTap: widget.onBack,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        // Opaco: em tela estreita o disco passa por baixo.
                        color: Color.alphaBlend(
                          ProfessorLinksStyle.line(colors),
                          colors.surfaceRaised,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 22,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── disco ──────────────────────────────────────────────────────────────

  List<Widget> _discLayers(AppThemeColors colors) {
    final t = _span(_st, 0, 140);
    final size = _mix(_disc, _avatar, t) + _pull * _disc / 420;
    final center = Offset(
      _mix(_w - 132, 90, t),
      _y(_mix(104, 76, t)) + _pull * 0.5,
    );
    final url = _p.photoUrl?.trim() ?? '';
    final target = math.max(size, 44.0);
    return [
      Positioned(
        left: center.dx - _disc / 2,
        top: center.dy - _disc / 2,
        width: _disc,
        height: _disc,
        child: Transform.scale(
          scale: size / _disc,
          child: _DiscFace(
            initials: arenaClassInitials(_p.name),
            photoUrl: url.isEmpty ? null : url,
            pending: widget.requested,
            veil: 1 - t,
          ),
        ),
      ),
      if (url.isNotEmpty)
        Positioned(
          left: center.dx - target / 2,
          top: center.dy - target / 2,
          width: target,
          height: target,
          child: Semantics(
            container: true,
            button: true,
            label: 'Ver foto de ${_p.name}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openProfilePhotoViewer(
                context,
                photoUrls: [url],
                name: _p.name,
                role: 'Professor',
              ),
            ),
          ),
        ),
    ];
  }

  // ── nome, selo e modalidades ───────────────────────────────────────────

  List<Widget> _nameLayers(AppThemeColors colors) {
    final t = _span(_st, 0, 180);
    final hasRest = _name.rest.isNotEmpty;
    final fit = _w - 40;
    // Nome comprido encolhe por linha, até caber; o bloco fica apoiado na
    // linha de modalidades.
    final openFirst = math.min(1.0, fit / _firstWidth);
    final openRest = hasRest ? math.min(1.0, fit / _restWidth) : 0.0;
    final openTop = 322 - _nameSize * (openFirst + openRest);

    const barScale = _barNameSize / _nameSize;
    final sFirst = _mix(openFirst, barScale, t);
    final sRest = _mix(openRest, barScale, t);

    final sub = _p.isMyProfessor
        ? 'É seu professor'
        : (_p.modalities.isEmpty ? '' : _p.modalities.first);
    final barTop = sub.isEmpty ? 67.0 : 58.0;
    final x = _mix(20, _barNameX, _span(t, 0, 0.78));
    final y = _y(_mix(openTop, barTop, t)) + _pull;
    // O sobrenome anda para o lado antes de subir: nunca cruza o nome.
    final aside = _span(t, 0.35, 0.78);
    final rise = _span(t, 0.78, 1);

    final barWidth = _w - _barNameX - (_p.rating == null ? 20 : 84);
    final overflows =
        (_firstWidth + _spaceWidth + _restWidth) * barScale > barWidth;
    // Na barra entra o nome numa linha só, com reticências se não couber: aí
    // a troca é um esmaecer; quando cabe, as duas versões coincidem.
    final bar = overflows ? _span(t, 0.88, 1) : (t >= 1 ? 1.0 : 0.0);
    final nameStyle = _nameStyle(_nameSize, colors.onSurface);

    final meta = [
      ..._p.modalities.take(2),
      if (_p.since != null) professorSinceLabel(_p.since!),
    ].where((s) => s.isNotEmpty).join(' · ');

    return [
      if (_p.isMyProfessor)
        _flow(
          left: 20,
          top: _y(openTop - 34),
          opacity: 1 - _span(_st, 8, 45),
          child: const _MineTag(key: Key('professor-profile-mine')),
        ),
      if (bar < 1) ...[
        _at(
          x + _nameInk * sFirst,
          y,
          sFirst,
          Opacity(
            opacity: 1 - bar,
            child: Semantics(
              header: true,
              label: _p.name,
              excludeSemantics: true,
              child: Text(
                _name.first,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: nameStyle,
              ),
            ),
          ),
        ),
        if (hasRest)
          _at(
            x +
                _nameInk * sRest +
                (_firstWidth * sFirst + _spaceWidth * sRest) * aside,
            y + _nameSize * sFirst * (1 - rise),
            sRest,
            Opacity(
              opacity: 1 - bar,
              child: ExcludeSemantics(
                child: Text(
                  _name.rest,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: nameStyle,
                ),
              ),
            ),
          ),
      ],
      if (bar > 0)
        Positioned(
          left: _barNameX + _nameInk * barScale,
          top: _y(barTop),
          width: barWidth,
          child: IgnorePointer(
            child: Opacity(
              opacity: bar,
              child: Semantics(
                header: true,
                child: Text(
                  _p.name,
                  key: const Key('professor-profile-bar-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: _nameStyle(_barNameSize, colors.onSurface),
                ),
              ),
            ),
          ),
        ),
      if (sub.isNotEmpty)
        Positioned(
          left: _barNameX,
          top: _y(78),
          width: barWidth,
          child: IgnorePointer(
            child: Opacity(
              opacity: _span(t, 0.94, 1),
              child: Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProfessorProfileStyle.text(
                  12,
                  line: 16,
                  weight: FontWeight.w700,
                  color: _p.isMyProfessor
                      ? colors.win
                      : ProfessorProfileStyle.support(colors),
                ),
              ),
            ),
          ),
        ),
      if (meta.isNotEmpty)
        _flow(
          left: 20,
          top: _y(333),
          maxWidth: fit,
          opacity: 1 - _span(_st, 140, 212),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              meta,
              style: ProfessorProfileStyle.text(
                14,
                line: 19,
                color: ProfessorProfileStyle.support(colors),
              ),
            ),
          ),
        ),
    ];
  }

  // ── nota ───────────────────────────────────────────────────────────────

  List<Widget> _ratingLayers(AppThemeColors colors) {
    const ratingKey = Key('professor-profile-rating');
    final sideOpacity = 1 - _span(_st, 60, 120);
    final rating = _p.rating;
    if (rating == null) {
      return [
        _flow(
          left: 20,
          top: _y(380),
          maxWidth: _w - 40,
          opacity: sideOpacity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Sem avaliações ainda',
              key: ratingKey,
              style: ProfessorProfileStyle.text(
                24,
                line: 30,
                weight: FontWeight.w700,
                spacing: -0.7,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
      ];
    }

    const landed = 298.0;
    final t = _span(_st, 120, landed);
    final label = professorRatingLabel(rating);
    final noun = professorRatingCountNoun(_p.ratingCount);
    return [
      Positioned(
        left: _w - 76,
        top: _y(61) + math.max(0, landed - _st),
        width: 60,
        height: 30,
        child: IgnorePointer(
          child: Opacity(
            opacity: _span(_st, 262, landed),
            child: DecoratedBox(
              key: const Key('professor-profile-bar-rating'),
              decoration: ShapeDecoration(
                color: colors.onSurface.withValues(alpha: 0.10),
                shape: const StadiumBorder(),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // Um número só: o da capa é o mesmo que encolhe e pousa no selo.
      _at(
        _mix(14, _w - 49, _span(_st, 120, 265)) +
            _ratingInk * _mix(1, _barRatingSize / _ratingSize, t),
        _y(370 - math.min(_st, landed) + _mix(0, -2, t)) + _pull,
        _mix(1, _barRatingSize / _ratingSize, t),
        Semantics(
          label: 'Nota $label, ${_p.ratingCount} $noun',
          excludeSemantics: true,
          child: Text.rich(
            _tightDecimal(label),
            key: ratingKey,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: ProfessorProfileStyle.number(
              _ratingSize,
              line: 70,
              spacing: -6,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
      _flow(
        left: 156,
        top: _y(380),
        maxWidth: _w - 156 - 20,
        opacity: sideOpacity,
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${_p.ratingCount}',
                    style: ProfessorProfileStyle.number(
                      22,
                      line: 26,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
              Text(
                noun,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProfessorProfileStyle.text(
                  13,
                  line: 18,
                  color: ProfessorProfileStyle.support(colors),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// Na monoespaçada a vírgula ocupa a largura de um algarismo; no corpo
  /// gigante ela é apertada entre os dois.
  static TextSpan _tightDecimal(String label) {
    final comma = label.indexOf(',');
    if (comma < 1) return TextSpan(text: label);
    return TextSpan(
      children: [
        TextSpan(text: label.substring(0, comma - 1)),
        TextSpan(
          text: label.substring(comma - 1, comma),
          style: const TextStyle(letterSpacing: -2 * _ratingInk),
        ),
        const TextSpan(text: ',', style: TextStyle(letterSpacing: -19)),
        TextSpan(text: label.substring(comma + 1)),
      ],
    );
  }
}

/// Disco da capa: a foto do professor, ou as iniciais gigantes.
class _DiscFace extends StatelessWidget {
  const _DiscFace({
    required this.initials,
    required this.photoUrl,
    required this.pending,
    required this.veil,
  });

  final String initials;
  final String? photoUrl;
  final bool pending;

  /// 1 na capa aberta, 0 no avatar da barra.
  final double veil;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 500);
    final face = ExcludeSemantics(
      child: AnimatedDefaultTextStyle(
        duration: duration,
        style: ProfessorProfileStyle.text(
          142,
          line: 142,
          weight: FontWeight.w800,
          spacing: -7,
          color: pending ? colors.pending : colors.invite,
        ),
        child: Center(
          child: Text(
            initials,
            softWrap: false,
            textScaler: TextScaler.noScaling,
          ),
        ),
      ),
    );
    final disc = AnimatedContainer(
      duration: duration,
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: pending
            ? AppColors.pending.withValues(alpha: 0.18)
            : AppColors.invite.withValues(alpha: 0.20),
      ),
      child: face,
    );
    final url = photoUrl;
    if (url == null) return disc;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => disc,
      // O véu fica fora do recorte: tem a cor da capa, então some fora do
      // disco e não deixa um fio na borda da foto.
      frameBuilder: (_, image, frame, sync) => frame == null && !sync
          ? disc
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(gradient: _veil(colors.surfaceRaised)),
              child: ClipOval(child: image),
            ),
    );
  }

  /// Véu da cor da capa na metade de baixo da foto, onde o nome passa.
  LinearGradient _veil(Color surface) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: const [0.45, 0.78, 1],
    colors: [
      surface.withValues(alpha: 0),
      surface.withValues(alpha: 0.80 * veil),
      surface.withValues(alpha: veil),
    ],
  );
}

/// "É seu professor", acima do nome.
class _MineTag extends StatelessWidget {
  const _MineTag({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.fromLTRB(9, 0, 13, 0),
      decoration: ShapeDecoration(
        color: Color.alphaBlend(
          AppColors.win.withValues(alpha: 0.18),
          colors.surfaceRaised,
        ),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 18, color: colors.win),
          const SizedBox(width: 5),
          Text(
            'É seu professor',
            style: ProfessorProfileStyle.text(
              13,
              line: 17,
              weight: FontWeight.w800,
              spacing: -0.1,
              color: colors.win,
            ),
          ),
        ],
      ),
    );
  }
}
