import 'task.dart';

/// Subclasse que representa uma tarefa recorrente com intervalo em dias.
class RecurringTask extends Task {
  final int intervaloDias;

  const RecurringTask({
    super.id,
    required super.titulo,
    required super.descricao,
    required super.categoria,
    required super.dataVencimento,
    super.concluida,
    this.intervaloDias = 1,
  });

  /// Retorna o identificador persistido no banco para tarefas recorrentes.
  @override
  String get tipo => 'recurring';

  /// Gera a proxima ocorrencia somando intervalo aos dias a data atual.
  RecurringTask gerarProximaTarefa() {
    final DateTime atual = DateTime.parse(dataVencimento);
    final DateTime proxima = atual.add(Duration(days: intervaloDias));

    return RecurringTask(
      titulo: titulo,
      descricao: descricao,
      categoria: categoria,
      dataVencimento: _formatarDataBanco(proxima),
      concluida: false,
      intervaloDias: intervaloDias,
    );
  }

  /// Converte a tarefa recorrente em Map incluindo intervalo e tipo.
  @override
  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = super.toMap();
    map['tipo'] = tipo;
    map['intervalo_dias'] = intervaloDias;
    return map;
  }

  /// Converte a tarefa recorrente em JSON para comunicacao com a API.
  @override
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = super.toJson();
    json['tipo'] = tipo;
    json['intervaloDias'] = intervaloDias;
    return json;
  }

  /// Reconstroi uma RecurringTask a partir de um registro do SQLite.
  factory RecurringTask.fromMap(Map<String, dynamic> map) {
    return RecurringTask(
      id: map['id'] as int?,
      titulo: map['titulo'] as String,
      descricao: map['descricao'] as String? ?? '',
      categoria: map['categoria'] as String,
      dataVencimento:
          (map['data_vencimento'] ?? map['dataVencimento']) as String,
      concluida: _lerConcluida(map['concluida']),
      intervaloDias:
          (map['intervalo_dias'] ?? map['intervaloDias']) as int? ?? 1,
    );
  }

  /// Reconstroi uma RecurringTask a partir do JSON da API.
  factory RecurringTask.fromJson(Map<String, dynamic> json) {
    return RecurringTask.fromMap(json);
  }

  /// Gera uma tarefa recorrente com alguns campos substituidos.
  @override
  RecurringTask copyWith({
    int? id,
    String? titulo,
    String? descricao,
    String? categoria,
    String? dataVencimento,
    bool? concluida,
    int? intervaloDias,
  }) {
    return RecurringTask(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      dataVencimento: dataVencimento ?? this.dataVencimento,
      concluida: concluida ?? this.concluida,
      intervaloDias: intervaloDias ?? this.intervaloDias,
    );
  }
}

/// Formata datas no padrao yyyy-MM-dd usado pelo banco.
String _formatarDataBanco(DateTime data) {
  return data.toIso8601String().split('T').first;
}

bool _lerConcluida(dynamic valor) {
  if (valor is bool) {
    return valor;
  }

  if (valor is int) {
    return valor == 1;
  }

  return false;
}
