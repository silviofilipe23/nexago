import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/league_ranking_logic.dart';
import '../domain/league_ranking_models.dart';
import '../domain/tournament_detail_logic.dart';
import '../domain/tournament_discovery_models.dart';

abstract final class LeagueDocumentMapper {
  LeagueDocumentMapper._();

  static DiscoveryLeague? fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    if (!doc.exists) return null;
    final data = doc.data();
    if (data == null) return null;
    return fromMap(doc.id, data);
  }

  static DiscoveryLeague fromMap(String id, Map<String, dynamic> data) {
    final stagesRaw = data['stages'];
    final stages = <DiscoveryLeagueStage>[];
    if (stagesRaw is List) {
      for (final item in stagesRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final stageId = _str(map['id']) ?? 'stage-${stages.length}';
        final idsRaw = map['tournamentIds'];
        final ids = <String>[];
        if (idsRaw is List) {
          for (final e in idsRaw) {
            if (e is String && e.isNotEmpty) ids.add(e);
          }
        }
        stages.add(
          DiscoveryLeagueStage(
            id: stageId,
            name: _str(map['name']) ?? 'Etapa',
            order: _int(map['order']) ?? stages.length + 1,
            dateLabel: _str(map['dateLabel']),
            tournamentIds: ids,
            state: switch (map['state']) {
              'done' => LeagueStageState.done,
              'current' => LeagueStageState.current,
              'upcoming' => LeagueStageState.upcoming,
              _ => null,
            },
            startAt: _timestamp(map['startAt']),
            endAt: _timestamp(map['endAt']),
            isGrandFinal: map['isGrandFinal'] == true,
          ),
        );
      }
    }
    stages.sort((a, b) => a.order.compareTo(b.order));

    final categories = <DiscoveryLeagueCategory>[];
    final categoriesRaw = data['categories'];
    if (categoriesRaw is List) {
      for (final item in categoriesRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final categoryName = _str(map['categoryName']) ?? _str(map['name']);
        if (categoryName == null) continue;
        final categoryId = _str(map['id'] ?? map['categoryId']) ?? categoryName;
        final genderRaw = _str(map['genderType']) ?? _str(map['gender']);
        categories.add(
          DiscoveryLeagueCategory(
            id: categoryId,
            name: categoryName,
            genderType: _genderTypeFirestore(genderRaw, categoryName),
          ),
        );
      }
    }

    return DiscoveryLeague(
      id: id,
      name: _str(data['name']) ?? 'Liga',
      seasonLabel: _str(data['seasonLabel'] ?? data['season']),
      city: _str(data['city']),
      state: _str(data['state']),
      organizationName: _str(data['organizationName']),
      managerId: _str(data['managerId']),
      description: _str(data['description']),
      stages: stages,
      coverUrl: _str(data['coverUrl'] ?? data['imageUrl']),
      sport: _str(data['sport']) ?? '',
      listingStatus: _str(data['listingStatus'] ?? data['status']),
      seasonStartAt: _timestamp(data['seasonStartAt']),
      seasonEndAt: _timestamp(data['seasonEndAt']),
      categories: categories,
      countingStagesMode: parseLeagueCountingMode(
        data['countingStagesMode'] as String?,
      ),
      plannedStagesCount: _int(data['plannedStagesCount']),
      grandFinalEnabled: data['grandFinalEnabled'] as bool? ?? false,
      grandFinalSpots: _int(data['grandFinalSpots']) ?? 16,
      ladderId: data['format'] == 'ladder'
          ? _str(data['ladderId']) ?? id
          : null,
      acceptsNewcomers: data['acceptsNewcomers'] == true,
    );
  }

  static String? _genderTypeFirestore(String? raw, String categoryName) {
    final tag = genderTagFromText(raw ?? '');
    if (tag == 'MASCULINO') return 'male';
    if (tag == 'FEMININO') return 'female';
    if (tag == 'MISTO') return 'mixed';
    final fromName = genderTagFromText(categoryName);
    return switch (fromName) {
      'MASCULINO' => 'male',
      'FEMININO' => 'female',
      'MISTO' => 'mixed',
      _ => null,
    };
  }

  static String? _str(dynamic v) {
    if (v is String && v.trim().isNotEmpty) return v.trim();
    return null;
  }

  static int? _int(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return null;
  }

  static DateTime? _timestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }
}
