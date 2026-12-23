import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/deep_link/app_deep_link_logic.dart';
import 'package:nexago_app/core/deep_link/app_domains.dart';

/// No iOS quem decide se o link abre o app é este arquivo, servido pelo portal
/// do atleta, e ele vale na hora para os builds já instalados.
const _aasaPath =
    '../frontend/projects/athlete/public/.well-known/apple-app-site-association';

/// Curinga da Apple: `*` = qualquer trecho (inclusive `/`), `?` = 1 caractere.
bool _matchesPattern(String pattern, String value) {
  final source = pattern.split('').map((char) {
    return switch (char) {
      '*' => '.*',
      '?' => '.',
      _ => RegExp.escape(char),
    };
  }).join();
  return RegExp('^$source\$').hasMatch(value);
}

bool _matchesComponent(Map<String, dynamic> component, Uri uri) {
  if (!_matchesPattern(component['/'] as String? ?? '*', uri.path)) {
    return false;
  }
  final query = component['?'] as Map<String, dynamic>? ?? const {};
  return query.entries.every((entry) {
    final value = uri.queryParameters[entry.key];
    return value != null && _matchesPattern(entry.value as String, value);
  });
}

void main() {
  final json =
      jsonDecode(File(_aasaPath).readAsStringSync()) as Map<String, dynamic>;
  final applinks = json['applinks'] as Map<String, dynamic>;
  final details = (applinks['details'] as List).cast<Map<String, dynamic>>();
  final components =
      (details.single['components'] as List).cast<Map<String, dynamic>>();

  /// A primeira regra que casa decide, como no iOS.
  bool opensApp(String url) {
    final uri = Uri.parse(url);
    for (final component in components) {
      if (_matchesComponent(component, uri)) {
        return component['exclude'] != true;
      }
    }
    return false;
  }

  const portal = AppDomains.athletePortal;

  group('torneio no iPhone', () {
    test('link de inscrição abre o app, na inscrição', () {
      final link = AppShareLinks.tournamentRegistration('abc');
      expect(opensApp(link), isTrue);
      expect(
        resolveAppDeepLinkPath(Uri.parse(link)),
        '/torneios/abc/inscricao',
      );
    });

    test('link de inscrição com categoria também abre o app', () {
      expect(
        opensApp('$portal/torneios/abc/inscricao?categoryId=cat-1'),
        isTrue,
      );
    });

    test('link do torneio (compartilhado pelo app) abre o detalhe', () {
      final link = AppShareLinks.tournament('abc');
      expect(opensApp(link), isTrue);
      expect(resolveAppDeepLinkPath(Uri.parse(link)), '/torneios/abc');
    });

    // As abas do portal não têm todas uma rota igual no app.
    test('telas internas do torneio e a lista ficam no portal', () {
      for (final path in [
        '/torneios',
        '/torneios/',
        '/torneios/abc/equipes',
        '/torneios/abc/categorias/cat-1/tabela',
        '/torneios/abc/inscricao/pagamento',
      ]) {
        expect(opensApp('$portal$path'), isFalse, reason: path);
      }
    });

    // No iOS o app ainda não grava o `?squad=`: abrir nele perderia a
    // indicação do embaixador, que o portal guarda.
    test('link de embaixador fica no portal', () {
      expect(opensApp('$portal/torneios/abc?squad=SILVIO10'), isFalse);
      expect(opensApp('$portal/torneios/abc?squad=SILVIO10&via=qr'), isFalse);
      expect(opensApp('$portal/torneios/abc/inscricao?squad=X123'), isFalse);
    });

    test('link de vaga liberada fica no portal', () {
      expect(opensApp('$portal/vaga/pessoal?t=t1&c=c1'), isFalse);
      expect(opensApp('$portal/vaga/tok3n'), isFalse);
    });
  });

  test('os links que já abriam o app continuam abrindo', () {
    for (final path in [
      '/convite-dupla/tok',
      '/torneios-convite/inv-9',
      '/convite/bk-1',
      '/reservar/arena-1',
    ]) {
      expect(opensApp('$portal$path'), isTrue, reason: path);
      expect(
        resolveAppDeepLinkPath(Uri.parse('$portal$path')),
        isNotNull,
        reason: path,
      );
    }
    expect(opensApp('$portal/reservar'), isFalse);
  });
}
