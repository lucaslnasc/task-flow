import 'recurring_task.dart';
import 'urgent_task.dart';

/// Classe base que representa uma tarefa comum salva no banco SQLite.
class Task {
  final int? id;
  final String titulo;
  final String descricao;
  final String categoria;
  final String dataVencimento;
  final bool concluida;

  const Task({
    this.id,
    required this.titulo,
    required this.descricao,
    required this.categoria,
    required this.dataVencimento,
    this.concluida = false,
  });

  /// Retorna o tipo usado no banco para reconstruir a subclasse correta.
  String get tipo => 'task';

  /// Retorna true quando a tarefa ja venceu e ainda nao foi concluida.
  bool get estaVencida {
    final DateTime hoje = DateTime.now();
    final DateTime hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    final DateTime vencimento = DateTime.parse(dataVencimento);
    return vencimento.isBefore(hojeSemHora) && !concluida;
  }

  /// Converte a tarefa em Map para inserir ou atualizar no SQLite.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titulo': titulo,
      'descricao': descricao,
      'categoria': categoria,
      'data_vencimento': dataVencimento,
      'concluida': concluida ? 1 : 0,
      'tipo': tipo,
      'prioridade': null,
      'intervalo_dias': null,
    };
  }

  /// Converte a tarefa em JSON para enviar ou receber pela API shelf.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'titulo': titulo,
      'descricao': descricao,
      'categoria': categoria,
      'dataVencimento': dataVencimento,
      'concluida': concluida,
      'tipo': tipo,
      'prioridade': null,
      'intervaloDias': null,
    };
  }

  /// Reconstroi uma Task, UrgentTask ou RecurringTask a partir de um registro.
  factory Task.fromMap(Map<String, dynamic> map) {
    final String tipoDoBanco = map['tipo'] as String? ?? 'task';

    switch (tipoDoBanco) {
      case 'urgent':
        return UrgentTask.fromMap(map);
      case 'recurring':
        return RecurringTask.fromMap(map);
      default:
        return Task(
          id: map['id'] as int?,
          titulo: map['titulo'] as String,
          descricao: map['descricao'] as String? ?? '',
          categoria: map['categoria'] as String,
          dataVencimento: _lerDataVencimento(map),
          concluida: _lerConcluida(map['concluida']),
        );
    }
  }

  /// Reconstroi uma Task, UrgentTask ou RecurringTask a partir do JSON da API.
  factory Task.fromJson(Map<String, dynamic> json) {
    return Task.fromMap(json);
  }

  /// Gera uma nova tarefa com os campos alterados sem modificar o objeto atual.
  Task copyWith({
    int? id,
    String? titulo,
    String? descricao,
    String? categoria,
    String? dataVencimento,
    bool? concluida,
  }) {
    return Task(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      dataVencimento: dataVencimento ?? this.dataVencimento,
      concluida: concluida ?? this.concluida,
    );
  }

  /// Descreve a tarefa em texto para facilitar logs e depuracao.
  @override
  String toString() {
    return 'Task(id: $id, titulo: $titulo, categoria: $categoria, '
        'dataVencimento: $dataVencimento, concluida: $concluida)';
  }
}

/// Le datas vindas tanto do SQLite quanto da API HTTP.
String _lerDataVencimento(Map<String, dynamic> map) {
  return (map['data_vencimento'] ?? map['dataVencimento']) as String;
}

/// Le booleanos salvos como bool na API ou inteiro no SQLite.
bool _lerConcluida(dynamic valor) {
  if (valor is bool) {
    return valor;
  }

  if (valor is int) {
    return valor == 1;
  }

  return false;
}
