/// Os três passos reais do carregamento pós-login, na ordem em que rodam.
///
/// É tudo o que a tela de loading pode afirmar: nada de porcentagem.
enum PostLoginStep {
  /// Renova a sessão e, em conta nova, garante o documento do usuário.
  account,

  /// Descobre os papéis da conta e qual está ativo.
  access,

  /// Carrega o perfil do atleta.
  profile,
}

enum PostLoginStepPhase { started, finished }
