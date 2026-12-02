import '../../../core/sports/sport_catalog.dart';
import 'year_recap.dart';

/// As telas da retrospectiva, na ordem em que passam.
enum YearRecapSlide {
  opening,
  time,
  arena,
  tournaments,
  matches,
  partner,
  rival,
  evolution,
  style,
  summary,
}

/// Telas que este atleta vê: as de seção sem dado ficam de fora. Sem
/// atividade nenhuma no ano, a lista vem vazia e a página mostra o aviso.
List<YearRecapSlide> yearRecapSlides(YearRecap recap) {
  if (recap.tier == YearRecapTier.empty) return const [];
  return [
    YearRecapSlide.opening,
    if (recap.time.daysPlayed > 0) YearRecapSlide.time,
    if (recap.arena != null) YearRecapSlide.arena,
    if (recap.tournaments != null) YearRecapSlide.tournaments,
    if (recap.matches != null) YearRecapSlide.matches,
    if (recap.partner != null) YearRecapSlide.partner,
    if (recap.rival != null) YearRecapSlide.rival,
    if (recap.evolution != null) YearRecapSlide.evolution,
    YearRecapSlide.style,
    YearRecapSlide.summary,
  ];
}

const List<String> kYearRecapMonthInitials = [
  'J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D', //
];

const List<String> _monthShort = [
  'JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN', //
  'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ',
];

const List<String> _monthNames = [
  'JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', //
  'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO',
];

const List<String> kYearRecapWeekdayShort = [
  'SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM', //
];

const List<String> _weekdayNames = [
  'SEGUNDA', 'TERÇA', 'QUARTA', 'QUINTA', 'SEXTA', 'SÁBADO', 'DOMINGO', //
];

String yearRecapMonthShort(int month) => _monthShort[month.clamp(0, 11)];

String yearRecapMonthName(int month) => _monthNames[month.clamp(0, 11)];

String yearRecapWeekdayName(int weekday) => _weekdayNames[weekday.clamp(0, 6)];

/// `1942` → `1.942`.
String yearRecapNumber(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

/// `+175` / `-20` / `0`.
String yearRecapSigned(int value) =>
    value > 0 ? '+${yearRecapNumber(value)}' : yearRecapNumber(value);

String yearRecapSportLabel(String profileCode) =>
    SportCatalog.byProfileCode(profileCode)?.label ?? '';

/// "1 torneio" / "9 torneios".
String yearRecapCount(int value, String singular, String plural) =>
    '${yearRecapNumber(value)} ${value == 1 ? singular : plural}';

/// Nome do estilo em duas linhas, como vai na arte.
String yearRecapStyleTitle(YearRecapStyleCode code) => switch (code) {
      YearRecapStyleCode.colecionadorDePodios => 'Pódio é\nrotina.',
      YearRecapStyleCode.maquinaDeVitorias => 'Máquina de\nvitórias.',
      YearRecapStyleCode.peNaEstrada => 'Pé na\nestrada.',
      YearRecapStyleCode.ratoDeQuadra => 'Rato de\nquadra.',
      YearRecapStyleCode.duplaFiel => 'Dupla\nfiel.',
      YearRecapStyleCode.almaDaResenha => 'Alma da\nresenha.',
    };

/// O mesmo nome numa linha só, sem o ponto ("RATO DE QUADRA").
String yearRecapStyleTag(YearRecapStyleCode code) => yearRecapStyleTitle(code)
    .replaceAll('\n', ' ')
    .replaceAll('.', '')
    .toUpperCase();

String yearRecapStyleBlurb(YearRecap recap) {
  final matches = recap.matches;
  final tournaments = recap.tournaments;
  return switch (recap.style.code) {
    YearRecapStyleCode.colecionadorDePodios =>
      'Você subiu no pódio ${tournaments?.podiums ?? 0} vezes em '
          '${recap.year}. Já pode reservar espaço na estante.',
    YearRecapStyleCode.maquinaDeVitorias =>
      'Aproveitamento de ${matches?.winRate ?? 0}% em '
          '${matches?.played ?? 0} partidas. Do outro lado da rede ninguém '
          'teve sossego.',
    YearRecapStyleCode.peNaEstrada =>
      '${tournaments?.cities ?? 0} cidades no ano. Onde tinha torneio, '
          'tinha você.',
    YearRecapStyleCode.ratoDeQuadra =>
      'Choveu, fez sol, era quinta: você estava lá. Foram '
          '${recap.time.daysPlayed} dias de jogo.',
    YearRecapStyleCode.duplaFiel =>
      'Time que ganha não se mexe: quase todo jogo do ano foi com a mesma '
          'parceria.',
    YearRecapStyleCode.almaDaResenha =>
      'Para você o jogo é ponto de encontro. A quadra fica melhor com a '
          'galera.',
  };
}

/// Texto que acompanha a imagem na folha de compartilhamento.
String yearRecapShareText(int year, String siteUrl) =>
    'Meu $year na areia pelo nexaGO. Veja o seu: $siteUrl';
