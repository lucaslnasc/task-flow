import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Tela de cadastro local para criar usuarios do TaskFlow.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  /// Cria o estado com controllers, validadores e envio assíncrono.
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

/// Estado da tela de cadastro.
class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nomeController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _senhaController = TextEditingController();
  final TextEditingController _confirmarSenhaController =
      TextEditingController();
  final ApiService _apiService = ApiService();
  bool _carregando = false;

  /// Libera controllers ao sair da tela.
  @override
  void dispose() {
    _nomeController.dispose();
    _emailController.dispose();
    _senhaController.dispose();
    _confirmarSenhaController.dispose();
    super.dispose();
  }

  /// Valida e cria a conta local.
  Future<void> _cadastrar() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _carregando = true;
    });

    final AuthResult resultado = await _apiService.cadastrar(
      nome: _nomeController.text.trim(),
      email: _emailController.text.trim(),
      senha: _senhaController.text,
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
          content: Text(resultado.mensagem ?? 'Não foi possível cadastrar.'),
        ),
      );
    }
  }

  /// Valida nome obrigatorio.
  String? _validarNome(String? valor) {
    final String texto = valor?.trim() ?? '';
    if (texto.isEmpty) {
      return 'Informe seu nome';
    }

    if (texto.length < 2) {
      return 'Use pelo menos 2 caracteres';
    }

    return null;
  }

  /// Valida email com @.
  String? _validarEmail(String? valor) {
    final String texto = valor?.trim() ?? '';
    if (texto.isEmpty) {
      return 'Informe o email';
    }

    if (!texto.contains('@')) {
      return 'Informe um email válido';
    }

    return null;
  }

  /// Valida senha minima para cadastro.
  String? _validarSenha(String? valor) {
    final String texto = valor ?? '';
    if (texto.isEmpty) {
      return 'Informe a senha';
    }

    if (texto.length < 6) {
      return 'Use pelo menos 6 caracteres';
    }

    return null;
  }

  /// Confirma que a senha digitada foi repetida corretamente.
  String? _validarConfirmacao(String? valor) {
    if (valor != _senhaController.text) {
      return 'As senhas não conferem';
    }

    return null;
  }

  /// Monta a tela visual de cadastro.
  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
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
                    Icon(
                      Icons.person_add_alt_1,
                      size: 52,
                      color: cores.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nova conta',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Suas tarefas ficam separadas pelo email cadastrado.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _nomeController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nome',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: _validarNome,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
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
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Senha',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: _validarSenha,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmarSenhaController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirmar senha',
                        prefixIcon: Icon(Icons.lock_reset),
                      ),
                      validator: _validarConfirmacao,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _carregando ? null : _cadastrar,
                      icon: _carregando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.person_add_alt_1),
                      label: Text(_carregando ? 'Criando...' : 'Criar conta'),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed:
                          _carregando ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Voltar para login'),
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
