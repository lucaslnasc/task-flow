import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/task.dart';

/// Servico singleton responsavel pelo CRUD de tarefas no SQLite.
class DatabaseService {
  static final DatabaseService instancia = DatabaseService._interno();
  static Database? _database;
  static const String _tabelaUsuarios = 'usuarios';
  static const String _tabelaTarefas = 'tarefas';
  static const String _tabelaConfiguracoes = 'configuracoes';
  static const String _chaveDadosExemploInseridos = 'dados_exemplo_inseridos';

  DatabaseService._interno();

  /// Retorna sempre a mesma instancia para evitar multiplas conexoes.
  factory DatabaseService() {
    return instancia;
  }

  /// Abre o banco de dados de forma preguiçosa e reutiliza a conexao aberta.
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _iniciarBanco();
    return _database!;
  }

  /// Cria ou abre o arquivo taskflow.db no diretorio padrao do app.
  Future<Database> _iniciarBanco() async {
    final String caminhoBanco = await getDatabasesPath();
    final String caminhoCompleto = join(caminhoBanco, 'taskflow.db');

    return openDatabase(
      caminhoCompleto,
      version: 3,
      onCreate: _criarBanco,
      onUpgrade: _atualizarBanco,
    );
  }

  /// Cria a tabela tarefas com as colunas exigidas pela especificacao.
  Future<void> _criarBanco(Database db, int version) async {
    await _criarTabelaUsuarios(db);
    await db.execute('''
      CREATE TABLE $_tabelaTarefas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id INTEGER NOT NULL DEFAULT 0,
        titulo TEXT NOT NULL,
        descricao TEXT NOT NULL,
        categoria TEXT NOT NULL,
        data_vencimento TEXT NOT NULL,
        concluida INTEGER NOT NULL DEFAULT 0,
        tipo TEXT NOT NULL DEFAULT 'task',
        prioridade TEXT,
        intervalo_dias INTEGER
      )
    ''');
    await _criarTabelaConfiguracoes(db);
  }

  /// Cria tabelas adicionadas em versoes novas sem perder dados existentes.
  Future<void> _atualizarBanco(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _criarTabelaConfiguracoes(db);
      await _salvarConfiguracao(db, _chaveDadosExemploInseridos, '1');
    }

    if (oldVersion < 3) {
      await _criarTabelaUsuarios(db);
      await _adicionarColunaUsuarioEmTarefas(db);
      await _salvarConfiguracao(db, _chaveDadosExemploUsuario(0), '1');
    }
  }

  /// Cria a tabela local de usuarios usada por login e cadastro.
  Future<void> _criarTabelaUsuarios(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_tabelaUsuarios (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        senha TEXT NOT NULL,
        criado_em TEXT NOT NULL
      )
    ''');
  }

  /// Adiciona usuario_id em bancos antigos preservando tarefas ja existentes.
  Future<void> _adicionarColunaUsuarioEmTarefas(Database db) async {
    final bool existe = await _colunaExiste(db, _tabelaTarefas, 'usuario_id');
    if (!existe) {
      await db.execute(
        'ALTER TABLE $_tabelaTarefas '
        'ADD COLUMN usuario_id INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// Consulta a estrutura da tabela para evitar erro ao migrar mais de uma vez.
  Future<bool> _colunaExiste(
    Database db,
    String tabela,
    String coluna,
  ) async {
    final List<Map<String, dynamic>> colunas =
        await db.rawQuery('PRAGMA table_info($tabela)');
    return colunas.any((map) => map['name'] == coluna);
  }

  /// Cria a tabela de configuracoes simples usada para estado do app.
  Future<void> _criarTabelaConfiguracoes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_tabelaConfiguracoes (
        chave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )
    ''');
  }

  /// Salva uma configuracao com substituicao atomica por chave.
  Future<void> _salvarConfiguracao(
    Database db,
    String chave,
    String valor,
  ) async {
    await db.insert(
      _tabelaConfiguracoes,
      {
        'chave': chave,
        'valor': valor,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Gera a chave de configuracao da carga inicial por usuario.
  String _chaveDadosExemploUsuario(int usuarioId) {
    return '${_chaveDadosExemploInseridos}_$usuarioId';
  }

  /// Informa se as tarefas de exemplo ja foram criadas para o usuario.
  Future<bool> dadosExemploInseridos({required int usuarioId}) async {
    final Database db = await database;
    final List<Map<String, dynamic>> resultado = await db.query(
      _tabelaConfiguracoes,
      columns: ['valor'],
      where: 'chave = ?',
      whereArgs: [_chaveDadosExemploUsuario(usuarioId)],
      limit: 1,
    );

    return resultado.isNotEmpty && resultado.first['valor'] == '1';
  }

  /// Marca que a carga inicial de exemplos ja foi resolvida para o usuario.
  Future<void> marcarDadosExemploInseridos({required int usuarioId}) async {
    final Database db = await database;
    await _salvarConfiguracao(db, _chaveDadosExemploUsuario(usuarioId), '1');
  }

  /// Cadastra um novo usuario local para separar as tarefas por login.
  Future<int> inserirUsuario({
    required String nome,
    required String email,
    required String senha,
  }) async {
    final Database db = await database;
    return db.insert(
      _tabelaUsuarios,
      {
        'nome': nome.trim(),
        'email': email.trim().toLowerCase(),
        'senha': senha,
        'criado_em': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Retorna true quando o email ja existe no cadastro local.
  Future<bool> emailCadastrado(String email) async {
    final Database db = await database;
    final List<Map<String, dynamic>> resultado = await db.query(
      _tabelaUsuarios,
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    return resultado.isNotEmpty;
  }

  /// Busca um usuario com email e senha informados no login.
  Future<Map<String, dynamic>?> autenticarUsuario(
    String email,
    String senha,
  ) async {
    final Database db = await database;
    final List<Map<String, dynamic>> resultado = await db.query(
      _tabelaUsuarios,
      columns: ['id', 'nome', 'email'],
      where: 'email = ? AND senha = ?',
      whereArgs: [email.trim().toLowerCase(), senha],
      limit: 1,
    );

    if (resultado.isEmpty) {
      return null;
    }

    return resultado.first;
  }

  /// Insere uma tarefa comum, urgente ou recorrente no banco SQLite.
  Future<int> inserirTarefa(Task tarefa, {required int usuarioId}) async {
    final Database db = await database;
    final Map<String, dynamic> dados = Map<String, dynamic>.from(
      tarefa.toMap(),
    );
    dados['usuario_id'] = usuarioId;

    return db.insert(
      _tabelaTarefas,
      dados,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Busca todas as tarefas e instancia o tipo correto usando a coluna tipo.
  Future<List<Task>> buscarTodas({required int usuarioId}) async {
    final Database db = await database;
    final List<Map<String, dynamic>> resultado = await db.query(
      _tabelaTarefas,
      where: 'usuario_id = ?',
      whereArgs: [usuarioId],
    );
    return resultado.map((map) => Task.fromMap(map)).toList();
  }

  /// Busca tarefas de uma categoria especifica e preserva o tipo de cada uma.
  Future<List<Task>> buscarPorCategoria(
    String categoria, {
    required int usuarioId,
  }) async {
    final Database db = await database;
    final List<Map<String, dynamic>> resultado = await db.query(
      _tabelaTarefas,
      where: 'categoria = ? AND usuario_id = ?',
      whereArgs: [categoria, usuarioId],
    );

    return resultado.map((map) => Task.fromMap(map)).toList();
  }

  /// Atualiza uma tarefa existente a partir do id salvo no objeto.
  Future<int> atualizarTarefa(Task tarefa, {required int usuarioId}) async {
    if (tarefa.id == null) {
      return 0;
    }

    final Database db = await database;
    final Map<String, dynamic> dados = Map<String, dynamic>.from(
      tarefa.toMap(),
    );
    dados['usuario_id'] = usuarioId;

    return db.update(
      _tabelaTarefas,
      dados,
      where: 'id = ? AND usuario_id = ?',
      whereArgs: [tarefa.id, usuarioId],
    );
  }

  /// Remove uma tarefa pelo id informado.
  Future<int> deletarTarefa(int id, {required int usuarioId}) async {
    final Database db = await database;
    return db.delete(
      _tabelaTarefas,
      where: 'id = ? AND usuario_id = ?',
      whereArgs: [id, usuarioId],
    );
  }

  /// Atualiza apenas o estado de conclusao da tarefa escolhida.
  Future<int> marcarConcluida(
    int id,
    bool concluida, {
    required int usuarioId,
  }) async {
    final Database db = await database;
    return db.update(
      _tabelaTarefas,
      {'concluida': concluida ? 1 : 0},
      where: 'id = ? AND usuario_id = ?',
      whereArgs: [id, usuarioId],
    );
  }
}
