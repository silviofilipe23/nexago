import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../athlete_training/presentation/widgets/training_origin_widgets.dart'
    show trainingCenterColor;
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/class_directory.dart';

/// O que a lista (H2) e o detalhe (H4/H5) do diretório de aulas dividem. As
/// peças da lista ficam em `imersiva/`.

/// Cor fixa por origem, a mesma dos Treinos: arena laranja, CT lilás,
/// professor azul.
Color classProviderColor(ClassProviderKind kind) => switch (kind) {
      ClassProviderKind.arena => AppColors.brand,
      ClassProviderKind.center => trainingCenterColor,
      ClassProviderKind.professor => ProfessorLinksStyle.blue,
    };

/// Iniciais da marca. "Arena CFC" → "CFC"; "CT Elevação Beach" → "EB"; uma
/// palavra → 2 letras. Professor: primeira e última letras do nome.
String classProviderInitials(ClassProviderKind kind, String name) {
  if (kind == ClassProviderKind.professor) return arenaClassInitials(name);
  const skip = {'arena', 'ct', 'centro', 'de', 'do', 'da', 'treinamento'};
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !skip.contains(w.toLowerCase()))
      .toList();
  if (words.isEmpty) return arenaClassInitials(name);
  if (words.length == 1) {
    final w = words.first;
    return (w.length <= 3 ? w : w.substring(0, 2)).toUpperCase();
  }
  return words.take(3).map((w) => w[0]).join().toUpperCase();
}

/// "Intermediário · Seg 19:00".
String directorySlotLabel(DirectorySlot s) {
  final day =
      s.weekdays.isEmpty ? '' : arenaClassWeekdayShort(s.weekdays.first);
  return [
    s.className,
    [day, s.startTime].where((x) => x.isNotEmpty).join(' '),
  ].where((x) => x.isNotEmpty).join(' · ');
}
