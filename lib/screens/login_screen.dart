import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Tela inicial que permite login local ou entrada direta como visitante.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  /// Cria o estado mutavel que controla os campos e o carregamento do login.
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

/// Estado da LoginScreen com Form, controllers e chamada assíncrona da API.
class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _senhaController = TextEditingController();
  final ApiService _apiService = ApiService();
  bool _carregando = false;

  /// Libera os controllers quando a tela sai da arvore.
  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  /// Valida o formulario e tenta autenticar o usuario local.
  Future<void> _entrar() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _carregando = true;
    });

    final AuthResult resultado = await _apiService.login(
      _emailController.text.trim(),
      _senhaController.text.trim(),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _carregando = false;
    });

    if (resultado.sucesso) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(resultado.mensagem ?? 'Não foi possível entrar.')),
      );
    }
  }

  /// Inicia uma sessao de visitante com tarefas separadas das contas.
  Future<void> _entrarSemLogin() async {
    setState(() {
      _carregando = true;
    });

    final AuthResult resultado = await _apiService.entrarSemLogin();

    if (!mounted) {
      return;
    }

    setState(() {
      _carregando = false;
    });

    if (resultado.sucesso) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resultado.mensagem ?? 'Não foi possível entrar.'),
        ),
      );
    }
  }

  /// Valida se o email foi preenchido e contem o caractere @.
  String? _validarEmail(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'Informe o email';
    }

    if (!valor.contains('@')) {
      return 'Informe um email válido';
    }

    return null;
  }

  /// Valida se a senha foi informada.
  String? _validarSenha(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'Informe a senha';
    }

    return null;
  }

  /// Monta a interface visual do login com Image.asset e formulario.
  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cores.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.asset(
                        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
                        width: 64,
                        height: 64,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.task_alt,
                            size: 48,
                            color: cores.primary,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'TaskFlow',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Entre na sua conta para ver apenas as suas tarefas.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: _validarEmail,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _senhaController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Senha',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: _validarSenha,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _carregando ? null : _entrar,
                      icon: _carregando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: Text(_carregando ? 'Entrando...' : 'Entrar'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _carregando ? null : _entrarSemLogin,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Entrar sem login'),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _carregando
                          ? null
                          : () => Navigator.pushNamed(context, '/cadastro'),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Criar conta'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
