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

/// Quantos passam da última fase de grupos: os que fazem a final.
const kobFinalistCount = 2;

/// Fases de grupos que a categoria pode ter, contando a classificatória.
const kobMaxGroupStages = 5;

/// Uma fase de grupos depois da classificatória.
class KobStagePlan {
  const KobStagePlan({
    this.groupCount = 1,
    this.qualifiers = kobFinalistCount,
  });

  final int groupCount;

  /// Quantos passam desta fase; na última são os 2 finalistas.
  final int qualifiers;
}

class KobConfig {
  const KobConfig({
    this.groupCount = 2,
    this.groupSize = 4,
    this.qualifiers = 4,
    this.pointsPerWin = 3,
    this.stages = const [],
  });

  final int groupCount;
  final int groupSize;

  /// Quantos passam à segunda fase; 0 = sem segunda fase (os 2 primeiros vão
  /// direto à final).
  final int qualifiers;
  final int pointsPerWin;

  /// As fases entre a classificatória e a final como gravadas. Vazio não quer
  /// dizer "nenhuma": quem lê o plano usa [laterStages].
  final List<KobStagePlan> stages;

  bool get hasSecondStage => qualifiers > 0;

  /// As fases entre a classificatória e a final, na ordem de disputa. Categoria
  /// anterior às fases variáveis não grava `stages`: é uma fase de um grupo só.
  List<KobStagePlan> get laterStages {
    if (!hasSecondStage) return const [];
    return stages.isEmpty ? const [KobStagePlan()] : stages;
  }

  /// A última fase de grupos, de onde saem os finalistas: 1 = classificatória.
  int get decisiveStage => 1 + laterStages.length;

  /// Quantos passam da fase [stage] (1 = classificatória).
  int qualifiersOf(int stage) {
    if (stage >= decisiveStage) return kobFinalistCount;
    return stage == 1 ? qualifiers : laterStages[stage - 2].qualifiers;
  }

  /// Em quantos grupos se joga a fase que leva à final. Só um grupo único pula
  /// direto da classificatória para ela.
  int get decisiveGroupCount =>
      laterStages.isEmpty ? 1 : laterStages.last.groupCount;

  static const fallback = KobConfig();

  /// `null` sem config gravada; campo que falta cai no padrão do formato.
  static KobConfig? fromRaw(dynamic raw) {
    if (raw is! Map) return null;
    return KobConfig(
      groupCount: _int(raw['groupCount'], fallback.groupCount),
      groupSize: _int(raw['groupSize'], fallback.groupSize),
      qualifiers: _int(raw['qualifiers'], fallback.qualifiers),
      pointsPerWin: _int(raw['pointsPerWin'], fallback.pointsPerWin),
      stages: _stages(raw['stages']),
    );
  }

  static int _int(dynamic value, int fallbackValue) =>
      value is num && value.isFinite ? value.toInt() : fallbackValue;

  static List<KobStagePlan> _stages(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          KobStagePlan(
            groupCount: _int(item['groupCount'], 1),
            qualifiers: _int(item['qualifiers'], kobFinalistCount),
          ),
    ];
  }
}

/// Um grupo na ordem de semeadura (ids das equipes solo dos atletas).
class KobGroupRoster {
  const KobGroupRoster({required this.id, required this.teamIds});

  final String id;
  final List<String> teamIds;
}

/// Retrato de uma fase montada (`categoryOps[cat].kobStage{N}`).
class KobStageSnapshot {
  const KobStageSnapshot({required this.qualified, required this.groups});

  /// Quem entrou na fase, na ordem do corte da anterior.
  final List<String> qualified;

  /// Os grupos em que caíram, cada um na ordem de semeadura.
  final List<KobGroupRoster> groups;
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
    this.builtStages = const {},
    this.finalSnapshot,
  });

  /// Config efetiva: a da geração quando já houve, senão o plano do cadastro.
  final KobConfig config;
  final List<KobGroupRoster> groups;

  /// As fases já montadas depois da classificatória, pelo número (2 em diante).
  final Map<int, KobStageSnapshot> builtStages;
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
    return KobCategoryState(
      config: KobConfig.fromRaw(ops['bracketConfig']) ??
          planned ??
          KobConfig.fallback,
      groups: _groups(ops['groupsPreview']),
      builtStages: {
        for (var stage = 2; stage <= kobMaxGroupStages; stage++)
          if (_stageSnapshot(ops['kobStage$stage'], stage) case final built?)
            stage: built,
      },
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

  static KobStageSnapshot? _stageSnapshot(dynamic raw, int stage) {
    if (raw is! Map) return null;
    final qualified = _ids(raw['qualified']);
    if (qualified.isEmpty) return null;
    final groups = _groups(raw['groups']);
    return KobStageSnapshot(
      qualified: qualified,
      // O retrato anterior às fases variáveis não traz os grupos: era sempre um
      // só, com o número da fase.
      groups: groups.isEmpty
          ? [KobGroupRoster(id: '$stage', teamIds: qualified)]
          : groups,
    );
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
