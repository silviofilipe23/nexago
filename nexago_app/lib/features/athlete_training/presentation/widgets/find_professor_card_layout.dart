import 'dart:math' as math;

/// O que cabe na carta, já com a escala de fonte do sistema.
///
/// Alta: o desenho completo, com a nota gigante. Compacta ([compact]): a nota
/// vai para a linha do vínculo e, faltando altura, saem as modalidades, os
/// fatos viram uma linha só e o nome também. Os botões não entram na conta do
/// corte: ficam sempre inteiros no pé.
class FindProfessorCardLayout {
  const FindProfessorCardLayout._({
    required this.scale,
    required this.discScale,
    required this.compact,
    required this.contentHeight,
    this.top = 20,
    this.discShift = 0,
    this.nameScale = 1,
    this.nameReserve = 0,
    this.nameInOneLine = false,
    this.modalities = true,
    this.facts = FindProfessorFacts.columns,
    this.actions = true,
  });

  factory FindProfessorCardLayout.of({
    required double width,
    required double height,
    required double textScale,
    required bool rated,
    required int nameLines,
    required bool hasModalities,
    required bool hasFacts,
  }) {
    final k = math.min(width / 330, height / 562).clamp(0.62, 1.25).toDouble();
    final s = textScale;
    final link = 18 * s;
    final modalities = hasModalities ? 7 + 19 * s : 0.0;
    final columns = hasFacts ? 15 + 49 * s : 0.0;

    final tallContent = height - tallFooter;
    final ratingBottom = tallContent -
        columns -
        modalities -
        46 * k * nameLines -
        ratingGap(rated: rated) * k;
    // Avaliações empilhadas à direita ou, sem nota, as duas linhas do aviso.
    final beside = rated ? 22 + 38 * s : 58 * s;
    final discScale = math.min(
      k,
      (ratingBottom - beside - clearance) / _initialsBottom,
    );
    final ratingHeight = ratingBottom - 20 - link - clearance;
    if (ratingHeight >= 0.7 * 112 * k && discScale >= 0.85 * k) {
      return FindProfessorCardLayout._(
        scale: k,
        discScale: discScale,
        compact: false,
        contentHeight: tallContent,
        nameScale: k,
      );
    }

    final actions = height >= _minHeightWithActions;
    final content = height - (actions ? compactFooter : 12);
    final fixed = 14 + link + 4;
    final name = 46 * k * nameLines;
    final line = hasFacts ? 4 + 16 * s : 0.0;
    final options = [
      (name + modalities + columns, true, FindProfessorFacts.columns, false),
      (name + columns, false, FindProfessorFacts.columns, false),
      (name + line, false, FindProfessorFacts.line, false),
      (_singleLineName + line, false, FindProfessorFacts.line, true),
      (_singleLineName, false, FindProfessorFacts.none, true),
    ];
    final (used, showModalities, facts, oneLine) = options.firstWhere(
      (o) => fixed + o.$1 <= content,
      orElse: () => options.last,
    );
    final spare = math.max(0.0, content - fixed - used);
    final top = 14.0 + math.min(6.0, spare);
    // A nota pequena fica na linha do vínculo: as iniciais começam abaixo.
    final discShift = math.max(0.0, top + link + clearance - _initialsTop * k);
    final initials = _initialsBottom * k + discShift + clearance;
    final nameHeight = oneLine ? _singleLineName : name;
    final nameBottom = content - (used - nameHeight);
    // Sobrando altura abaixo das iniciais, o nome cresce até o do desenho.
    final double nameScale = oneLine
        ? _singleLineName / 46
        : ((nameBottom - initials) / (46 * nameLines))
            .clamp(k, math.max(k, 1.0));
    final nameTop = nameBottom - 46 * nameScale * (oneLine ? 1 : nameLines);
    return FindProfessorCardLayout._(
      scale: k,
      discScale: k,
      compact: true,
      contentHeight: math.max(content, fixed + used),
      top: top,
      discShift: discShift,
      nameScale: nameScale,
      nameReserve: nameTop < initials ? 175 * k - 12 : 0,
      nameInOneLine: oneLine,
      modalities: showModalities,
      facts: facts,
      actions: actions,
    );
  }

  final double scale;

  /// Pode ficar um pouco menor que [scale] para as iniciais não encostarem
  /// nas avaliações.
  final double discScale;

  /// Quanto o disco desce na carta compacta.
  final double discShift;
  final bool compact;

  /// Altura do conteúdo acima dos botões; maior que a disponível, ele rola.
  final double contentHeight;
  final double top;
  final double nameScale;

  /// Largura à direita que o nome deixa livre para as iniciais do disco.
  final double nameReserve;
  final bool nameInOneLine;
  final bool modalities;
  final FindProfessorFacts facts;

  /// Falso só quando não sobra altura nem para o nome (celular deitado com o
  /// teclado aberto).
  final bool actions;

  double get footer => compact ? (actions ? compactFooter : 12) : tallFooter;

  /// Botões (56), a margem de baixo (14) e o respiro até o conteúdo.
  static const double tallFooter = 86;
  static const double compactFooter = 82;

  /// Folga mínima entre a nota, o vínculo e as iniciais.
  static const double clearance = 8;

  /// Onde as iniciais do disco começam e terminam, em escala 1.
  static const double _initialsTop = 60;
  static const double _initialsBottom = 124;
  static const double _singleLineName = 28;
  static const double _minHeightWithActions = 150;

  static double ratingGap({required bool rated}) => rated ? 38 : 16;
}

/// Como a carta mostra arena e preço.
enum FindProfessorFacts { columns, line, none }
