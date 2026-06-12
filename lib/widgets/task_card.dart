import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/recurring_task.dart';
import '../models/task.dart';
import '../models/urgent_task.dart';

/// Widget reutilizavel que apresenta uma tarefa na lista da HomeScreen.
class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  static const Map<String, Color> _coresCategoria = {
    'Pessoal': Color(0xFF2563EB),
    'Trabalho': Color(0xFF7C3AED),
    'Estudos': Color(0xFF059669),
    'Saúde': Color(0xFFDC2626),
    'Compras': Color(0xFFD97706),
  };

  /// Constroi o cartao com borda por categoria e badges por tipo.
  @override
  Widget build(BuildContext context) {
    final Color corCategoria = _coresCategoria[task.categoria] ??
        Theme.of(context).colorScheme.primary;
    final bool ehUrgente = task is UrgentTask;

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  left: BorderSide(color: corCategoria, width: 6),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 12, ehUrgente ? 86 : 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: task.concluida,
                      onChanged: (_) => onToggle(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  task.titulo,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        decoration: task.concluida
                                            ? TextDecoration.lineThrough
                                            : TextDecoration.none,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _BadgeCategoria(
                                categoria: task.categoria,
                                cor: corCategoria,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today,
                                size: 16,
                                color: task.estaVencida
                                    ? Colors.red.shade700
                                    : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _formatarData(task.dataVencimento),
                                style: TextStyle(
                                  color: task.estaVencida
                                      ? Colors.red.shade700
                                      : Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (task is UrgentTask) ...[
                            const SizedBox(height: 8),
                            _ChipTipo(
                              texto: 'URGENTE',
                              cor: (task as UrgentTask).getCorPrioridade(),
                            ),
                          ] else if (task is RecurringTask) ...[
                            const SizedBox(height: 8),
                            _ChipTipo(
                              texto:
                                  'RECORRENTE: ${(task as RecurringTask).intervaloDias} dia(s)',
                              cor: Colors.teal,
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Excluir tarefa',
                      icon: const Icon(Icons.delete_outline),
                      color: Colors.red.shade700,
                      onPressed: () => _confirmarExclusao(context),
                    ),
                  ],
                ),
              ),
            ),
            if (task is UrgentTask)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (task as UrgentTask).getCorPrioridade(),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    '!',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Mostra um dialogo antes de chamar o callback de exclusao.
  Future<void> _confirmarExclusao(BuildContext context) async {
    final bool? confirmou = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Excluir tarefa'),
          content: Text('Deseja excluir "${task.titulo}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (confirmou == true) {
      onDelete();
    }
  }

  /// Formata a data ISO do banco para dd/MM/yyyy.
  String _formatarData(String data) {
    return DateFormat('dd/MM/yyyy').format(DateTime.parse(data));
  }
}

/// Badge visual usado para identificar a categoria da tarefa.
class _BadgeCategoria extends StatelessWidget {
  final String categoria;
  final Color cor;

  const _BadgeCategoria({
    required this.categoria,
    required this.cor,
  });

  /// Constroi um pequeno rotulo colorido com nome da categoria.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withAlpha(31),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        categoria,
        style: TextStyle(
          color: cor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Chip compacto que destaca se a tarefa e urgente ou recorrente.
class _ChipTipo extends StatelessWidget {
  final String texto;
  final Color cor;

  const _ChipTipo({
    required this.texto,
    required this.cor,
  });

  /// Constroi um chip pequeno com cor semantica do tipo de tarefa.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withAlpha(31),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: cor,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
