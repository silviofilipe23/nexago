import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../../core/search/search_keywords.dart';
import '../domain/match_ops/match_ops_logic.dart';
import '../domain/tournament_create/king_of_court_plan.dart';
import '../domain/tournament_create/tournament_create_draft.dart';
import '../domain/tournament_create/tournament_create_logic.dart';

abstract final class TournamentCreateMapper {
  TournamentCreateMapper._();

  static final _dateFmt = DateFormat('dd/MM', 'pt_BR');

  static Map<String, dynamic> toFirestore({
    required TournamentCreateDraft draft,
    required String managerId,
    required bool publish,
    TournamentCreateStep? wizardStep,
    bool isUpdate = false,
    String? existingListingStatus,
  }) {
    final categories = draft.categories
        .map((c) => _categoryToMap(c, draft: draft))
        .toList();
    final capacity = draft.totalSpots;
    final startAt = draft.startAt!;
    final endAt = draft.endAt!;
    final listingStatus = _resolveListingStatus(
      publish: publish,
      isUpdate: isUpdate,
      existingListingStatus: existingListingStatus,
    );
    final name = draft.name.trim();

    return {
      'name': name,
      'sport': draft.sportFirestoreValue,
      'description': draft.description.trim().isEmpty
          ? null
          : draft.description.trim(),
      'city': draft.city.trim(),
      'state': draft.state.trim().isEmpty ? null : draft.state.trim(),
      'locationName': draft.locationName.trim(),
      'location': draft.locationName.trim(),
      'locationAddress': draft.locationAddress.trim().isEmpty
          ? null
          : draft.locationAddress.trim(),
      'arenaId': draft.arenaId,
      'startAt': Timestamp.fromDate(startAt),
      'endAt': Timestamp.fromDate(endAt),
      'firstMatchAt': draft.firstMatchAt != null
          ? Timestamp.fromDate(draft.firstMatchAt!)
          : null,
      'dateLabel': _formatDateRange(startAt, endAt),
      'courtsCount': draft.courtsCount,
      'courts': MatchOpsLogic.defaultCourtsFromCount(draft.courtsCount)
          .map((c) => c.toMap())
          .toList(),
      'format': _disputeFormatValue(draft.categories),
      'capacity': capacity,
      if (!isUpdate) 'enrolledCount': 0,
      if (!isUpdate) 'collectedCents': 0,
      'listingStatus': listingStatus,
      'status': listingStatus,
      'visibility': draft.visibility.name,
      'featured': false,
      'liveMatchesNow': 0,
      'managerId': managerId,
      'categories': categories,
      'defaultEntryFeeCents': draft.defaultPriceCents,
      'registrationOpensAt': draft.registrationOpensAt != null
          ? Timestamp.fromDate(draft.registrationOpensAt!)
          : null,
      'registrationClosesAt': draft.registrationClosesAt != null
          ? Timestamp.fromDate(draft.registrationClosesAt!)
          : null,
      'paymentMode': draft.paymentMode.name,
      // Lista explícita só no pagamento pelo app (ausente = as duas).
      'onlinePaymentMethods':
          draft.paymentMode == TournamentPaymentMode.appPixCard
          ? draft.onlinePaymentMethods.firestoreValue
          : null,
      'organizerPix':
          draft.paymentMode == TournamentPaymentMode.directWithOrganizer
          ? {
              'key': draft.organizerPixKey.trim(),
              'keyType': draft.organizerPixKeyType.trim(),
              'recipientName': draft.organizerPixRecipientName.trim(),
              'city': draft.organizerPixCity.trim(),
            }
          : null,
      'waitlistEnabled': draft.waitlistEnabled,
      'inviteConfirmEnabled': draft.inviteConfirmEnabled,
      'requireFormedPair': draft.requireFormedPair,
      'cashPrizesEnabled': draft.cashPrizesEnabled,
      'regulationsText': draft.regulationNotes.trim().isEmpty
          ? null
          : draft.regulationNotes.trim(),
      'uniformRequired': draft.uniformRequired,
      'uniformNumberOnShirt':
          draft.uniformRequired && draft.uniformNumberOnShirt,
      'uniformNameOnShirt': draft.uniformRequired && draft.uniformNameOnShirt,
      'rankingEnabled': draft.rankingEnabled,
      'rankingTableId': draft.rankingEnabled ? draft.rankingTableId : null,
      'autoTechnicalTimeout':
          draft.autoTechnicalTimeoutAvailable && draft.autoTechnicalTimeout,
      'keywords': generateKeywords([
        name,
        draft.locationName,
        draft.city,
        draft.description,
        ...draft.categories.map((c) => c.name),
      ]),
      if (wizardStep != null) 'wizardStep': wizardStep.name,
      'updatedAt': FieldValue.serverTimestamp(),
      if (!isUpdate) 'createdAt': FieldValue.serverTimestamp(),
    };
  }

  static ({TournamentCreateDraft draft, TournamentCreateStep? wizardStep})
  fromFirestore(Map<String, dynamic> data, String id) {
    final categoriesRaw = data['categories'];
    final tournamentBracketSystem = _parseBracketSystem(
      data['bracketSystem'] as String? ?? data['bracketFormat'] as String?,
    );
    final tournamentTeamsPerGroup =
        (data['teamsPerGroup'] as num?)?.toInt() ?? 4;
    final tournamentQualifiersPerGroup =
        (data['qualifiersPerGroup'] as num?)?.toInt() ?? 2;
    final tournamentBestOf = _parseBestOf(data['bestOf'] as String?);
    final tournamentFinalBestOf5 = data['finalBestOf5'] as bool? ?? true;

    final categories = categoriesRaw is List
        ? categoriesRaw
              .whereType<Map>()
              .map(
                (raw) => _categoryFromMap(
                  Map<String, dynamic>.from(raw),
                  fallbackBracketSystem: tournamentBracketSystem,
                  fallbackTeamsPerGroup: tournamentTeamsPerGroup,
                  fallbackQualifiersPerGroup: tournamentQualifiersPerGroup,
                  fallbackBestOf: tournamentBestOf,
                  fallbackFinalBestOf5: tournamentFinalBestOf5,
                ),
              )
              .whereType<TournamentCategoryDraft>()
              .toList()
        : <TournamentCategoryDraft>[];

    final parsedSport = parseTournamentSport(data['sport'] as String?);
    final draft = TournamentCreateDraft(
      tournamentId: id,
      sport: parsedSport.sport,
      sportRaw: parsedSport.raw,
      name: (data['name'] as String?) ?? '',
      coverImageUrl: _parseCoverImageUrl(data),
      description: (data['description'] as String?) ?? '',
      arenaId: data['arenaId'] as String?,
      locationName:
          (data['locationName'] as String?) ??
          (data['location'] as String?) ??
          '',
      locationAddress: (data['locationAddress'] as String?) ?? '',
      city: (data['city'] as String?) ?? '',
      state: (data['state'] as String?) ?? '',
      startAt: _timestamp(data['startAt']),
      endAt: _timestamp(data['endAt']),
      firstMatchAt: _timestamp(data['firstMatchAt']),
      courtsCount: (data['courtsCount'] as num?)?.toInt() ?? 4,
      categories: categories,
      defaultPriceCents:
          (data['defaultEntryFeeCents'] as num?)?.toInt() ?? 18000,
      registrationOpensAt: _timestamp(data['registrationOpensAt']),
      registrationClosesAt: _timestamp(data['registrationClosesAt']),
      paymentMode: _parsePaymentMode(data['paymentMode'] as String?),
      onlinePaymentMethods: parseTournamentOnlinePaymentMethods(
        data['onlinePaymentMethods'],
      ),
      organizerPixKey: _pixField(data['organizerPix'], 'key'),
      organizerPixKeyType: _pixField(data['organizerPix'], 'keyType'),
      organizerPixRecipientName: _pixField(data['organizerPix'], 'recipientName'),
      organizerPixCity: _pixField(data['organizerPix'], 'city'),
      waitlistEnabled: data['waitlistEnabled'] as bool? ?? true,
      inviteConfirmEnabled: data['inviteConfirmEnabled'] as bool? ?? false,
      requireFormedPair: data['requireFormedPair'] as bool? ?? false,
      cashPrizesEnabled: data['cashPrizesEnabled'] as bool? ?? true,
      regulationNotes: (data['regulationsText'] as String?) ?? '',
      uniformRequired: data['uniformRequired'] as bool? ?? true,
      uniformNumberOnShirt: data['uniformNumberOnShirt'] as bool? ?? true,
      uniformNameOnShirt: data['uniformNameOnShirt'] as bool? ?? true,
      rankingEnabled: data['rankingEnabled'] as bool? ?? true,
      rankingTableId:
          (data['rankingTableId'] as String?) ?? 'nexago_standalone',
      autoTechnicalTimeout: data['autoTechnicalTimeout'] == true,
      visibility: _parseVisibility(data['visibility'] as String?),
    );

    return (
      draft: draft,
      wizardStep: parseWizardStep(data['wizardStep'] as String?),
    );
  }

  static TournamentCategoryDraft? _categoryFromMap(
    Map<String, dynamic> map, {
    TournamentBracketSystem fallbackBracketSystem =
        TournamentBracketSystem.groupsThenKnockout,
    int fallbackTeamsPerGroup = 4,
    int fallbackQualifiersPerGroup = 2,
    TournamentBestOf fallbackBestOf = TournamentBestOf.bestOf3,
    bool fallbackFinalBestOf5 = true,
  }) {
    final id = map['id'] as String?;
    if (id == null || id.isEmpty) return null;

    final entryFeeCents =
        (map['entryFeeCents'] as num?)?.toInt() ??
        (((map['entryFee'] as num?)?.toDouble() ?? 0) * 100).round();

    final bracketRaw = map['bracketFormat'] as String?;
    final hasCategoryBracket = bracketRaw != null && bracketRaw.isNotEmpty;
    final customFormatEnabled = map['customFormatEnabled'] as bool? ?? false;

    return TournamentCategoryDraft(
      id: id,
      name: (map['categoryName'] as String?) ?? (map['name'] as String?) ?? '',
      gender: _parseGender(
        map['genderType'] as String? ?? map['gender'] as String?,
      ),
      dispute: _parseDispute(
        map['disputeType'] as String? ?? map['dispute'] as String?,
        (map['teamSize'] as num?)?.toInt(),
      ),
      ageBand: _parseAgeBand(map['ageBand'] as String?),
      skillLevel: _parseSkillLevel(map['level'] as String?),
      ageReference: _parseAgeReference(map['ageRestriction']),
      ageCustomEnabled: _ageRestrictionIsCustom(map['ageRestriction']),
      ageMinYears: _ageRestrictionInt(map['ageRestriction'], 'minAge'),
      ageMaxYears: _ageRestrictionInt(map['ageRestriction'], 'maxAge'),
      spots:
          (map['maxTeams'] as num?)?.toInt() ??
          (map['spotsTotal'] as num?)?.toInt() ??
          16,
      useDefaultPrice: map['useDefaultPrice'] as bool? ?? true,
      priceCents: entryFeeCents,
      bracketSystem: hasCategoryBracket || customFormatEnabled
          ? _parseBracketSystem(bracketRaw)
          : fallbackBracketSystem,
      teamsPerGroup:
          (map['teamsPerGroup'] as num?)?.toInt() ?? fallbackTeamsPerGroup,
      qualifiersPerGroup:
          (map['qualifiersPerGroup'] as num?)?.toInt() ??
          fallbackQualifiersPerGroup,
      overallQualifiers: _overallQualifiersOf(map['overallQualifiers']),
      kocTeamsPerCourt:
          (map['teamsPerCourt'] as num?)?.toInt() ?? kocDefaultTeamsPerCourt,
      kocQualifiersPerRound:
          (map['qualifiersPerRound'] as num?)?.toInt() ??
          kocDefaultQualifiersPerRound,
      kocRoundDurationSec:
          (map['roundDurationSec'] as num?)?.toInt() ??
          kocDefaultRoundDurationSec,
      bestOf: map['bestOf'] != null
          ? _parseBestOf(map['bestOf'] as String?)
          : fallbackBestOf,
      finalBestOf5: map['finalBestOf5'] as bool? ?? fallbackFinalBestOf5,
      knockoutBestOf3: map['knockoutBestOf3'] as bool? ?? false,
      scoringProfileRaw: scoringProfileRawOf(map['scoringProfile']),
      maxRegistrationsPerAthlete:
          (map['maxRegistrationsPerAthlete'] as num?)?.toInt() ?? 2,
      prizes: _parsePrizes(map['prizes']),
      genderFree: (map['genderMode'] as String?) == 'free',
      menCount: _compositionCount(map['genderComposition'], 'men'),
      womenCount: _compositionCount(map['genderComposition'], 'women'),
      minLevel: (map['minLevel'] as String?) ?? '',
      startsAt: _timestamp(map['startsAt']),
    );
  }

  static int? _compositionCount(dynamic raw, String key) {
    if (raw is! Map) return null;
    return (raw[key] as num?)?.toInt();
  }

  static List<TournamentCategoryPrizeDraft> _parsePrizes(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((item) {
      final map = Map<String, dynamic>.from(item);
      final rawValue = map['value'];
      final valueReais = rawValue is num
          ? rawValue.toDouble()
          : double.tryParse(rawValue?.toString() ?? '') ?? 0;
      final valueCents =
          (map['valueCents'] as num?)?.toInt() ?? (valueReais * 100).round();
      return TournamentCategoryPrizeDraft(
        position: (map['position'] as String?) ?? '',
        valueCents: valueCents,
        label: map['label'] as String?,
      );
    }).toList();
  }

  static DateTime? _timestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  static TournamentBracketSystem _parseBracketSystem(String? raw) {
    return switch (raw) {
      'groups_knockout' => TournamentBracketSystem.groupsThenKnockout,
      'single_elimination' => TournamentBracketSystem.singleElimination,
      'round_robin' => TournamentBracketSystem.roundRobin,
      'groups_repechage' => TournamentBracketSystem.groupsWithRepechage,
      'double_elimination' => TournamentBracketSystem.doubleElimination,
      'king_of_court' => TournamentBracketSystem.kingOfCourt,
      _ => TournamentBracketSystem.groupsThenKnockout,
    };
  }

  static TournamentBestOf _parseBestOf(String? raw) {
    for (final value in TournamentBestOf.values) {
      if (value.name == raw) return value;
    }
    return TournamentBestOf.bestOf3;
  }

  static TournamentPaymentMode _parsePaymentMode(String? raw) {
    for (final value in TournamentPaymentMode.values) {
      if (value.name == raw) return value;
    }
    return TournamentPaymentMode.appPixCard;
  }

  static String _pixField(dynamic raw, String key) {
    if (raw is! Map) return '';
    final value = raw[key];
    return value is String ? value.trim() : '';
  }

  static TournamentVisibility _parseVisibility(String? raw) {
    for (final value in TournamentVisibility.values) {
      if (value.name == raw) return value;
    }
    return TournamentVisibility.publicListing;
  }

  static TournamentCategoryGender _parseGender(String? raw) {
    return switch (raw) {
      'male' || 'masc' || 'masculino' => TournamentCategoryGender.male,
      'female' || 'fem' || 'feminino' => TournamentCategoryGender.female,
      'mixed' || 'misto' => TournamentCategoryGender.mixed,
      _ => TournamentCategoryGender.male,
    };
  }

  /// `disputeType` conhecido vence; sem ele, o `teamSize` gravado decide
  /// (1 = individual — o servidor já trata assim; regravar como dupla mudaria
  /// a categoria em silêncio). Nada dos dois = dupla.
  static TournamentCategoryDispute _parseDispute(String? raw, int? teamSize) {
    for (final value in TournamentCategoryDispute.values) {
      if (value.name == raw) return value;
    }
    return switch (teamSize) {
      1 => TournamentCategoryDispute.individual,
      3 => TournamentCategoryDispute.trio,
      4 => TournamentCategoryDispute.quarteto,
      5 => TournamentCategoryDispute.quinteto,
      _ => TournamentCategoryDispute.dupla,
    };
  }

  /// Restrição etária efetiva (custom ou derivada do preset ageBand) +
  /// referência, gravada como `categories[].ageRestriction`.
  static Map<String, dynamic> _ageRestrictionToMap(
    TournamentCategoryDraft category,
  ) {
    final reference = category.ageReference.name;
    if (category.ageCustomEnabled) {
      final min = category.ageMinYears;
      final max = category.ageMaxYears;
      final mode = min != null && max != null
          ? 'range'
          : min != null
          ? 'min'
          : max != null
          ? 'max'
          : 'none';
      return {
        'mode': mode,
        if (min != null) 'minAge': min,
        if (max != null) 'maxAge': max,
        'reference': reference,
        'custom': true,
      };
    }
    // Deriva do preset ageBand.
    final band = category.ageBand;
    final name = band.name;
    if (name.startsWith('sub')) {
      return {
        'mode': 'max',
        'maxAge': int.tryParse(name.substring(3)),
        'reference': reference,
      };
    }
    if (name.startsWith('plus')) {
      return {
        'mode': 'min',
        'minAge': int.tryParse(name.substring(4)),
        'reference': reference,
      };
    }
    return {'mode': 'none', 'reference': reference};
  }

  static TournamentAgeReference _parseAgeReference(dynamic raw) {
    final ref = raw is Map ? raw['reference'] : null;
    for (final value in TournamentAgeReference.values) {
      if (value.name == ref) return value;
    }
    return TournamentAgeReference.tournamentStart;
  }

  static bool _ageRestrictionIsCustom(dynamic raw) {
    return raw is Map && raw['custom'] == true;
  }

  static int? _ageRestrictionInt(dynamic raw, String key) {
    if (raw is! Map) return null;
    final value = raw[key];
    return value is num ? value.toInt() : null;
  }

  static TournamentAgeBand _parseAgeBand(String? raw) {
    for (final value in TournamentAgeBand.values) {
      if (value.name == raw) return value;
    }
    return TournamentAgeBand.open;
  }

  static TournamentSkillLevel _parseSkillLevel(String? raw) {
    if (raw == null) return TournamentSkillLevel.open;
    for (final value in TournamentSkillLevel.values) {
      if (value.name == raw) return value;
    }
    return switch (raw.toLowerCase()) {
      'iniciante' || 'beginner' => TournamentSkillLevel.beginner,
      'intermediário' ||
      'intermediario' ||
      'intermediate' => TournamentSkillLevel.intermediate,
      'iniciante 1' || 'iniciante_1' => TournamentSkillLevel.iniciante1,
      'iniciante 2' || 'iniciante_2' => TournamentSkillLevel.iniciante2,
      'intermediário 1' ||
      'intermediario 1' ||
      'intermediario_1' => TournamentSkillLevel.intermediario1,
      'intermediário 2' ||
      'intermediario 2' ||
      'intermediario_2' => TournamentSkillLevel.intermediario2,
      'avançado 1' ||
      'avancado 1' ||
      'avancado_1' => TournamentSkillLevel.avancado1,
      'avançado 2' ||
      'avancado 2' ||
      'avancado_2' => TournamentSkillLevel.avancado2,
      'open' || 'livre' => TournamentSkillLevel.open,
      _ => TournamentSkillLevel.open,
    };
  }

  /// Qualquer coisa que não seja um total positivo é "por grupo" (0) — mesma
  /// tolerância do servidor e dos portais.
  static int _overallQualifiersOf(dynamic raw) {
    final value = raw is num ? raw.toInt() : 0;
    return value > 0 ? value : 0;
  }

  static Map<String, dynamic> _categoryToMap(
    TournamentCategoryDraft category, {
    required TournamentCreateDraft draft,
  }) {
    return {
      'id': category.id,
      'categoryName': category.name.trim().isEmpty
          ? suggestCategoryName(category)
          : category.name.trim(),
      // Equipe (trio+) "livre" grava mixed para leitores legados; a semântica
      // real (sem restrição) fica em genderMode — mesmo contrato do portal.
      'genderType': isTeamDispute(category.dispute) && category.genderFree
          ? 'mixed'
          : genderTypeFirestoreValue(category.gender),
      'disputeType': category.dispute.name,
      'teamSize': disputeTeamSize(category.dispute),
      if (isTeamDispute(category.dispute)) ...{
        'genderMode': category.genderFree ? 'free' : 'composition',
        'genderComposition':
            category.genderFree ||
                category.menCount == null ||
                category.womenCount == null
            ? null
            : {'men': category.menCount, 'women': category.womenCount},
      },
      'ageBand': category.ageBand.name,
      'ageRestriction': _ageRestrictionToMap(category),
      'level': skillLevelLabel(category.skillLevel),
      // Faixa de nível gravada pelo portal web — o app não a edita, só
      // preserva o que já estava no doc (ver `minLevel` em TournamentCategoryDraft).
      'minLevel': category.minLevel.isEmpty ? null : category.minLevel,
      'maxTeams': category.spots,
      'spotsTotal': category.spots,
      'spotsLeft': category.spots,
      'entryFee': category.priceCents / 100,
      'entryFeeCents': category.priceCents,
      'useDefaultPrice': category.useDefaultPrice,
      'bracketFormat': bracketFormatFirestoreValue(category.bracketSystem),
      'teamsPerGroup': category.teamsPerGroup,
      'qualifiersPerGroup': category.qualifiersPerGroup,
      // Modo "melhores campanhas", escolhido no portal — o app só preserva.
      // Ausente = por grupo, que é como o servidor e os portais leem.
      if (category.overallQualifiers > 0)
        'overallQualifiers': category.overallQualifiers,
      // Config do King of the Court. Gravada sempre, e não só quando o formato
      // é KOTC, para o roundtrip de edição não perder a escolha de quem troca
      // de formato e volta. `resolveKocConfig` no backend lê estes nomes.
      'teamsPerCourt': category.kocTeamsPerCourt,
      'qualifiersPerRound': category.kocQualifiersPerRound,
      'roundDurationSec': category.kocRoundDurationSec,
      'bestOf': category.bestOf.name,
      'finalBestOf5': category.finalBestOf5,
      'knockoutBestOf3': category.knockoutBestOf3,
      // O `bestOf` do perfil acompanha o da categoria (o organizador pode
      // trocar depois).
      if (category.scoringProfileRaw != null)
        'scoringProfile': {
          ...category.scoringProfileRaw!,
          'bestOf': profileBestOf(category.bestOf),
        },
      'maxRegistrationsPerAthlete': category.maxRegistrationsPerAthlete,
      'startsAt': category.startsAt != null
          ? Timestamp.fromDate(category.startsAt!)
          : null,
      'registrationClosed': false,
      'isCompleted': false,
      'prizes': category.prizes
          .map(
            (p) => {
              'position': p.position,
              'value': (p.valueCents / 100).toStringAsFixed(0),
              'valueCents': p.valueCents,
              if (p.label != null) 'label': p.label,
            },
          )
          .toList(),
      'uniformType': draft.uniformRequired ? 'top_only' : 'none',
      'uniformNameOnShirt': draft.uniformRequired && draft.uniformNameOnShirt,
      'uniformNumberOnShirt':
          draft.uniformRequired && draft.uniformNumberOnShirt,
    };
  }

  static String _disputeFormatValue(List<TournamentCategoryDraft> categories) {
    if (categories.any(
      (c) => c.dispute == TournamentCategoryDispute.individual,
    )) {
      return 'individual';
    }
    return 'dupla';
  }

  static String _formatDateRange(DateTime start, DateTime end) {
    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return _dateFmt.format(start);
    }
    return '${_dateFmt.format(start)} – ${_dateFmt.format(end)}';
  }

  static String _resolveListingStatus({
    required bool publish,
    required bool isUpdate,
    String? existingListingStatus,
  }) {
    if (publish) return 'open';

    final existing = existingListingStatus?.trim().toLowerCase();
    if (isUpdate &&
        existing != null &&
        existing.isNotEmpty &&
        existing != 'draft' &&
        existing != 'rascunho') {
      return existingListingStatus!.trim();
    }

    return 'draft';
  }

  static String? _parseCoverImageUrl(Map<String, dynamic> data) {
    final coverUrl = (data['coverUrl'] as String?)?.trim();
    if (coverUrl != null && coverUrl.isNotEmpty) return coverUrl;
    final imageUrl = (data['imageUrl'] as String?)?.trim();
    if (imageUrl != null && imageUrl.isNotEmpty) return imageUrl;
    return null;
  }
}
