import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';

/// Desenhos da tela "Adicionar treino" (O3): os pôsteres dos cartões e os
/// ícones de traço. Os caminhos são os do desenho aprovado, na mesma sintaxe
/// do SVG, para conferir lado a lado.

/// Tinta dos desenhos e do texto sobre os cartões coloridos.
const Color trainingAddInk = ProfessorLinksStyle.onBrand;

enum TrainingAddArt { envelope, mail, whistle, net, stairs }

/// Pôster de um cartão. [bounce] vai de 0 a 1 a cada quique da bola.
class TrainingAddPoster extends StatelessWidget {
  const TrainingAddPoster({
    super.key,
    required this.art,
    required this.color,
    required this.bounce,
  });

  final TrainingAddArt art;
  final Color color;
  final Animation<double> bounce;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _PosterPainter(art: art, color: color, bounce: bounce),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// Janela do desenho: [box] é o quadro inteiro (como no protótipo) e
/// [minTop]/[minHeight] o miolo que não pode ser cortado num pôster baixo.
typedef _Frame = ({Rect box, double minTop, double minHeight});

class _PosterPainter extends CustomPainter {
  _PosterPainter({required this.art, required this.color, required this.bounce})
    : super(repaint: bounce);

  final TrainingAddArt art;
  final Color color;
  final Animation<double> bounce;

  _Frame get _frame => switch (art) {
    TrainingAddArt.envelope => (
      box: const Rect.fromLTWH(0, 0, 326, 216),
      minTop: 10,
      minHeight: 202,
    ),
    TrainingAddArt.mail => (
      box: const Rect.fromLTWH(0, -20, 326, 298),
      minTop: 40,
      minHeight: 170,
    ),
    TrainingAddArt.whistle => (
      box: const Rect.fromLTWH(0, -20, 326, 298),
      minTop: 14,
      minHeight: 230,
    ),
    TrainingAddArt.net => (
      box: const Rect.fromLTWH(0, -20, 326, 298),
      minTop: 2,
      minHeight: 244,
    ),
    TrainingAddArt.stairs => (
      box: const Rect.fromLTWH(0, -20, 326, 298),
      minTop: 20,
      minHeight: 196,
    ),
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(color, BlendMode.src);

    // Pôster baixo corta primeiro o respiro e só depois encolhe o desenho;
    // pôster alto centraliza (o que toca a borda é prolongado).
    final f = _frame;
    final scale = math.min(size.width / f.box.width, size.height / f.minHeight);
    final visible = size.height / scale;
    final double top;
    if (visible >= f.box.height) {
      top = f.box.top - (visible - f.box.height) / 2;
    } else {
      final t = (visible - f.minHeight) / (f.box.height - f.minHeight);
      top = f.minTop + (f.box.top - f.minTop) * t;
    }
    canvas
      ..translate((size.width - f.box.width * scale) / 2, 0)
      ..scale(scale)
      ..translate(0, -top);

    switch (art) {
      case TrainingAddArt.envelope:
        _envelope(canvas);
      case TrainingAddArt.mail:
        _mail(canvas);
      case TrainingAddArt.whistle:
        _whistle(canvas);
      case TrainingAddArt.net:
        _net(canvas);
      case TrainingAddArt.stairs:
        _stairs(canvas);
    }
  }

  void _envelope(Canvas c) {
    c.drawPath(_P.envelopeFlap, _stroke(5));
    _ball(c, const Offset(163, 72));
    c
      ..drawPath(_P.envelopeBody, Paint()..color = color)
      ..drawPath(_P.envelopeBody, _stroke(5))
      ..drawPath(_P.envelopeFolds, _stroke(5))
      ..drawPath(_P.envelopeRays, _stroke(5));
  }

  void _mail(Canvas c) {
    c
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(58, 54, 210, 142),
          const Radius.circular(18),
        ),
        _stroke(5),
      )
      ..drawPath(_P.mailFolds, _stroke(5));
    _ball(c, const Offset(163, 138));
    c.drawPath(_P.mailSpeed, _stroke(5));
  }

  void _whistle(Canvas c) {
    c
      ..drawPath(_P.whistleRope, _stroke(5))
      ..drawCircle(const Offset(72, 160), 11, _stroke(5))
      ..drawPath(_P.whistleBody, Paint()..color = trainingAddInk)
      ..drawPath(_P.whistleBody, _stroke(5))
      ..drawPath(_P.whistleSlot, _stroke(12)..color = color);
    _ball(c, const Offset(142, 162));
    c.drawPath(_P.whistleRays, _stroke(5));
  }

  void _net(Canvas c) {
    c
      ..drawPath(_P.netSand, _stroke(5))
      ..drawPath(_P.netPosts, _stroke(9))
      ..drawPath(_P.netTapes, _stroke(7))
      ..drawPath(_P.netMesh, _stroke(3))
      ..drawPath(_P.netTrail, _stroke(5));
    _ball(c, const Offset(194, 60));
  }

  void _stairs(Canvas c) {
    c
      ..drawPath(_P.stairs, Paint()..color = trainingAddInk)
      ..drawPath(_P.stairs, _stroke(5))
      ..drawPath(_P.stairsTrail, _stroke(5));
    _ball(c, const Offset(262, 77));
  }

  void _ball(Canvas c, Offset center) {
    final (dy, sx, sy) = _bounceAt(bounce.value);
    c
      ..save()
      // A bola amassa contra o chão dela, não contra o centro.
      ..translate(center.dx, center.dy + 46 + dy)
      ..scale(sx, sy)
      ..translate(0, -46)
      ..drawCircle(Offset.zero, 46, Paint()..color = AppColors.onSurface)
      ..drawCircle(Offset.zero, 46, _stroke(5))
      ..scale(1.15);
    _ballSeams(c, _stroke(3.5));
    c.restore();
  }

  @override
  bool shouldRepaint(_PosterPainter old) =>
      old.art != art || old.color != color || old.bounce != bounce;
}

/// Deslocamento e escala (x, y) da bola no instante [t] do quique.
(double, double, double) _bounceAt(double t) {
  const stops = [
    (0.0, 0.0, 1.0, 1.0),
    (0.30, -22.0, 1.0, 1.0),
    (0.58, 0.0, 1.0, 1.0),
    (0.64, 0.0, 1.06, 0.93),
    (0.80, -6.0, 1.0, 1.0),
    (1.0, 0.0, 1.0, 1.0),
  ];
  if (t <= 0 || t >= 1) return (0, 1, 1);
  var i = 0;
  while (t > stops[i + 1].$1) {
    i++;
  }
  final (t0, d0, x0, y0) = stops[i];
  final (t1, d1, x1, y1) = stops[i + 1];
  final k = Curves.easeInOut.transform((t - t0) / (t1 - t0));
  return (d0 + (d1 - d0) * k, x0 + (x1 - x0) * k, y0 + (y1 - y0) * k);
}

Paint _stroke(double width, [Color color = trainingAddInk]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = color;

void _ballSeams(Canvas c, Paint paint) {
  for (var i = 0; i < 3; i++) {
    c
      ..drawPath(_P.ballSeam, paint)
      ..rotate(2 * math.pi / 3);
  }
}

/// A chave com a bola na ponta ("Sem código?"), 104×36.
class TrainingAddKeyMark extends StatelessWidget {
  const TrainingAddKeyMark({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size(104, 36), painter: _KeyPainter(color)),
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawCircle(const Offset(18, 18), 16, _stroke(2.4, color))
      ..drawPath(_P.keyShaft, _stroke(2.4, color))
      ..save()
      ..translate(18, 18)
      ..scale(.4);
    _ballSeams(canvas, _stroke(4.5, color));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.color != color;
}

/// Ícones de traço da tela, num quadro de 24×24.
enum TrainingAddGlyph {
  back(2.2),
  close(2.4),
  arrow(2.6),
  check(2.6),
  search(2),
  calendar(2),
  card(2),
  repeat(2),
  people(2),
  levels(2),
  key(2);

  const TrainingAddGlyph(this.strokeWidth);

  final double strokeWidth;
}

class TrainingAddIcon extends StatelessWidget {
  const TrainingAddIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = 24,
  });

  final TrainingAddGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(glyph, color),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final TrainingAddGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(_P.glyphs[glyph]!, _stroke(glyph.strokeWidth, color));
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

/// Caminhos prontos (montados uma vez só).
abstract final class _P {
  static final ballSeam = _svg(
    'M0 0C2-16 10-28 24-32M-21.5 3.7C-20-14-14-30-3-40',
  );

  static final envelopeFlap = _svg('M76 104L163 40l87 64');
  static final envelopeBody = _svg(
    'M76 104l74 50q13 9 26 0l74-50v82q0 16-16 16H92q-16 0-16-16z',
  );
  static final envelopeFolds = _svg('M82 197l52-50M244 197l-52-50');
  static final envelopeRays = _svg(
    'M88 44L70 30M238 44l18-14M64 74H44M262 74h20',
  );

  static final mailFolds = _svg(
    'M62 62l88 66q13 10 26 0l88-66M64 190l62-62M262 190l-62-62',
  );
  static final mailSpeed = _svg('M22 96h16M12 126h26M22 156h16');

  // O "l" do fim prolonga a corda para o pôster mais alto que o desenho.
  static final whistleRope = _svg(
    'M66 158C22 150 8 104 34 74S92 22 72-30l-77-200',
  );
  static final whistleBody = _svg(
    'M142 88h136q8 0 8 8v36q0 8-8 8h-68.5A72 72 0 1 1 142 88z',
  );
  static final whistleSlot = _svg('M172 106h34');
  static final whistleRays = _svg('M196 62l8-26M230 60l22-22M168 58l-4-24');

  // A areia começa e termina fora do quadro: no cartão largo ela continua.
  static final netSand = _svg(
    'M-306 240c100-14 200 28 300-4c50-14 92 8 146-2s110-14 192 2'
    'c82 16 200 4 300 0M34 260h44M196 256h72',
  );
  static final netPosts = _svg('M44 226V92M286 222V108');
  static final netTapes = _svg('M44 100l242 16M44 164l242 0');
  static final netMesh = _svg(
    'M44 121l242 11M44 142l242 6M74 102v62M104 104v60M134 106v58'
    'M164 108v56M194 110v54M224 112v52M254 114v50',
  );
  static final netTrail = _dashed(_svg('M52 66C76 34 110 22 138 26'));

  static final stairs = _svg('M-600 230H76V196H158V160H240V126H930V900H-600z');
  static final stairsTrail = _dashed(
    _svg(
      'M22 184c6-34 24-46 38-46s26 12 34 38M108 150c6-34 22-46 36-46s24 10 '
      '32 30',
    ),
  );

  static final keyShaft = _svg('M34 18h66M80 18v9M91 18v12');

  static final glyphs = <TrainingAddGlyph, Path>{
    TrainingAddGlyph.back: _svg('M15 5l-7 7 7 7'),
    TrainingAddGlyph.close: _svg('M6 6l12 12M18 6L6 18'),
    TrainingAddGlyph.arrow: _svg('M5 12h14M13 6l6 6-6 6'),
    TrainingAddGlyph.check: _svg('M5 12.5l4.5 4.5L19 7.5'),
    TrainingAddGlyph.search: _svg('M15.5 15.5L20.5 20.5')
      ..addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6.5)),
    TrainingAddGlyph.calendar: _svg('M3.5 10h17M8 3v4M16 3v4')
      ..addRRect(_rrect(3.5, 5, 17, 15.5, 3)),
    TrainingAddGlyph.card: _svg('M3 10.5h18M7 15.5h3')
      ..addRRect(_rrect(3, 6, 18, 13.5, 3)),
    TrainingAddGlyph.repeat: _svg(
      'M4 11a8 8 0 0 1 14-4.5L20 9M20 4v5h-5M20 13a8 8 0 0 1-14 4.5L4 15'
      'M4 20v-5h5',
    ),
    TrainingAddGlyph.people: _svg(
      'M3 19.5c0-3.5 2.5-5.5 6-5.5s6 2 6 5.5M15.5 5.3a3.5 3.5 0 0 1 0 6.4'
      'M17.5 14.5c2.2.7 3.5 2.5 3.5 5',
    )..addOval(Rect.fromCircle(center: const Offset(9, 8.5), radius: 3.5)),
    TrainingAddGlyph.levels: _svg('M4 20v-5M10 20v-9M16 20V7M21 20V3.5'),
    TrainingAddGlyph.key: _svg('M11.3 12.2L20 3.5M16 7.5l3 3')
      ..addOval(Rect.fromCircle(center: const Offset(8, 15.5), radius: 4.5)),
  };

  static RRect _rrect(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
}

final _tokens = RegExp(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)');
final _letter = RegExp('[A-Za-z]');

/// Lê o `d` de um `<path>` (M L H V C S Q A Z, absolutos e relativos; o arco
/// só circular): o que os desenhos desta tela usam.
Path _svg(String d) {
  final tokens = [for (final m in _tokens.allMatches(d)) m[0]!];
  final path = Path();
  var i = 0;
  var x = 0.0, y = 0.0; // ponto atual
  var startX = 0.0, startY = 0.0; // início do traço (Z)
  var controlX = 0.0, controlY = 0.0; // 2º controle do último C/S
  var command = '';
  double next() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (_letter.hasMatch(tokens[i])) command = tokens[i++];
    final op = command.toUpperCase();
    final relative = command != op;
    final ox = relative ? x : 0.0, oy = relative ? y : 0.0;
    var curve = false;
    switch (op) {
      case 'M':
        x = ox + next();
        y = oy + next();
        startX = x;
        startY = y;
        path.moveTo(x, y);
        command = relative ? 'l' : 'L';
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
      case 'C' || 'S':
        final x1 = op == 'C' ? ox + next() : 2 * x - controlX;
        final y1 = op == 'C' ? oy + next() : 2 * y - controlY;
        controlX = ox + next();
        controlY = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, controlX, controlY, x, y);
        curve = true;
      case 'Q':
        final x1 = ox + next(), y1 = oy + next();
        x = ox + next();
        y = oy + next();
        path.quadraticBezierTo(x1, y1, x, y);
      case 'A':
        final radius = next();
        i += 2; // raio y e rotação: o arco é sempre de círculo
        final large = next() == 1, sweep = next() == 1;
        x = ox + next();
        y = oy + next();
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.circular(radius),
          largeArc: large,
          clockwise: sweep,
        );
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Comando de caminho desconhecido: $command', d);
    }
    if (!curve) {
      controlX = x;
      controlY = y;
    }
  }
  return path;
}

/// Tracejado `2 13` (com ponta redonda, vira pontinhos).
Path _dashed(Path source) {
  final out = Path();
  for (final PathMetric m in source.computeMetrics()) {
    for (var at = 0.0; at < m.length; at += 15) {
      out.addPath(m.extractPath(at, at + 2), Offset.zero);
    }
  }
  return out;
}
