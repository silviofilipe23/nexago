import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_glass.dart';
import 'pulso_look.dart';

/// Quem assina a avaliação: iniciais e, quando há, a foto.
typedef PulsoAuthor = ({String initials, String? photoUrl});

/// "BM · Tudo aparece no perfil da arena com o seu nome": à vista antes de enviar,
/// em toda fase.
class PulsoPublicNotice extends StatelessWidget {
  const PulsoPublicNotice({super.key, required this.author});

  final PulsoAuthor author;

  static const String _spoken =
      'Sua nota, as opções marcadas e o comentário aparecem no perfil da arena '
      'com o seu nome.';

  @override
  Widget build(BuildContext context) => Semantics(
        label: _spoken,
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _AuthorDisc(author: author),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Tudo aparece no perfil da arena com o seu nome',
                style: SumulaType.sora(
                  12,
                  line: 16,
                  weight: FontWeight.w400,
                  spacing: -0.06,
                  color: const Color(0xFFC6C6CE),
                ),
              ),
            ),
          ],
        ),
      );
}

class _AuthorDisc extends StatelessWidget {
  const _AuthorDisc({required this.author});

  final PulsoAuthor author;

  static const double _size = ArenaPulsoMetrics.noticeHeight;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
      child: author.initials.isEmpty
          ? const Icon(Icons.person_rounded, size: 14, color: Colors.white)
          : Text(
              author.initials,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: SumulaType.sora(
                9.5,
                line: 12,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
    );
    final photo = author.photoUrl;
    return Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Color(0xFF3A3A42),
        shape: BoxShape.circle,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: PulsoLook.white(0.18)),
      ),
      child: photo == null
          ? initials
          : CachedNetworkImage(
              imageUrl: photo,
              fit: BoxFit.cover,
              placeholder: (_, _) => initials,
              errorWidget: (_, _, _) => initials,
            ),
    );
  }
}

/// Botão da doca. Sem nota fica desligado e diz o que falta; enviando, enche de luz.
class PulsoSubmitButton extends StatelessWidget {
  const PulsoSubmitButton({
    super.key,
    required this.rated,
    required this.sending,
    required this.onSubmit,
  });

  final bool rated;
  final bool sending;

  /// `null` enquanto não dá para enviar.
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) => PulsoPressable(
        key: const ValueKey('arena-review-submit'),
        onTap: sending ? null : onSubmit,
        child: rated ? _ready(context) : _waiting(),
      );

  Widget _waiting() => _DockPill(
        decoration: BoxDecoration(
          color: PulsoLook.white(0.08),
          borderRadius: AppRadii.pillAll,
          border: Border.all(color: PulsoLook.white(0.12)),
        ),
        child: _label(
          'Escolha uma nota',
          color: PulsoLook.textMuted,
          weight: FontWeight.w600,
        ),
      );

  Widget _ready(BuildContext context) => _DockPill(
        decoration: BoxDecoration(
          color: sending ? const Color(0xFFCC5A1C) : AppColors.brand,
          borderRadius: AppRadii.pillAll,
          boxShadow: [
            BoxShadow(
              color: AppColors.brand.withValues(alpha: 0.22),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        fill: sending ? const _SendingFill() : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _label(sending ? 'Enviando' : 'Enviar avaliação'),
            if (!sending) ...[const SizedBox(width: 10), const _XpTag()],
          ],
        ),
      );

  static Widget _label(
    String text, {
    Color color = PulsoLook.onBrand,
    FontWeight weight = FontWeight.w700,
  }) =>
      Text(
        text,
        maxLines: 1,
        style: SumulaType.sora(16, line: 24, weight: weight, color: color),
      );
}

/// Botão do fim, do tamanho da doca.
class PulsoBackToAgenda extends StatelessWidget {
  const PulsoBackToAgenda({
    super.key,
    required this.prominent,
    required this.onTap,
  });

  /// Único caminho do fim (sem "Jogar de novo"): botão cheio, não só o texto.
  final bool prominent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PulsoPressable(
        key: const ValueKey('arena-review-back'),
        onTap: onTap,
        child: _DockPill(
          height: prominent ? ArenaPulsoMetrics.dockHeight : 48,
          decoration: BoxDecoration(
            color: prominent ? PulsoLook.text : Colors.transparent,
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            'Voltar para a agenda',
            maxLines: 1,
            style: SumulaType.sora(
              prominent ? 16 : 15,
              line: 24,
              weight: prominent ? FontWeight.w700 : FontWeight.w600,
              color: prominent ? PulsoLook.onBrand : PulsoLook.text,
            ),
          ),
        ),
      );
}

/// Botão laranja cheio, para o "Ver horários".
class PulsoBrandButton extends StatelessWidget {
  const PulsoBrandButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PulsoPressable(
        onTap: onTap,
        child: _DockPill(
          decoration: const BoxDecoration(
            color: AppColors.brand,
            borderRadius: AppRadii.pillAll,
          ),
          child: PulsoSubmitButton._label(label),
        ),
      );
}

class _DockPill extends StatelessWidget {
  const _DockPill({
    required this.decoration,
    required this.child,
    this.height = ArenaPulsoMetrics.dockHeight,
    this.fill,
  });

  final BoxDecoration decoration;
  final Widget child;
  final double height;
  final Widget? fill;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: decoration,
        child: ClipRRect(
          borderRadius: AppRadii.pillAll,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ?fill,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FittedBox(fit: BoxFit.scaleDown, child: child),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Avanço do envio: corre e espera perto do fim, porque o tempo é da rede.
class _SendingFill extends StatelessWidget {
  const _SendingFill();

  static const double _waitAt = 0.92;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: _waitAt),
        duration: PulsoMotion.of(context, PulsoMotion.sending),
        curve: Curves.easeOutCubic,
        builder: (_, value, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value,
          child: const ColoredBox(color: AppColors.brand),
        ),
      );
}

class _XpTag extends StatelessWidget {
  const _XpTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: const BoxDecoration(
          color: PulsoLook.onBrand,
          borderRadius: AppRadii.pillAll,
        ),
        child: Text(
          '+$arenaReviewXp XP',
          style: SumulaType.mono(11, line: 16, color: PulsoLook.brandText),
        ),
      );
}
