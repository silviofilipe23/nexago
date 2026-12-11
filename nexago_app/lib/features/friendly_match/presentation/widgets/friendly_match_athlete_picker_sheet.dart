import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/core/search/search_keywords.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_avatar.dart';

/// Atleta escolhido na busca do Bora Jogar.
class FriendlyMatchAthletePick {
  const FriendlyMatchAthletePick({
    required this.uid,
    required this.name,
    this.photoUrl,
  });

  final String uid;
  final String name;
  final String? photoUrl;
}

/// Busca de atleta para convidar a uma vaga (novo convidado no construtor ou
/// reposição de vaga aberta no detalhe). [excludedUids] some da lista: quem
/// já está no jogo não pode ocupar outra vaga.
Future<FriendlyMatchAthletePick?> showFriendlyMatchAthletePickerSheet(
  BuildContext context, {
  required String title,
  Set<String> excludedUids = const {},
}) {
  return showModalBottomSheet<FriendlyMatchAthletePick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.themeColors.surfaceRaised,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _AthletePickerSheet(
      title: title,
      excludedUids: excludedUids,
    ),
  );
}

class _AthletePickerSheet extends ConsumerStatefulWidget {
  const _AthletePickerSheet({required this.title, required this.excludedUids});

  final String title;
  final Set<String> excludedUids;

  @override
  ConsumerState<_AthletePickerSheet> createState() =>
      _AthletePickerSheetState();
}

class _AthletePickerSheetState extends ConsumerState<_AthletePickerSheet> {
  static const _debounce = Duration(milliseconds: 350);
  static const _maxResults = 15;

  final _controller = TextEditingController();
  Timer? _timer;
  List<AppUserProfile> _results = const [];
  bool _searching = false;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _timer?.cancel();
    setState(() {});
    _timer = Timer(_debounce, () => _search(value));
  }

  Future<void> _search(String term) async {
    if (!isSearchTermLongEnough(term)) {
      if (mounted) setState(() => _results = const []);
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final users = await ref
          .read(usersRepositoryProvider)
          .searchAthletesByKeywords(term, max: _maxResults);
      if (!mounted || _controller.text != term) return;
      setState(() {
        _results = users;
        _searching = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = 'Não foi possível buscar agora. Tente novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final viewerUid = ref.watch(authProvider).valueOrNull?.uid;
    final term = _controller.text;
    final results = _results
        .where(
          (u) => u.uid != viewerUid && !widget.excludedUids.contains(u.uid),
        )
        .toList();

    final hint = _error ??
        (!isSearchTermLongEnough(term)
            ? 'Digite pelo menos 2 letras do nome ou do apelido.'
            : (!_searching && results.isEmpty)
                ? 'Nenhum atleta encontrado com "$term".'
                : null);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar atleta por nome ou apelido',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: colors.surfaceCard,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (_searching) ...[
                  const SizedBox(height: 6),
                  const LinearProgressIndicator(minHeight: 2),
                ],
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                if (hint != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _error != null
                            ? theme.colorScheme.error
                            : colors.onSurfaceMuted,
                      ),
                    ),
                  ),
                for (final user in results)
                  ListTile(
                    leading: _Avatar(user: user),
                    title: Text(
                      _displayName(user),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle:
                        _cityOf(user).isEmpty ? null : Text(_cityOf(user)),
                    onTap: () => Navigator.pop(
                      context,
                      FriendlyMatchAthletePick(
                        uid: user.uid,
                        name: _displayName(user),
                        photoUrl: user.profilePhotoUrl,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});

  final AppUserProfile user;

  @override
  Widget build(BuildContext context) {
    const size = 40.0;
    final initials = initialsFromDisplayName(_displayName(user));
    final url = user.profilePhotoUrl?.trim();
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: url != null && url.isNotEmpty
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => AthleteProfileAvatarInitials(
                    initials: initials, size: size),
              )
            : AthleteProfileAvatarInitials(initials: initials, size: size),
      ),
    );
  }
}

String _displayName(AppUserProfile user) {
  final full = user.fullName?.trim() ?? '';
  if (full.isNotEmpty) return full;
  final nick = user.nickname?.trim() ?? '';
  return nick.isNotEmpty ? nick : 'Atleta';
}

String _cityOf(AppUserProfile user) => [user.city, user.state]
    .whereType<String>()
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .join('/');
