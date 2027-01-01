/// O que falta no formulário de login; `null` no campo que está certo.
typedef LoginFormErrors = ({String? email, String? password});

final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

bool isLoginEmailValid(String email) => _email.hasMatch(email.trim());

LoginFormErrors checkLoginForm({
  required String email,
  required String password,
}) =>
    (
      email: email.trim().isEmpty
          ? 'Informe o e-mail'
          : isLoginEmailValid(email)
              ? null
              : 'E-mail inválido',
      password: password.isEmpty ? 'Informe a senha' : null,
    );
