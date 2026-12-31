import 'dart:ui';

/// Lê o `d` de um traço SVG: M, L, H, V, C, Q, A e Z, absolutos ou relativos.
///
/// Só para os traços fixos deste desenho; o resultado deve ser guardado.
Path credentialPath(String data) => _PathReader(data).read();

class _PathReader {
  _PathReader(String data)
    : _tokens = _token.allMatches(data).map((m) => m[0]!).toList();

  static final _token = RegExp(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)');
  static final _letter = RegExp(r'[A-Za-z]');

  final List<String> _tokens;
  final Path _path = Path();
  int _index = 0;
  Offset _at = Offset.zero;
  Offset _start = Offset.zero;
  bool _isRelative = false;

  Path read() {
    var command = 'M';
    while (_index < _tokens.length) {
      if (_letter.hasMatch(_tokens[_index])) {
        command = _tokens[_index++];
      } else if (command == 'M' || command == 'm') {
        // Pares a mais depois de um M são linhas.
        command = command == 'M' ? 'L' : 'l';
      }
      _isRelative = command == command.toLowerCase();
      _apply(command.toUpperCase());
    }
    return _path;
  }

  void _apply(String command) {
    switch (command) {
      case 'M':
        _at = _start = _point();
        _path.moveTo(_at.dx, _at.dy);
      case 'L':
        _lineTo(_point());
      case 'H':
        _lineTo(Offset(_number() + (_isRelative ? _at.dx : 0), _at.dy));
      case 'V':
        _lineTo(Offset(_at.dx, _number() + (_isRelative ? _at.dy : 0)));
      case 'C':
        final (a, b, end) = (_point(), _point(), _point());
        _path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
        _at = end;
      case 'Q':
        final (a, end) = (_point(), _point());
        _path.quadraticBezierTo(a.dx, a.dy, end.dx, end.dy);
        _at = end;
      case 'A':
        _arc();
      case 'Z':
        _path.close();
        _at = _start;
      default:
        throw FormatException('Traço não suportado: $command');
    }
  }

  void _arc() {
    final radius = Radius.elliptical(_number(), _number());
    final rotation = _number();
    final isLarge = _number() == 1;
    final isClockwise = _number() == 1;
    final end = _point();
    _path.arcToPoint(
      end,
      radius: radius,
      rotation: rotation,
      largeArc: isLarge,
      clockwise: isClockwise,
    );
    _at = end;
  }

  void _lineTo(Offset to) {
    _path.lineTo(to.dx, to.dy);
    _at = to;
  }

  double _number() => double.parse(_tokens[_index++]);

  Offset _point() {
    final point = Offset(_number(), _number());
    return _isRelative ? point + _at : point;
  }
}
