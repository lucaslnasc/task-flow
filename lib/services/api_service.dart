import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';

/// Resultado padronizado para login e cadastro.
class AuthResult {
  final bool sucesso;
  final String? mensagem;

  const AuthResult._({
    required this.sucesso,
    this.mensagem,
  });

  const AuthResult.ok() : this._(sucesso: true);

  const AuthResult.erro(String mensagem)
      : this._(sucesso: false, mensagem: mensagem);
}

/// Erro padronizado para falhas de comunicacao com a API.
class ApiException implements Exception {
  final String mensagem;

  const ApiException(this.mensagem);

  @override
  String toString() {
    return mensagem;
  }
}

/// Dados da sessao usada para filtrar tarefas por usuario.
class UsuarioSessao {
  final int id;
  final String nome;
  final String email;
  final bool visitante;

  const UsuarioSessao({
    required this.id,
    required this.nome,
    required this.email,
    required this.visitante,
  });

  static const UsuarioSessao visitantePadrao = UsuarioSessao(
    id: 0,
    nome: 'Visitante',
    email: 'visitante@taskflow.local',
    visitante: true,
  );
}

/// Resultado da listagem de tarefas retornada pela API.
class TaskListResult {
  final List<Task> tarefas;
  final int totalPendentes;

  const TaskListResult({
    required this.tarefas,
    required this.totalPendentes,
  });
}

/// Cliente HTTP responsavel por autenticar e consumir a API shelf do TaskFlow.
class ApiService {
  static const String _chaveToken = 'taskflow_token';
  static const String _chaveUsuarioId = 'taskflow_usuario_id';
  static const String _chaveUsuarioNome = 'taskflow_usuario_nome';
  static const String _chaveUsuarioEmail = 'taskflow_usuario_email';
  static const String _chaveVisitante = 'taskflow_visitante';
  static const String _apiUrlConfigurada = String.fromEnvironment(
    'TASKFLOW_API_URL',
  );

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Realiza login na API shelf pelo email e senha cadastrados.
  Future<AuthResult> login(String email, String senha) async {
    try {
      final http.Response response = await _enviar(
        'POST',
        '/auth/login',
        body: {
          'email': email,
          'senha': senha,
        },
      );

      if (_statusOk(response.statusCode)) {
        await _salvarSessaoDaResposta(response);
        return const AuthResult.ok();
      }

      return AuthResult.erro(
          _mensagemErro(response, 'Não foi possível entrar.'));
    } catch (_) {
      return const AuthResult.erro(
        'Não foi possível conectar à API. Rode o servidor shelf primeiro.',
      );
    }
  }

  /// Cria uma conta na API shelf e inicia a sessao do novo usuario.
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
  }) async {
    try {
      final http.Response response = await _enviar(
        'POST',
        '/auth/register',
        body: {
          'nome': nome,
          'email': email,
          'senha': senha,
        },
      );

      if (_statusOk(response.statusCode)) {
        await _salvarSessaoDaResposta(response);
        return const AuthResult.ok();
      }

      return AuthResult.erro(
        _mensagemErro(response, 'Não foi possível criar a conta.'),
      );
    } catch (_) {
      return const AuthResult.erro(
        'Não foi possível conectar à API. Rode o servidor shelf primeiro.',
      );
    }
  }

  /// Inicia uma sessao de visitante pela API.
  Future<AuthResult> entrarSemLogin() async {
    try {
      final http.Response response = await _enviar('POST', '/auth/guest');

      if (_statusOk(response.statusCode)) {
        await _salvarSessaoDaResposta(response);
        return const AuthResult.ok();
      }

      return AuthResult.erro(
        _mensagemErro(response, 'Não foi possível entrar como visitante.'),
      );
    } catch (_) {
      return const AuthResult.erro(
        'Não foi possível conectar à API. Rode o servidor shelf primeiro.',
      );
    }
  }

  /// Remove os dados salvos localmente para encerrar a sessao.
  Future<void> logout() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chaveToken);
    await prefs.remove(_chaveUsuarioId);
    await prefs.remove(_chaveUsuarioNome);
    await prefs.remove(_chaveUsuarioEmail);
    await prefs.remove(_chaveVisitante);
  }

  /// Recupera a sessao atual; sem sessao, usa o visitante por seguranca.
  Future<UsuarioSessao> obterSessaoAtual() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int? id = prefs.getInt(_chaveUsuarioId);

    if (id == null) {
      return UsuarioSessao.visitantePadrao;
    }

    return UsuarioSessao(
      id: id,
      nome: prefs.getString(_chaveUsuarioNome) ??
          UsuarioSessao.visitantePadrao.nome,
      email: prefs.getString(_chaveUsuarioEmail) ??
          UsuarioSessao.visitantePadrao.email,
      visitante: prefs.getBool(_chaveVisitante) ?? id == 0,
    );
  }

  /// Recupera o token local atual, caso exista.
  Future<String?> obterToken() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(_chaveToken);
  }

  /// Busca tarefas na API, incluindo total de pendentes do usuario.
  Future<TaskListResult> buscarTarefas({
    required String categoria,
    required bool mostrarConcluidas,
  }) async {
    final http.Response response = await _enviar(
      'GET',
      '/tarefas',
      autenticado: true,
      queryParameters: {
        'categoria': categoria,
        'mostrarConcluidas': mostrarConcluidas.toString(),
      },
    );

    if (!_statusOk(response.statusCode)) {
      throw ApiException(
        _mensagemErro(response, 'Não foi possível carregar as tarefas.'),
      );
    }

    final Map<String, dynamic> json = _decodeMap(response);
    final List<dynamic> itens = json['tarefas'] as List<dynamic>? ?? [];

    return TaskListResult(
      tarefas: itens
          .map((item) => Task.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      totalPendentes: json['totalPendentes'] as int? ?? 0,
    );
  }

  /// Cria uma tarefa pela API.
  Future<Task> criarTarefa(Task tarefa) async {
    final http.Response response = await _enviar(
      'POST',
      '/tarefas',
      autenticado: true,
      body: tarefa.toJson(),
    );

    if (response.statusCode != 201) {
      throw ApiException(
        _mensagemErro(response, 'Não foi possível salvar a tarefa.'),
      );
    }

    return Task.fromJson(_decodeMap(response));
  }

  /// Atualiza apenas o estado de conclusao de uma tarefa.
  Future<Task> marcarConcluida(int id, bool concluida) async {
    final http.Response response = await _enviar(
      'PATCH',
      '/tarefas/$id/conclusao',
      autenticado: true,
      body: {
        'concluida': concluida,
      },
    );

    if (!_statusOk(response.statusCode)) {
      throw ApiException(
        _mensagemErro(response, 'Não foi possível atualizar a tarefa.'),
      );
    }

    return Task.fromJson(_decodeMap(response));
  }

  /// Exclui uma tarefa pela API.
  Future<void> deletarTarefa(int id) async {
    final http.Response response = await _enviar(
      'DELETE',
      '/tarefas/$id',
      autenticado: true,
    );

    if (response.statusCode != 204) {
      throw ApiException(
        _mensagemErro(response, 'Não foi possível excluir a tarefa.'),
      );
    }
  }

  Future<http.Response> _enviar(
    String metodo,
    String caminho, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool autenticado = false,
  }) async {
    final Uri uri = _montarUri(caminho, queryParameters: queryParameters);
    final Map<String, String> headers = {
      'Content-Type': 'application/json; charset=utf-8',
    };

    if (autenticado) {
      final String? token = await obterToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    final Object? encodedBody = body == null ? null : jsonEncode(body);

    switch (metodo) {
      case 'GET':
        return _client.get(uri, headers: headers);
      case 'POST':
        return _client.post(uri, headers: headers, body: encodedBody);
      case 'PATCH':
        return _client.patch(uri, headers: headers, body: encodedBody);
      case 'DELETE':
        return _client.delete(uri, headers: headers);
      default:
        throw ApiException('Método HTTP não suportado: $metodo');
    }
  }

  Uri _montarUri(
    String caminho, {
    Map<String, String>? queryParameters,
  }) {
    final String base = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;

    return Uri.parse('$base$caminho').replace(
      queryParameters: queryParameters,
    );
  }

  static String get _baseUrl {
    if (_apiUrlConfigurada.isNotEmpty) {
      return _apiUrlConfigurada;
    }

    if (kIsWeb) {
      return 'http://localhost:8080';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }

    return 'http://localhost:8080';
  }

  Future<void> _salvarSessaoDaResposta(http.Response response) async {
    final Map<String, dynamic> json = _decodeMap(response);
    final Map<String, dynamic> usuario = Map<String, dynamic>.from(
      json['usuario'] as Map,
    );

    await _salvarSessao(
      token: json['token'] as String,
      id: usuario['id'] as int,
      nome: usuario['nome'] as String,
      email: usuario['email'] as String,
      visitante: usuario['visitante'] as bool? ?? false,
    );
  }

  /// Persiste a sessao atual em SharedPreferences.
  Future<void> _salvarSessao({
    required String token,
    required int id,
    required String nome,
    required String email,
    required bool visitante,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveToken, token);
    await prefs.setInt(_chaveUsuarioId, id);
    await prefs.setString(_chaveUsuarioNome, nome);
    await prefs.setString(_chaveUsuarioEmail, email);
    await prefs.setBool(_chaveVisitante, visitante);
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Resposta inválida da API.');
    }

    return decoded;
  }

  String _mensagemErro(http.Response response, String padrao) {
    try {
      final Map<String, dynamic> json = _decodeMap(response);
      return json['mensagem'] as String? ?? padrao;
    } catch (_) {
      return padrao;
    }
  }

  bool _statusOk(int statusCode) {
    return statusCode >= 200 && statusCode < 300;
  }
}
