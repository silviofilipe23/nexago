import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../application/ladder_providers.dart';
import '../../domain/ladder_group.dart';
import '../../domain/ladder_repository.dart';
import 'ladder_sheet_frame.dart';
import 'ladder_ui.dart';

/// "Chamar no WhatsApp": o telefone dos colegas de grupo só existe no
/// servidor (`groupContacts`) e só para quem é do grupo.
Future<void> showLadderContactsSheet(
  BuildContext context, {
  required String ladderId,
  required LadderGroup group,
  required String uid,
}) =>
    showLadderSheet<void>(
      context,
      (_) => _ContactsSheet(ladderId: ladderId, group: group, uid: uid),
    );

class _ContactsSheet extends ConsumerStatefulWidget {
  const _ContactsSheet({
    required this.ladderId,
    required this.group,
    required this.uid,
  });

  final String ladderId;
  final LadderGroup group;
  final String uid;

  @override
  ConsumerState<_ContactsSheet> createState() => _ContactsSheetState();
}

class _ContactsSheetState extends ConsumerState<_ContactsSheet> {
  late Future<List<LadderContact>> _contacts = _load();

  Future<List<LadderContact>> _load() => ref
      .read(ladderServiceProvider)
      .groupContacts(ladderId: widget.ladderId, groupId: widget.group.id);

  Future<void> _open(String digits) async {
    final opened =
        await ref.read(ladderLinkOpenerProvider)('https://wa.me/$digits');
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Não foi possível abrir o WhatsApp.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return LadderSheetFrame(
      title: 'Chamar no WhatsApp',
      subtitle: 'Combine o jogo com o grupo. A data vale quando for '
          'proposta e aceita no app.',
      children: [
        FutureBuilder<List<LadderContact>>(
          future: _contacts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LadderNote(friendlyErrorMessage(
                    snapshot.error ?? StateError('contacts'),
                    action: 'Não foi possível carregar os contatos',
                    logReason: 'ladder_group_contacts',
                  )),
                  TextButton(
                    onPressed: () => setState(() => _contacts = _load()),
                    child: const Text('Tentar de novo'),
                  ),
                ],
              );
            }
            final byUid = {
              for (final c in snapshot.data ?? const <LadderContact>[])
                c.uid: c.whatsapp,
            };
            return Column(
              children: [
                for (final a in group.athletes)
                  if (a.uid != widget.uid)
                    ListTile(
                      key: Key('ladder-contact-${a.uid}'),
                      contentPadding: EdgeInsets.zero,
                      leading: LadderAvatar(
                        name: a.name,
                        photoUrl: a.photoUrl,
                        size: 36,
                      ),
                      title: Text(a.name),
                      subtitle: (byUid[a.uid] ?? '').isEmpty
                          ? const Text('Sem WhatsApp no cadastro')
                          : null,
                      trailing: (byUid[a.uid] ?? '').isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Abrir WhatsApp',
                              onPressed: () => _open(byUid[a.uid]!),
                              icon: const Icon(Icons.chat_rounded),
                            ),
                    ),
              ],
            );
          },
        ),
      ],
    );
  }
}
