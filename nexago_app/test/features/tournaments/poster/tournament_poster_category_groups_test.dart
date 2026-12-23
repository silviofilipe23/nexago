// Grupos da folha "Ver todas" e da lista por horário.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_category_groups.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_category_schedule.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_category_time.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import 'tournament_poster_test_support.dart';

PosterCategory _category(
  String id, {
  PosterCategoryStanding standing = PosterCategoryStanding.open,
  PosterCategoryAction action = PosterCategoryAction.register,
  String? chip,
  String? blocked,
  String gender = 'FEMININO',
  DateTime? startsAt,
  int live = 0,
  bool playsHere = false,
  bool completed = false,
}) => PosterCategory(
  id: id,
  name: id,
  kindLine: 'Dupla · Grupos + mata-mata',
  formatLabel: 'Grupos',
  priceLabel: r'R$ 120',
  priceCaption: 'por dupla',
  spotsLabel: '4 vagas restantes',
  action: action,
  chipLabel: chip,
  blockedMessage: blocked,
  standing: standing,
  genderTag: gender,
  startsAt: startsAt,
  liveCount: live,
  playsHere: playsHere,
  isMine: playsHere,
  isCompleted: completed,
);

/// Sábado, 16/01, 10:40.
final _now = eventAt(10, 40);

PosterCategorySchedule _schedule(
  List<PosterCategory> categories, {
  bool isOver = false,
}) => buildPosterCategorySchedule(categories, now: _now, isOver: isOver);

/// Título e ids; em texto porque lista dentro de record não se compara.
List<(String?, String)> _shape(List<PosterScheduleGroup> groups) => [
  for (final group in groups)
    (group.title, group.rows.map((row) => row.category.id).join(' ')),
];

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('folha antes do evento', () {
    final all = [
      _category('closed', standing: PosterCategoryStanding.unavailable),
      _category('blocked', standing: PosterCategoryStanding.blocked),
      _category('queue', standing: PosterCategoryStanding.waitlist),
      _category('open', gender: 'MASCULINO'),
      _category('level', standing: PosterCategoryStanding.myLevel),
      _category('pass', standing: PosterCategoryStanding.spotPass),
      _category('mine', standing: PosterCategoryStanding.mine),
    ];
    List<(String, String)> shape(List<PosterPickGroup> groups) => [
      for (final group in groups)
        (group.title, group.categories.map((c) => c.id).join(' ')),
    ];

    test('pelo que o atleta pode fazer', () {
      expect(shape(buildPosterPickGroups(all, athleteKnown: true)), [
        ('Sua inscrição', 'mine'),
        ('Você pode jogar', 'pass level open'),
        ('Fila de espera', 'queue'),
        ('Não disponíveis para você', 'blocked closed'),
      ]);
    });

    test('sem perfil chama "Abertas"; o filtro some com grupo vazio', () {
      final men = filterPosterCategories(all, 'MASCULINO');
      expect(shape(buildPosterPickGroups(men, athleteKnown: false)), [
        ('Abertas', 'open'),
      ]);
      expect(filterPosterCategories(all, 'all'), all);
    });

    test('a segunda linha: horário, tipo ou o motivo', () {
      final when = eventAt(9, 30);
      expect(posterPickDetailOf(_category('a', startsAt: when)), (
        highlight: null,
        highlightTone: SpotlightTone.muted,
        text: 'Sáb 09:30 · Grupos',
      ));
      expect(
        posterPickDetailOf(_category('a')).text,
        'Dupla · Grupos + mata-mata',
      );
      final blocked = posterPickDetailOf(
        _category(
          'a',
          startsAt: when,
          chip: 'Só masculino',
          blocked: 'Só masculino.',
          action: PosterCategoryAction.none,
        ),
      );
      expect((blocked.highlight, blocked.text), ('Só masculino', 'Grupos'));
    });
  });

  group('por horário', () {
    test('ao vivo, ainda hoje, próximos dias e outras', () {
      final schedule = _schedule([
        _category('done', startsAt: eventAt(8), completed: true),
        _category('dom', startsAt: eventAt(9, 0, 17)),
        _category('seg', startsAt: eventAt(9, 0, 18)),
        _category('tarde', startsAt: eventAt(13)),
        _category('logo', startsAt: eventAt(11)),
        _category('live', startsAt: eventAt(8), live: 2),
        _category('parada', startsAt: eventAt(9)),
        _category('semHora'),
      ]);
      expect(schedule.mine, isEmpty);
      expect(_shape(schedule.groups), [
        ('Ao vivo agora', 'live'),
        ('Ainda hoje', 'logo tarde'),
        ('Próximos dias', 'dom seg'),
        ('Outras', 'done parada semHora'),
      ]);
      final [live, today, next, other] = schedule.groups;
      expect(
        (live.rows.single.detail, live.rows.single.badge),
        ('Grupos · desde 08:00', '2 ao vivo'),
      );
      expect(
        [for (final row in today.rows) (row.time, row.wait)],
        [('11:00', 'em 20 min'), ('13:00', 'em 2h20')],
      );
      expect(
        [for (final row in next.rows) (row.time, row.wait)],
        [('09:00', 'Dom, 17/01'), ('09:00', 'Seg, 18/01')],
      );
      expect(
        [for (final row in other.rows) row.badge],
        ['Encerrada', null, null],
      );
    });

    test('a do atleta sai na frente e não se repete', () {
      final schedule = _schedule([
        _category('live', startsAt: eventAt(8), live: 1),
        _category('mine', startsAt: eventAt(9), live: 3, playsHere: true),
      ]);
      expect(schedule.mine.single.category.id, 'mine');
      expect(schedule.mine.single.badge, '3 ao vivo');
      expect(_shape(schedule.groups), [('Ao vivo agora', 'live')]);
      expect(_shape(schedule.allGroups), [('Ao vivo agora', 'mine live')]);
    });

    test('amanhã: dia da semana; acima de duas, uma linha só', () {
      List<PosterCategory> tomorrow(int count) => [
        for (var i = 0; i < count; i++)
          _category('c$i', startsAt: eventAt(14 - i, 0, 17)),
      ];
      final two = _schedule(tomorrow(2)).groups.single;
      expect(two.title, 'Amanhã, domingo');
      expect(two.summary, isNull);
      expect(
        [for (final row in two.rows) (row.time, row.wait)],
        [('13:00', null), ('14:00', null)],
      );

      final schedule = _schedule(tomorrow(3));
      final summary = schedule.groups.single.summary!;
      expect(summary.title, 'Amanhã, a partir das 12:00');
      expect(summary.names, 'c2, c1, c0');
      expect(summary.count, 3);
      expect(schedule.allGroups.single.summary, isNull);
    });

    test('resumo de vários dias diz o primeiro', () {
      final summary = _schedule([
        for (final day in [17, 18, 19])
          _category('d$day', startsAt: eventAt(9, 0, day)),
      ]).groups.single.summary!;
      expect(summary.title, 'Próximos dias, a partir de 17/01');
    });

    test('sem horário nem jogo: uma lista sem título', () {
      final schedule = _schedule([
        _category('a'),
        _category('mine', playsHere: true),
        _category('b'),
      ]);
      expect(schedule.mine.single.mineLabel, 'Você joga aqui');
      expect(_shape(schedule.groups), [(null, 'a b')]);
    });

    test('torneio encerrado: lista simples, a dele primeiro', () {
      final schedule = _schedule([
        _category('a', startsAt: eventAt(8), completed: true),
        _category('mine', startsAt: eventAt(9), playsHere: true),
        _category('b', startsAt: eventAt(9, 0, 17)),
      ], isOver: true);
      expect(schedule.mine, isEmpty);
      expect(_shape(schedule.groups), [(null, 'mine a b')]);
      expect(schedule.groups.single.rows.first.mineLabel, 'Sua categoria');
    });

    test('filtro de gênero mantém os títulos e some com os vazios', () {
      final schedule = _schedule([
        _category('live', live: 1, gender: 'MASCULINO'),
        _category('logo', startsAt: eventAt(11)),
      ]);
      expect(_shape(schedule.filteredGroups('FEMININO')), [
        ('Ainda hoje', 'logo'),
      ]);
    });
  });

  test('tempo que falta e dia de calendário', () {
    String wait(Duration d) => posterWaitLabel(_now.add(d), _now);
    expect(wait(const Duration(seconds: 40)), 'agora');
    expect(wait(const Duration(minutes: 1)), 'agora');
    expect(wait(const Duration(minutes: 20)), 'em 20 min');
    expect(wait(const Duration(hours: 2, minutes: 20)), 'em 2h20');
    // 23h de sábado e 0h30 de domingo: noutro dia, a menos de duas horas.
    expect(posterDaysUntil(eventAt(0, 30, 17), eventAt(23)), 1);
    expect(posterStartOf(eventAt(23, 30)).label, 'Sáb, 16/01 · 23:30');
  });
}
