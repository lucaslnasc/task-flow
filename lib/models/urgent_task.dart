import 'package:flutter/material.dart';

import 'task.dart';

/// Subclasse que representa uma tarefa urgente com prioridade visual.
class UrgentTask extends Task {
  final String prioridade;

  const UrgentTask({
    super.id,
    required super.titulo,
    required super.descricao,
    required super.categoria,
    required super.dataVencimento,
    super.concluida,
    this.prioridade = 'alta',
  });

  /// Retorna o identificador persistido no banco para tarefas urgentes.
  @override
  String get tipo => 'urgent';

  /// Retorna a cor relacionada ao nivel de prioridade da tarefa.
  Color getCorPrioridade() {
    switch (prioridade.toLowerCase()) {
      case 'crítica':
      case 'critica':
        return const Color(0xFFB91C1C);
      case 'alta':
        return const Color(0xFFF97316);
      default:
        return Colors.amber;
    }
  }

  /// Converte a tarefa urgente em Map incluindo prioridade e tipo.
  @override
  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = super.toMap();
    map['tipo'] = tipo;
    map['prioridade'] = prioridade;
    return map;
  }

  /// Converte a tarefa urgente em JSON para comunicacao com a API.
  @override
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = super.toJson();
    json['tipo'] = tipo;
    json['prioridade'] = prioridade;
    return json;
  }

  /// Reconstroi uma UrgentTask a partir de um registro do SQLite.
  factory UrgentTask.fromMap(Map<String, dynamic> map) {
    return UrgentTask(
      id: map['id'] as int?,
      titulo: map['titulo'] as String,
      descricao: map['descricao'] as String? ?? '',
      categoria: map['categoria'] as String,
      dataVencimento:
          (map['data_vencimento'] ?? map['dataVencimento']) as String,
      concluida: _lerConcluida(map['concluida']),
      prioridade: map['prioridade'] as String? ?? 'alta',
    );
  }

  /// Reconstroi uma UrgentTask a partir do JSON da API.
  factory UrgentTask.fromJson(Map<String, dynamic> json) {
    return UrgentTask.fromMap(json);
  }

  /// Gera uma nova tarefa urgente com alguns campos substituidos.
  @override
  UrgentTask copyWith({
    int? id,
    String? titulo,
    String? descricao,
    String? categoria,
    String? dataVencimento,
    bool? concluida,
    String? prioridade,
  }) {
    return UrgentTask(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      dataVencimento: dataVencimento ?? this.dataVencimento,
      concluida: concluida ?? this.concluida,
      prioridade: prioridade ?? this.prioridade,
    );
  }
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
