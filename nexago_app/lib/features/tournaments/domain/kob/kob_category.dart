/// Rei/Rainha da Praia na categoria: o plano escolhido no cadastro
/// (`kobConfig`) e o que o servidor gravou em `categoryOps[cat]` ao montar cada
/// fase. Só leitura.
///
/// Espelho de `frontend/shared/king-of-beach/category.ts`: mudou lá, muda aqui.
library;

const kingOfBeachBracketFormat = 'king_of_beach';

/// Aceita o formato como o cadastro grava e as variações de caixa/separador de
/// leituras antigas.
bool isKingOfBeachBracketFormat(String? raw) {
  final normalized =
      (raw ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  return normalized == kingOfBeachBracketFormat;
}

class KobConfig {
  const KobConfig({
    this.groupCount = 2,
    this.groupSize = 4,
    this.qualifiers = 4,
    this.pointsPerWin = 3,
  });

  final int groupCount;
  final int groupSize;

  /// Quantos passam à segunda fase; 0 = sem segunda fase (os 2 primeiros vão
  /// direto à final).
  final int qualifiers;
  final int pointsPerWin;

  bool get hasSecondStage => qualifiers > 0;

  static const fallback = KobConfig();

  /// `null` sem config gravada; campo que falta cai no padrão do formato.
  static KobConfig? fromRaw(dynamic raw) {
    if (raw is! Map) return null;
    int read(String key, int fallbackValue) {
      final value = raw[key];
      return value is num && value.isFinite ? value.toInt() : fallbackValue;
    }

    return KobConfig(
      groupCount: read('groupCount', fallback.groupCount),
      groupSize: read('groupSize', fallback.groupSize),
      qualifiers: read('qualifiers', fallback.qualifiers),
      pointsPerWin: read('pointsPerWin', fallback.pointsPerWin),
    );
  }
}

/// Um grupo na ordem de semeadura (ids das equipes solo dos atletas).
class KobGroupRoster {
  const KobGroupRoster({required this.id, required this.teamIds});

  final String id;
  final List<String> teamIds;
}

/// Retrato da final montada (`categoryOps[cat].kobFinal`).
class KobFinalSnapshot {
  const KobFinalSnapshot({
    required this.finalists,
    required this.partners,
    this.third,
  });

  /// [1º, 2º] da fase decisiva.
  final List<String> finalists;

  /// Na ordem dos finalistas: [do 1º, do 2º].
  final List<String> partners;

  /// 3º lugar: o melhor da fase decisiva que não é finalista.
  final String? third;
}

/// Tudo que a categoria carrega do formato, já resolvido para leitura.
class KobCategoryState {
  const KobCategoryState({
    required this.config,
    this.groups = const [],
    this.stage2Qualified,
    this.finalSnapshot,
  });

  /// Config efetiva: a da geração quando já houve, senão o plano do cadastro.
  final KobConfig config;
  final List<KobGroupRoster> groups;

  /// Classificados para a segunda fase, em ordem; `null` enquanto ela não foi
  /// montada.
  final List<String>? stage2Qualified;
  final KobFinalSnapshot? finalSnapshot;

  /// [categoryRaw] é o item de `categories[]`; [opsRaw] é
  /// `categoryOps[categoryId]`.
  static KobCategoryState fromRaw({
    required dynamic categoryRaw,
    required dynamic opsRaw,
  }) {
    final ops = opsRaw is Map ? opsRaw : const <dynamic, dynamic>{};
    final planned =
        categoryRaw is Map ? KobConfig.fromRaw(categoryRaw['kobConfig']) : null;
    final stage2 = ops['kobStage2'];
    final qualified =
        stage2 is Map ? _ids(stage2['qualified']) : const <String>[];
    return KobCategoryState(
      config: KobConfig.fromRaw(ops['bracketConfig']) ??
          planned ??
          KobConfig.fallback,
      groups: _groups(ops['groupsPreview']),
      stage2Qualified: qualified.isEmpty ? null : qualified,
      finalSnapshot: _finalSnapshot(ops['kobFinal']),
    );
  }

  static String _id(dynamic raw) => raw is String ? raw.trim() : '';

  static List<String> _ids(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map(_id).where((id) => id.isNotEmpty).toList(growable: false);
  }

  static List<KobGroupRoster> _groups(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map &&
            _id(item['id']).isNotEmpty &&
            _ids(item['teamIds']).isNotEmpty)
          KobGroupRoster(id: _id(item['id']), teamIds: _ids(item['teamIds'])),
    ];
  }

  static KobFinalSnapshot? _finalSnapshot(dynamic raw) {
    if (raw is! Map) return null;
    final finalists = _ids(raw['finalists']);
    final partners = _ids(raw['partners']);
    if (finalists.length != 2 || partners.length != 2) return null;
    final third = _id(raw['third']);
    return KobFinalSnapshot(
      finalists: finalists,
      partners: partners,
      third: third.isEmpty ? null : third,
    );
  }
}
