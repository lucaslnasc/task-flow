import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'taskflow_data_store.dart';

/// API HTTP do TaskFlow construída com shelf.
class TaskflowApi {
  final TaskflowDataStore store;

  const TaskflowApi(this.store);

  /// Handler principal usado pelo binario do servidor.
  Handler get handler {
    final Router router = Router()
      ..get('/health', _health)
      ..post('/auth/login', _login)
      ..post('/auth/register', _register)
      ..post('/auth/guest', _guest)
      ..get('/tarefas', _listarTarefas)
      ..post('/tarefas', _criarTarefa)
      ..patch('/tarefas/<id>/conclusao', _marcarConcluida)
      ..delete('/tarefas/<id>', _deletarTarefa)
      ..all('/<ignored|.*>', _rotaNaoEncontrada);

    return const Pipeline()
        .addMiddleware(_cors())
        .addMiddleware(logRequests())
        .addHandler(router.call);
  }

  Response _health(Request request) {
    return _json({
      'status': 'ok',
      'servico': 'taskflow-api',
    });
  }

  Future<Response> _login(Request request) async {
    try {
      final Map<String, dynamic> body = await _lerJson(request);
      final Map<String, dynamic>? usuario = await store.autenticarUsuario(
        email: body['email'] as String? ?? '',
        senha: body['senha'] as String? ?? '',
      );

      if (usuario == null) {
        return _erro(401, 'Email ou senha inválidos.');
      }

      return _json(_payloadAutenticacao(usuario));
    } on FormatException {
      return _erro(400, 'Envie um JSON válido.');
    }
  }

  Future<Response> _register(Request request) async {
    try {
      final Map<String, dynamic> body = await _lerJson(request);
      final Map<String, dynamic> usuario = await store.cadastrarUsuario(
        nome: body['nome'] as String? ?? '',
        email: body['email'] as String? ?? '',
        senha: body['senha'] as String? ?? '',
      );

      return _json(_payloadAutenticacao(usuario), statusCode: 201);
    } on ConflictException catch (erro) {
      return _erro(409, erro.mensagem);
    } on ValidationException catch (erro) {
      return _erro(400, erro.mensagem);
    } on FormatException {
      return _erro(400, 'Envie um JSON válido.');
    }
  }

  Response _guest(Request request) {
    return _json(_payloadAutenticacao(store.visitante()));
  }

  Future<Response> _listarTarefas(Request request) async {
    final int? usuarioId = _usuarioIdAutenticado(request);
    if (usuarioId == null || !store.usuarioExiste(usuarioId)) {
      return _erro(401, 'Sessão inválida ou expirada.');
    }

    final Map<String, String> query = request.url.queryParameters;
    final Map<String, dynamic> resultado = await store.listarTarefas(
      usuarioId: usuarioId,
      categoria: query['categoria'],
      mostrarConcluidas: query['mostrarConcluidas'] == 'true',
    );

    return _json(resultado);
  }

  Future<Response> _criarTarefa(Request request) async {
    final int? usuarioId = _usuarioIdAutenticado(request);
    if (usuarioId == null || !store.usuarioExiste(usuarioId)) {
      return _erro(401, 'Sessão inválida ou expirada.');
    }

    try {
      final Map<String, dynamic> body = await _lerJson(request);
      final Map<String, dynamic> tarefa = await store.criarTarefa(
        usuarioId: usuarioId,
        dados: body,
      );

      return _json(tarefa, statusCode: 201);
    } on ValidationException catch (erro) {
      return _erro(400, erro.mensagem);
    } on FormatException {
      return _erro(400, 'Envie um JSON válido.');
    }
  }

  Future<Response> _marcarConcluida(Request request, String id) async {
    final int? usuarioId = _usuarioIdAutenticado(request);
    if (usuarioId == null || !store.usuarioExiste(usuarioId)) {
      return _erro(401, 'Sessão inválida ou expirada.');
    }

    final int? tarefaId = int.tryParse(id);
    if (tarefaId == null) {
      return _erro(400, 'Id de tarefa inválido.');
    }

    try {
      final Map<String, dynamic> body = await _lerJson(request);
      final bool? concluida = _lerBool(body['concluida']);
      if (concluida == null) {
        return _erro(400, 'Informe o estado de conclusão.');
      }

      final Map<String, dynamic>? tarefa = await store.marcarConcluida(
        usuarioId: usuarioId,
        tarefaId: tarefaId,
        concluida: concluida,
      );

      if (tarefa == null) {
        return _erro(404, 'Tarefa não encontrada.');
      }

      return _json(tarefa);
    } on FormatException {
      return _erro(400, 'Envie um JSON válido.');
    }
  }

  Future<Response> _deletarTarefa(Request request, String id) async {
    final int? usuarioId = _usuarioIdAutenticado(request);
    if (usuarioId == null || !store.usuarioExiste(usuarioId)) {
      return _erro(401, 'Sessão inválida ou expirada.');
    }

    final int? tarefaId = int.tryParse(id);
    if (tarefaId == null) {
      return _erro(400, 'Id de tarefa inválido.');
    }

    final bool removeu = await store.deletarTarefa(
      usuarioId: usuarioId,
      tarefaId: tarefaId,
    );

    if (!removeu) {
      return _erro(404, 'Tarefa não encontrada.');
    }

    return Response(204);
  }

  Response _rotaNaoEncontrada(Request request) {
    return _erro(404, 'Rota não encontrada.');
  }

  Map<String, dynamic> _payloadAutenticacao(Map<String, dynamic> usuario) {
    final int id = usuario['id'] as int;
    return {
      'token': id == 0 ? 'visitante' : 'usuario_$id',
      'usuario': usuario,
    };
  }

  int? _usuarioIdAutenticado(Request request) {
    final String authorization =
        request.headers[HttpHeaders.authorizationHeader] ?? '';
    final List<String> partes = authorization.split(' ');
    final String token =
        partes.length == 2 && partes.first.toLowerCase() == 'bearer'
            ? partes.last
            : authorization;

    if (token == 'visitante') {
      return 0;
    }

    if (token.startsWith('usuario_')) {
      return int.tryParse(token.substring('usuario_'.length));
    }

    return null;
  }

  Future<Map<String, dynamic>> _lerJson(Request request) async {
    final String body = await request.readAsString();
    if (body.trim().isEmpty) {
      return <String, dynamic>{};
    }

    final Object? decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('JSON precisa ser um objeto.');
    }

    return decoded;
  }

  bool? _lerBool(dynamic valor) {
    if (valor is bool) {
      return valor;
    }

    if (valor is int) {
      return valor == 1;
    }

    return null;
  }

  Response _json(Object body, {int statusCode = 200}) {
    return Response(
      statusCode,
      body: jsonEncode(body),
      headers: const {
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      },
    );
  }

  Response _erro(int statusCode, String mensagem) {
    return _json(
      {'mensagem': mensagem},
      statusCode: statusCode,
    );
  }
}

Middleware _cors() {
  const Map<String, String> headers = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  };

  return (Handler innerHandler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: headers);
      }

      final Response response = await innerHandler(request);
      return response.change(
        headers: {
          ...response.headers,
          ...headers,
        },
      );
    };
  };
}
