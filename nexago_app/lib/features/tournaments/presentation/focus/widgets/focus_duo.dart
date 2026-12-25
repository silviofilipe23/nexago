import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';

/// "Lucas & Caio". Quando não cabe numa linha, quebra depois do "&": os espaços
/// dentro de cada nome são inseparáveis, então "Maria Eduarda" não se parte.
String focusDuoLabel(
  List<TournamentMatchCardPlayerViewModel> players, {
  required String fallback,
}) {
  final names = [
    for (final p in players)
      if (p.name.trim().isNotEmpty) p.name.trim(),
  ].take(2).toList();
  if (names.isEmpty) return fallback;
  if (names.length == 1) return names.single;
  final [a, b] = [for (final n in names) n.replaceAll(' ', '\u00A0')];
  return '$a\u00A0& $b';
}

/// Um lado do confronto: os dois avatares e o nome embaixo.
class FocusDuo extends StatelessWidget {
  const FocusDuo({
    super.key,
    required this.players,
    required this.name,
    required this.isMe,
    this.partnerName,
    this.alignEnd = false,
    this.fontSize = 15,
    this.color = AppColors.onSurface,
    this.surface = AppColors.surfaceRaised,
  });

  final List<TournamentMatchCardPlayerViewModel> players;

  /// Nome da equipe, para quando o elenco não veio.
  final String name;
  final bool isMe;

  /// Rei/Rainha da Praia: a dupla muda a cada rodada, então o lado do atleta
  /// vira "Você / com Ana" em vez do nome da dupla do dia.
  final String? partnerName;
  final bool alignEnd;
  final double fontSize;
  final Color color;

  /// Cor atrás dos avatares: o anel que separa um do outro.
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final partner = isMe ? partnerName : null;
    final label = partner != null
        ? 'Você'
        : focusDuoLabel(players, fallback: isMe ? 'Você' : name);
    final spoken = label.replaceAll('\u00A0', ' ');
    final lines = partner == null ? _duoLines(players) : const <String>[];
    final photos = [
      for (final p in players)
        if ((p.avatarUrl ?? '').trim().isNotEmpty) p.avatarUrl!.trim(),
    ];
    // Só o adversário abre o visualizador: o atleta já conhece a própria dupla,
    // e o gesto serve para olhar quem vem pela frente.
    final canPreview = !isMe && photos.isNotEmpty;
    final align = alignEnd ? TextAlign.end : TextAlign.start;
    final style = AppTypography.soraRegular(
      fontSize: fontSize,
      height: 1.25,
      color: color,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        _Avatars(players: players, isMe: isMe, surface: surface),
        const SizedBox(height: 6),
        if (lines.isEmpty)
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: style,
          )
        else
          for (final line in lines)
            // Nome próprio encolhe um pouco em vez de partir no meio ou perder
            // o parceiro nas reticências.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(line, maxLines: 1, style: style),
            ),
        if (partner != null)
          Text(
            'com $partner',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: style.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
          ),
      ],
    );

    return Semantics(
      label: switch ((isMe, partner)) {
        (true, final String p) => 'Você, com $p',
        (true, _) when spoken != 'Você' => 'Sua dupla: $spoken',
        (true, _) => 'Você',
        _ when canPreview => '$spoken. Ver fotos',
        _ => spoken,
      },
      button: canPreview,
      excludeSemantics: true,
      onTap: canPreview ? () => _openPhotos(context, photos) : null,
      child: canPreview
          ? InkWell(
              onTap: () => _openPhotos(context, photos),
              borderRadius: AppRadii.mdAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: content,
              ),
            )
          : content,
    );
  }

  /// Até aqui "A & B" cabe numa linha na metade do passe.
  static const int _oneLineMax = 16;

  /// A dupla em uma linha ou, com nomes longos, um atleta por linha. Vazio sem
  /// os dois nomes: aí vale o nome da equipe, que quebra como texto.
  static List<String> _duoLines(
    List<TournamentMatchCardPlayerViewModel> players,
  ) {
    final label = focusDuoLabel(players, fallback: '');
    if (!label.contains('& ')) return const [];
    if (label.length <= _oneLineMax) return [label];
    final cut = label.indexOf('& ') + 1;
    return [label.substring(0, cut), label.substring(cut + 1)];
  }

  void _openPhotos(BuildContext context, List<String> photos) =>
      openProfilePhotoViewer(context, photoUrls: photos);
}

class _Avatars extends StatelessWidget {
  const _Avatars({
    required this.players,
    required this.isMe,
    required this.surface,
  });

  static const double _size = 32;
  static const double _overlap = 4;
  static const double _ring = 2;

  final List<TournamentMatchCardPlayerViewModel> players;
  final bool isMe;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final shown = players.take(2).toList();
    final colors = isMe
        ? const [AppColors.onSurface, FocusPalette.avatarMate]
        : const [AppColors.invite, AppColors.squad];
    final count = shown.isEmpty ? 1 : shown.length;

    return SizedBox(
      width: _size + (count - 1) * (_size - _overlap),
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: i * (_size - _overlap) - _ring,
              top: -_ring,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(_ring),
                  child: _avatar(shown.elementAtOrNull(i), colors[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _avatar(TournamentMatchCardPlayerViewModel? player, Color color) {
    final url = player?.avatarUrl?.trim() ?? '';
    final initials = ColoredBox(
      color: color,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              player?.initials ?? '?',
              textScaler: TextScaler.noScaling,
              style: AppTypography.soraRegular(
                fontSize: 11,
                color: AppColors.canvas,
              ),
            ),
          ),
        ),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: _size,
        child: url.isEmpty
            ? initials
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => initials,
                errorWidget: (_, _, _) => initials,
              ),
      ),
    );
  }
}

/// De quem são os avatares: cor só para o atleta e para quem ele enfrenta.
enum FocusDuoTone { me, rival, neutral }

/// Os avatares de uma dupla sem o nome embaixo, para as listas.
class FocusDuoAvatars extends StatelessWidget {
  const FocusDuoAvatars({
    super.key,
    required this.players,
    this.tone = FocusDuoTone.neutral,
    this.surface = AppColors.surfaceRaised,
    this.size = 32,
  });

  final List<TournamentMatchCardPlayerViewModel> players;
  final FocusDuoTone tone;

  /// Cor atrás dos avatares: o anel que separa um do outro.
  final Color surface;
  final double size;

  static const double _overlap = 4;
  static const double _ring = 2;

  /// Largura de uma dupla, para a lista alinhar os nomes mesmo quando o elenco
  /// veio com um atleta só.
  static double widthOf(double size) => size * 2 - _overlap;

  @override
  Widget build(BuildContext context) {
    final colors = switch (tone) {
      FocusDuoTone.me => const [AppColors.onSurface, FocusPalette.avatarMate],
      FocusDuoTone.rival => const [AppColors.invite, AppColors.squad],
      FocusDuoTone.neutral => const [
        FocusPalette.avatarNeutral,
        FocusPalette.avatarNeutralMate,
      ],
    };
    final shown = players.take(2).toList();
    final count = shown.isEmpty ? 1 : shown.length;

    return SizedBox(
      width: widthOf(size),
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: i * (size - _overlap) - _ring,
              top: -_ring,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(_ring),
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: size,
                      child: _face(shown.elementAtOrNull(i), colors[i]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _face(TournamentMatchCardPlayerViewModel? player, Color color) {
    final initials = ColoredBox(
      color: color,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              player?.initials ?? '?',
              textScaler: TextScaler.noScaling,
              style: AppTypography.soraRegular(
                fontSize: 11,
                color: tone == FocusDuoTone.neutral
                    ? AppColors.onSurface
                    : AppColors.canvas,
              ),
            ),
          ),
        ),
      ),
    );
    final url = player?.avatarUrl?.trim() ?? '';
    if (url.isEmpty) return initials;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, _) => initials,
      errorWidget: (_, _, _) => initials,
    );
  }
}

/// A dupla em uma linha ou, com nomes longos, um atleta por linha: a mesma
/// quebra do [FocusDuo], para quem mostra só os nomes (a Arena).
List<String> focusDuoLines(
  List<TournamentMatchCardPlayerViewModel> players, {
  required String fallback,
}) {
  final lines = FocusDuo._duoLines(players);
  return lines.isEmpty ? [focusDuoLabel(players, fallback: fallback)] : lines;
}
