import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/time/nexago_event_timezone.dart';
import '../../../../ranking/domain/ranking_display_helpers.dart';
import '../../../domain/my_tournaments_agenda.dart';
import '../../../domain/my_tournaments_models.dart';
import 'my_tournaments_style.dart';

/// Cores do palco numa fase.
class MyTournamentsStageSkin {
  const MyTournamentsStageSkin({
    required this.background,
    required this.ink,
    required this.button,
    required this.darkStatusIcons,
  });

  final Color background;
  final Color ink;

  /// Fundo dos botões redondos de voltar e buscar.
  final Color button;

  /// Ícones escuros na barra de status (o palco cobre a área dela).
  final bool darkStatusIcons;

  static MyTournamentsStageSkin lerp(
    MyTournamentsStageSkin a,
    MyTournamentsStageSkin b,
    double t,
  ) => MyTournamentsStageSkin(
    background: Color.lerp(a.background, b.background, t)!,
    ink: Color.lerp(a.ink, b.ink, t)!,
    button: Color.lerp(a.button, b.button, t)!,
    darkStatusIcons: b.darkStatusIcons,
  );
}

/// O marco do palco: um número e/ou uma palavra apoiados na mesma linha.
/// Medidas em px do desenho, na largura cheia de 350.
class MyTournamentsStageMark {
  const MyTournamentsStageMark({
    this.number = '',
    this.word = '',
    this.wordFirst = false,
    this.numberSize = 200,
    this.wordSize = 66,
    this.gap = 21,
  });

  /// "9 dias", "Amanhã", "Hoje".
  factory MyTournamentsStageMark.countdown(int days) => switch (days) {
    <= 0 => const MyTournamentsStageMark(word: 'Hoje', wordSize: 132),
    1 => const MyTournamentsStageMark(word: 'Amanhã', wordSize: 132),
    _ => MyTournamentsStageMark(number: '$days', word: 'dias'),
  };

  final String number;
  final String word;
  final bool wordFirst;
  final double numberSize;
  final double wordSize;
  final double gap;

  /// Do topo da tinta até a linha de base.
  double get height => number.isNotEmpty ? numberSize * 0.73 : wordSize * 0.73;

  /// Quanto a tinta desce da linha de base ("j" de Hoje, "Q" de Quadra).
  double get descent =>
      number.isEmpty && RegExp('[jgpqyçQ]').hasMatch(word) ? wordSize * 0.2 : 0;

  TextStyle numberStyle(double scale, Color color) => TextStyle(
    fontFamily: 'JetBrains Mono',
    fontSize: numberSize * scale,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.06 * numberSize * scale,
    height: 1,
    color: color,
  );

  TextStyle wordStyle(double scale, Color color) => TextStyle(
    fontFamily: 'Sora',
    fontSize: wordSize * scale,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.045 * wordSize * scale,
    height: 1,
    color: color,
  );

  /// Largura em escala 1.
  double measure() => measureWord() + _gap + _width(number, numberStyle);

  /// Largura só da palavra, em escala 1.
  double measureWord() => _width(word, wordStyle);

  double get _gap => number.isNotEmpty && word.isNotEmpty ? gap : 0;

  static double _width(String text, TextStyle Function(double, Color) style) {
    if (text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style(1, Colors.black)),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// O que o palco mostra. [phase] igual = mesma cena, só com dado novo; muda a
/// fase, o palco se transforma.
sealed class MyTournamentsStageScene {
  const MyTournamentsStageScene();

  String get phase;
  MyTournamentsStageMark? get mark => null;

  /// O que o leitor de tela ouve no lugar do marco.
  String get spoken => '';

  /// Texto antes do marco (a chamada); entra na altura da faixa do marco.
  bool get hasNotice => false;

  MyTournamentsStageSkin skin(AppThemeColors colors) => MyTournamentsStageSkin(
    background: colors.mtSheet,
    ink: colors.onSurface,
    button: colors.isDark ? colors.mtSoft : colors.white,
    darkStatusIcons: !colors.isDark,
  );
}

MyTournamentsStageSkin _brandSkin(AppThemeColors colors) =>
    MyTournamentsStageSkin(
      background: colors.brand,
      ink: colors.black,
      button: colors.brandPressed,
      darkStatusIcons: true,
    );

/// Dia comum: quanto falta para o próximo torneio.
class MyTournamentsCountdownScene extends MyTournamentsStageScene {
  const MyTournamentsCountdownScene({
    required this.enrollment,
    required this.days,
    required this.onOpen,
    this.onMore,
  });

  final MyTournamentEnrollment enrollment;

  /// `null` sem data; negativo quando já passou. Nos dois casos, sem marco.
  final int? days;
  final VoidCallback onOpen;

  /// Três pontos, só quando a inscrição não aparece na lista e tem o que
  /// fazer (cancelar uma vaga na fila, por exemplo).
  final VoidCallback? onMore;

  bool get _counts => days != null && days! >= 0;

  @override
  String get phase => _counts ? 'countdown' : 'undated';

  @override
  MyTournamentsStageMark? get mark =>
      _counts ? MyTournamentsStageMark.countdown(days!) : null;

  @override
  String get spoken => switch (days) {
    final d? when d > 1 => 'Faltam $d dias',
    1 => 'Amanhã',
    0 => 'Hoje',
    _ => '',
  };

  @override
  MyTournamentsStageSkin skin(AppThemeColors colors) => _brandSkin(colors);
}

/// Dia de torneio: a próxima partida ou a chamada de quadra.
class MyTournamentsMatchScene extends MyTournamentsStageScene {
  const MyTournamentsMatchScene({
    required this.day,
    required this.onOpenMatch,
    required this.onOpenTournament,
  });

  final MyMatchDay day;
  final VoidCallback onOpenMatch;
  final VoidCallback onOpenTournament;

  /// Horário marcado, no fuso do evento; vazio sem horário.
  String get timeLabel {
    final at = day.scheduledAt;
    if (at == null) return '';
    final local = toNexagoEventLocal(at);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }

  String get notice => day.isPlaying
      ? 'Jogando agora'
      : day.isCourtCall
      ? 'Chamada agora'
      : 'Próxima partida';

  /// "Copa Verão, quartas de final".
  String get context {
    final phase = phaseInline;
    return phase.isEmpty ? day.tournamentName : '${day.tournamentName}, $phase';
  }

  /// A fase no meio de uma frase: "quartas de final", mas "Grupo B".
  String get phaseInline {
    final phase = day.phaseLabel;
    if (phase.isEmpty) return '';
    final keepsCase = phase.startsWith('Grupo ');
    return keepsCase ? phase : phase[0].toLowerCase() + phase.substring(1);
  }

  bool get isNow => day.isCourtCall || day.isPlaying;

  @override
  String get phase => isNow ? 'call' : 'nextMatch';

  @override
  bool get hasNotice => true;

  @override
  MyTournamentsStageMark get mark {
    if (!isNow) {
      return timeLabel.isEmpty
          ? const MyTournamentsStageMark(word: 'Em breve', wordSize: 84)
          : MyTournamentsStageMark(number: timeLabel, numberSize: 110);
    }
    final number = day.courtNumber;
    if (number != null) {
      return MyTournamentsStageMark(
        number: number,
        word: 'Quadra',
        wordFirst: true,
        gap: 6,
      );
    }
    return MyTournamentsStageMark(
      word: day.courtName.isEmpty ? 'Sua vez' : day.courtName,
      wordSize: 84,
    );
  }

  @override
  String get spoken => [
    notice,
    if (isNow && day.courtName.isNotEmpty) day.courtName,
    if (!isNow) timeLabel.isEmpty ? 'em breve' : 'às $timeLabel',
  ].join(', ');

  @override
  MyTournamentsStageSkin skin(AppThemeColors colors) {
    if (!isNow) return _brandSkin(colors);
    // Contraste com a tela: palco claro no escuro, escuro no claro.
    return colors.isDark
        ? MyTournamentsStageSkin(
            background: colors.onSurface,
            ink: colors.black,
            button: const Color(0xFFDFDFE4),
            darkStatusIcons: true,
          )
        : MyTournamentsStageSkin(
            background: colors.onSurface,
            ink: colors.white,
            button: const Color(0xFF3A3A3E),
            darkStatusIcons: false,
          );
  }
}

/// Histórico: os totais do atleta.
class MyTournamentsTotalsScene extends MyTournamentsStageScene {
  const MyTournamentsTotalsScene({
    required this.points,
    required this.completedCount,
    this.titles = 0,
    this.podiums = 0,
  });

  final int points;
  final int completedCount;
  final int titles;
  final int podiums;

  /// Sem ponto no ranking, o marco conta os torneios.
  bool get _byPoints => points > 0;

  String get _countWord => completedCount == 1 ? 'torneio' : 'torneios';

  @override
  String get phase => 'totals';

  @override
  MyTournamentsStageMark get mark => _byPoints
      ? MyTournamentsStageMark(
          number: formatRankingPoints(points),
          word: 'pts',
          numberSize: 104,
          wordSize: 30,
          gap: 14,
        )
      : MyTournamentsStageMark(
          number: '$completedCount',
          word: _countWord,
          numberSize: 104,
          wordSize: 38,
          gap: 14,
        );

  @override
  String get spoken => _byPoints
      ? '${formatRankingPoints(points)} pontos no ranking'
      : '$completedCount $_countWord';
}

/// Sem torneio marcado, histórico vazio, erro: um recado e, se couber, uma
/// ação.
class MyTournamentsMessageScene extends MyTournamentsStageScene {
  const MyTournamentsMessageScene({
    required this.phase,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  final String phase;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
}

class MyTournamentsLoadingScene extends MyTournamentsStageScene {
  const MyTournamentsLoadingScene();

  @override
  String get phase => 'loading';
}

class MyTournamentsSearchScene extends MyTournamentsStageScene {
  const MyTournamentsSearchScene();

  @override
  String get phase => 'search';

  @override
  MyTournamentsStageSkin skin(AppThemeColors colors) => MyTournamentsStageSkin(
    background: colors.surfaceRaised,
    ink: colors.onSurface,
    button: colors.isDark ? colors.mtSoft : colors.white,
    darkStatusIcons: !colors.isDark,
  );
}
