import 'dart:convert';
import 'dart:io';

/// Erro usado quando a requisicao tem dados incompletos ou invalidos.
class ValidationException implements Exception {
  final String mensagem;

  const ValidationException(this.mensagem);
}

/// Erro usado quando a requisicao conflita com dados existentes.
class ConflictException implements Exception {
  final String mensagem;

  const ConflictException(this.mensagem);
}

/// Armazenamento simples em JSON para a API shelf do TaskFlow.
class TaskflowDataStore {
  final File arquivo;

  Map<String, dynamic> _estado = _estadoVazio();

  TaskflowDataStore(this.arquivo);

  /// Carrega o arquivo JSON ou cria uma base vazia quando ele ainda nao existe.
  Future<void> inicializar() async {
    if (await arquivo.exists()) {
      final String conteudo = await arquivo.readAsString();
      if (conteudo.trim().isNotEmpty) {
        _estado = jsonDecode(conteudo) as Map<String, dynamic>;
      }
    }

    _normalizarEstado();
    await _salvar();
  }

  /// Usuario fixo usado quando a pessoa entra sem cadastro.
  Map<String, dynamic> visitante() {
    return {
      'id': 0,
      'nome': 'Visitante',
      'email': 'visitante@taskflow.local',
      'visitante': true,
    };
  }

  /// Confere se o id do token pertence a um usuario conhecido.
  bool usuarioExiste(int id) {
    if (id == 0) {
      return true;
    }

    return _usuarios.any((usuario) => usuario['id'] == id);
  }

  /// Busca usuario por email e senha.
  Future<Map<String, dynamic>?> autenticarUsuario({
    required String email,
    required String senha,
  }) async {
    final String emailNormalizado = _normalizarEmail(email);
    final Map<String, dynamic>? usuario = _usuarios
        .where(
          (usuario) =>
              usuario['email'] == emailNormalizado && usuario['senha'] == senha,
        )
        .cast<Map<String, dynamic>?>()
        .firstOrNull;

    if (usuario == null) {
      return null;
    }

    return _usuarioPublico(usuario);
  }

  /// Cadastra um usuario novo.
  Future<Map<String, dynamic>> cadastrarUsuario({
    required String nome,
    required String email,
    required String senha,
  }) async {
    final String nomeLimpo = nome.trim();
    final String emailNormalizado = _normalizarEmail(email);

    if (nomeLimpo.length < 2) {
      throw const ValidationException('Informe um nome válido.');
    }

    if (!emailNormalizado.contains('@')) {
      throw const ValidationException('Informe um email válido.');
    }

    if (senha.length < 6) {
      throw const ValidationException('Use pelo menos 6 caracteres na senha.');
    }

    final bool jaCadastrado = _usuarios.any(
      (usuario) => usuario['email'] == emailNormalizado,
    );

    if (jaCadastrado) {
      throw const ConflictException('Este email já está cadastrado.');
    }

    final Map<String, dynamic> usuario = {
      'id': _proximoId('usuario'),
      'nome': nomeLimpo,
      'email': emailNormalizado,
      'senha': senha,
      'criadoEm': DateTime.now().toIso8601String(),
    };

    _usuarios.add(usuario);
    await _salvar();

    return _usuarioPublico(usuario);
  }

  /// Lista tarefas do usuario autenticado com filtros opcionais.
  Future<Map<String, dynamic>> listarTarefas({
    required int usuarioId,
    String? categoria,
    required bool mostrarConcluidas,
  }) async {
    await _garantirDadosExemplo(usuarioId);

    final List<Map<String, dynamic>> todas = _tarefasDoUsuario(usuarioId);
    Iterable<Map<String, dynamic>> filtradas = todas;

    if (categoria != null && categoria.isNotEmpty && categoria != 'Todos') {
      filtradas = filtradas.where(
        (tarefa) => tarefa['categoria'] == categoria,
      );
    }

    if (!mostrarConcluidas) {
      filtradas = filtradas.where((tarefa) => tarefa['concluida'] != true);
    }

    final List<Map<String, dynamic>> tarefas =
        filtradas.map(_tarefaPublica).toList();
    _ordenarTarefas(tarefas);

    return {
      'tarefas': tarefas,
      'totalPendentes':
          todas.where((tarefa) => tarefa['concluida'] != true).length,
    };
  }

  /// Cria uma tarefa comum, urgente ou recorrente.
  Future<Map<String, dynamic>> criarTarefa({
    required int usuarioId,
    required Map<String, dynamic> dados,
  }) async {
    final Map<String, dynamic> tarefa = _normalizarTarefa(usuarioId, dados);
    tarefa['id'] = _proximoId('tarefa');

    _tarefas.add(tarefa);
    await _salvar();

    return _tarefaPublica(tarefa);
  }

  /// Altera apenas o estado de conclusao de uma tarefa.
  Future<Map<String, dynamic>?> marcarConcluida({
    required int usuarioId,
    required int tarefaId,
    required bool concluida,
  }) async {
    final int indice = _tarefas.indexWhere(
      (tarefa) => tarefa['id'] == tarefaId && tarefa['usuarioId'] == usuarioId,
    );

    if (indice == -1) {
      return null;
    }

    final Map<String, dynamic> tarefa = Map<String, dynamic>.from(
      _tarefas[indice],
    );
    tarefa['concluida'] = concluida;
    _tarefas[indice] = tarefa;

    await _salvar();
    return _tarefaPublica(tarefa);
  }

  /// Remove uma tarefa do usuario autenticado.
  Future<bool> deletarTarefa({
    required int usuarioId,
    required int tarefaId,
  }) async {
    final int quantidadeAntes = _tarefas.length;
    _tarefas.removeWhere(
      (tarefa) => tarefa['id'] == tarefaId && tarefa['usuarioId'] == usuarioId,
    );

    final bool removeu = _tarefas.length != quantidadeAntes;
    if (removeu) {
      await _salvar();
    }

    return removeu;
  }

  List<Map<String, dynamic>> get _usuarios {
    return (_estado['usuarios'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  List<Map<String, dynamic>> get _tarefas {
    return (_estado['tarefas'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  Map<String, dynamic> get _configuracoes {
    return _estado['configuracoes'] as Map<String, dynamic>;
  }

  Map<String, dynamic> get _proximosIds {
    return _estado['proximosIds'] as Map<String, dynamic>;
  }

  Future<void> _garantirDadosExemplo(int usuarioId) async {
    final String chave = 'dados_exemplo_inseridos_$usuarioId';
    if (_configuracoes[chave] == true) {
      return;
    }

    final bool usuarioTemTarefas = _tarefas.any(
      (tarefa) => tarefa['usuarioId'] == usuarioId,
    );

    if (!usuarioTemTarefas) {
      final DateTime agora = DateTime.now();
      final DateTime hoje = DateTime(agora.year, agora.month, agora.day);
      final DateTime amanha = hoje.add(const Duration(days: 1));

      for (final Map<String, dynamic> exemplo in [
        {
          'titulo': 'Estudar Flutter',
          'descricao': 'Revisar widgets, rotas e estado com setState.',
          'categoria': 'Estudos',
          'dataVencimento': _formatarData(amanha),
          'tipo': 'task',
        },
        {
          'titulo': 'Entregar trabalho final',
          'descricao': 'Enviar o projeto TaskFlow completo.',
          'categoria': 'Estudos',
          'dataVencimento': _formatarData(hoje),
          'tipo': 'urgent',
          'prioridade': 'crítica',
        },
        {
          'titulo': 'Beber 2L de água',
          'descricao': 'Manter a hidratação diária com lembrete diário.',
          'categoria': 'Saúde',
          'dataVencimento': _formatarData(hoje),
          'tipo': 'recurring',
          'intervaloDias': 1,
        },
        {
          'titulo': 'Configurar ambiente Flutter',
          'descricao': 'SDK, emulador e dependencias prontos.',
          'categoria': 'Estudos',
          'dataVencimento': _formatarData(hoje),
          'tipo': 'task',
          'concluida': true,
        },
      ]) {
        final Map<String, dynamic> tarefa = _normalizarTarefa(
          usuarioId,
          exemplo,
        );
        tarefa['id'] = _proximoId('tarefa');
        _tarefas.add(tarefa);
      }
    }

    _configuracoes[chave] = true;
    await _salvar();
  }

  Map<String, dynamic> _normalizarTarefa(
    int usuarioId,
    Map<String, dynamic> dados,
  ) {
    final String titulo = _textoObrigatorio(
      dados,
      'titulo',
      'Informe o título da tarefa.',
    );
    if (titulo.length < 3) {
      throw const ValidationException('Use pelo menos 3 caracteres no título.');
    }

    final String categoria = _textoObrigatorio(
      dados,
      'categoria',
      'Informe a categoria da tarefa.',
    );
    final String dataVencimento = _textoObrigatorio(
      dados,
      'dataVencimento',
      'Informe a data de vencimento.',
    );

    if (DateTime.tryParse(dataVencimento) == null) {
      throw const ValidationException('Informe uma data válida.');
    }

    final String tipo = _tipoValido(dados['tipo'] as String? ?? 'task');
    final Map<String, dynamic> tarefa = {
      'usuarioId': usuarioId,
      'titulo': titulo,
      'descricao': (dados['descricao'] as String? ?? '').trim(),
      'categoria': categoria,
      'dataVencimento': dataVencimento,
      'concluida': _lerBool(dados['concluida']),
      'tipo': tipo,
      'prioridade': null,
      'intervaloDias': null,
    };

    if (tipo == 'urgent') {
      tarefa['prioridade'] = (dados['prioridade'] as String? ?? 'alta').trim();
    }

    if (tipo == 'recurring') {
      final int intervaloDias = _lerInteiro(dados['intervaloDias']) ??
          _lerInteiro(dados['intervalo_dias']) ??
          1;
      if (intervaloDias <= 0) {
        throw const ValidationException(
          'O intervalo da tarefa recorrente deve ser maior que zero.',
        );
      }
      tarefa['intervaloDias'] = intervaloDias;
    }

    return tarefa;
  }

  String _textoObrigatorio(
    Map<String, dynamic> dados,
    String campo,
    String mensagem,
  ) {
    final String texto = (dados[campo] as String? ?? '').trim();
    if (texto.isEmpty) {
      throw ValidationException(mensagem);
    }

    return texto;
  }

  String _tipoValido(String tipo) {
    if (tipo == 'task' || tipo == 'urgent' || tipo == 'recurring') {
      return tipo;
    }

    throw const ValidationException('Tipo de tarefa inválido.');
  }

  bool _lerBool(dynamic valor) {
    if (valor is bool) {
      return valor;
    }

    if (valor is int) {
      return valor == 1;
    }

    return false;
  }

  int? _lerInteiro(dynamic valor) {
    if (valor is int) {
      return valor;
    }

    if (valor is String) {
      return int.tryParse(valor);
    }

    return null;
  }

  List<Map<String, dynamic>> _tarefasDoUsuario(int usuarioId) {
    return _tarefas
        .where((tarefa) => tarefa['usuarioId'] == usuarioId)
        .map((tarefa) => Map<String, dynamic>.from(tarefa))
        .toList();
  }

  Map<String, dynamic> _usuarioPublico(Map<String, dynamic> usuario) {
    return {
      'id': usuario['id'],
      'nome': usuario['nome'],
      'email': usuario['email'],
      'visitante': false,
    };
  }

  Map<String, dynamic> _tarefaPublica(Map<String, dynamic> tarefa) {
    final Map<String, dynamic> publica = Map<String, dynamic>.from(tarefa);
    publica.remove('usuarioId');
    return publica;
  }

  void _ordenarTarefas(List<Map<String, dynamic>> tarefas) {
    tarefas.sort((a, b) {
      final int pesoA = a['tipo'] == 'urgent' ? 0 : 1;
      final int pesoB = b['tipo'] == 'urgent' ? 0 : 1;

      if (pesoA != pesoB) {
        return pesoA.compareTo(pesoB);
      }

      final DateTime dataA = DateTime.parse(a['dataVencimento'] as String);
      final DateTime dataB = DateTime.parse(b['dataVencimento'] as String);
      return dataA.compareTo(dataB);
    });
  }

  int _proximoId(String chave) {
    final int id = _proximosIds[chave] as int? ?? 1;
    _proximosIds[chave] = id + 1;
    return id;
  }

  String _normalizarEmail(String email) {
    return email.trim().toLowerCase();
  }

  String _formatarData(DateTime data) {
    return data.toIso8601String().split('T').first;
  }

  Future<void> _salvar() async {
    await arquivo.parent.create(recursive: true);
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    await arquivo.writeAsString(encoder.convert(_estado));
  }

  void _normalizarEstado() {
    _estado['usuarios'] = (_estado['usuarios'] as List<dynamic>? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map<dynamic, dynamic>))
        .toList();
    _estado['tarefas'] = (_estado['tarefas'] as List<dynamic>? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map<dynamic, dynamic>))
        .toList();
    _estado['configuracoes'] = Map<String, dynamic>.from(
      _estado['configuracoes'] as Map<dynamic, dynamic>? ?? {},
    );
    _estado['proximosIds'] = Map<String, dynamic>.from(
      _estado['proximosIds'] as Map<dynamic, dynamic>? ?? {},
    );

    _sincronizarProximoId('usuario', _usuarios);
    _sincronizarProximoId('tarefa', _tarefas);
  }

  void _sincronizarProximoId(String chave, List<Map<String, dynamic>> itens) {
    int maiorId = 0;
    for (final Map<String, dynamic> item in itens) {
      final int? id = item['id'] as int?;
      if (id != null && id > maiorId) {
        maiorId = id;
      }
    }

    final int atual = _proximosIds[chave] as int? ?? 1;
    if (atual <= maiorId) {
      _proximosIds[chave] = maiorId + 1;
    } else {
      _proximosIds[chave] = atual;
    }
  }

  static Map<String, dynamic> _estadoVazio() {
    return {
      'usuarios': <Map<String, dynamic>>[],
      'tarefas': <Map<String, dynamic>>[],
      'configuracoes': <String, dynamic>{},
      'proximosIds': <String, dynamic>{
        'usuario': 1,
        'tarefa': 1,
      },
    };
  }
}

extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final Iterator<T> iterator = this.iterator;
    if (iterator.moveNext()) {
      return iterator.current;
    }

    return null;
  }
}
