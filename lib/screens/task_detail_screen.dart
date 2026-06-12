import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/recurring_task.dart';
import '../models/task.dart';
import '../models/urgent_task.dart';
import '../services/api_service.dart';

/// Tela que mostra os dados completos da tarefa recebida por argumentos.
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key});

  /// Monta a interface de detalhe usando ModalRoute.of(context)!.settings.arguments.
  @override
  Widget build(BuildContext context) {
    final Object? argumentos = ModalRoute.of(context)!.settings.arguments;

    if (argumentos is! Task) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalhe')),
        body: const Center(child: Text('Tarefa não encontrada.')),
      );
    }

    final Task tarefa = argumentos;
    final Color corCategoria = _corCategoria(tarefa.categoria);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhe da tarefa')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border(left: BorderSide(color: corCategoria, width: 6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          tarefa.titulo,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      _chipStatus(tarefa),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _linhaDetalhe(
                    icon: Icons.category_outlined,
                    titulo: 'Categoria',
                    valor: tarefa.categoria,
                  ),
                  _linhaDetalhe(
                    icon: Icons.calendar_today,
                    titulo: 'Vencimento',
                    valor: _formatarData(tarefa.dataVencimento),
                    cor: tarefa.estaVencida ? Colors.red.shade700 : null,
                  ),
                  _linhaDetalhe(
                    icon: Icons.check_circle_outline,
                    titulo: 'Situação',
                    valor: tarefa.concluida ? 'Concluída' : 'Pendente',
                  ),
                  if (tarefa is UrgentTask)
                    _linhaDetalhe(
                      icon: Icons.priority_high,
                      titulo: 'Prioridade',
                      valor: tarefa.prioridade,
                      cor: tarefa.getCorPrioridade(),
                    ),
                  if (tarefa is RecurringTask)
                    _linhaDetalhe(
                      icon: Icons.repeat,
                      titulo: 'Recorrência',
                      valor: 'A cada ${tarefa.intervaloDias} dia(s)',
                      cor: Colors.teal,
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Descrição',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tarefa.descricao.isEmpty
                        ? 'Sem descrição.'
                        : tarefa.descricao,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: tarefa.id == null
                  ? null
                  : () => _alternarConclusao(context, tarefa),
              icon: Icon(
                tarefa.concluida ? Icons.undo : Icons.check_circle_outline,
              ),
              label: Text(
                tarefa.concluida
                    ? 'Marcar como pendente'
                    : 'Marcar como concluída',
              ),
            ),
            if (tarefa is RecurringTask) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _gerarProxima(context, tarefa),
                icon: const Icon(Icons.repeat),
                label: const Text('Gerar próxima tarefa'),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: tarefa.id == null
                  ? null
                  : () => _confirmarExcluir(context, tarefa),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Excluir tarefa'),
            ),
          ],
        ),
      ),
    );
  }

  /// Alterna conclusao da tarefa e retorna true para atualizar a HomeScreen.
  Future<void> _alternarConclusao(BuildContext context, Task tarefa) async {
    try {
      await ApiService().marcarConcluida(tarefa.id!, !tarefa.concluida);

      if (!context.mounted) {
        return;
      }

      Navigator.pop(context, true);
    } catch (erro) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mensagemErro(erro, 'Não foi possível atualizar.')),
        ),
      );
    }
  }

  /// Confirma a exclusao e remove a tarefa atual do banco.
  Future<void> _confirmarExcluir(BuildContext context, Task tarefa) async {
    final bool? confirmou = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Excluir tarefa'),
          content: Text('Deseja excluir "${tarefa.titulo}"?'),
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

    if (confirmou != true) {
      return;
    }

    try {
      await ApiService().deletarTarefa(tarefa.id!);

      if (!context.mounted) {
        return;
      }

      Navigator.pop(context, true);
    } catch (erro) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mensagemErro(erro, 'Não foi possível excluir.')),
        ),
      );
    }
  }

  /// Insere uma nova RecurringTask gerada a partir da tarefa recorrente atual.
  Future<void> _gerarProxima(
    BuildContext context,
    RecurringTask tarefa,
  ) async {
    try {
      await ApiService().criarTarefa(tarefa.gerarProximaTarefa());

      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Próxima tarefa criada.')),
      );
      Navigator.pop(context, true);
    } catch (erro) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mensagemErro(erro, 'Não foi possível criar.')),
        ),
      );
    }
  }

  /// Extrai mensagem amigavel de erros da API.
  String _mensagemErro(Object erro, String padrao) {
    if (erro is ApiException) {
      return erro.mensagem;
    }

    return padrao;
  }

  /// Cria uma linha de informacao com icone, titulo e valor.
  Widget _linhaDetalhe({
    required IconData icon,
    required String titulo,
    required String valor,
    Color? cor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cor ?? Colors.grey.shade700),
          const SizedBox(width: 8),
          Text(
            '$titulo: ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Expanded(
            child: Text(
              valor,
              style: TextStyle(color: cor),
            ),
          ),
        ],
      ),
    );
  }

  /// Retorna um chip visual de concluida ou pendente.
  Widget _chipStatus(Task tarefa) {
    final bool concluida = tarefa.concluida;
    final Color cor =
        concluida ? Colors.green.shade700 : Colors.orange.shade800;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cor.withAlpha(31),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        concluida ? 'Concluída' : 'Pendente',
        style: TextStyle(color: cor, fontWeight: FontWeight.w800),
      ),
    );
  }

  /// Formata a data ISO salva no banco para dd/MM/yyyy.
  String _formatarData(String data) {
    return DateFormat('dd/MM/yyyy').format(DateTime.parse(data));
  }

  /// Retorna uma cor fixa por categoria para manter consistencia visual.
  Color _corCategoria(String categoria) {
    const Map<String, Color> cores = {
      'Pessoal': Color(0xFF2563EB),
      'Trabalho': Color(0xFF7C3AED),
      'Estudos': Color(0xFF059669),
      'Saúde': Color(0xFFDC2626),
      'Compras': Color(0xFFD97706),
    };

    return cores[categoria] ?? Colors.blueGrey;
  }
}
