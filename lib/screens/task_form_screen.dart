import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/recurring_task.dart';
import '../models/task.dart';
import '../models/urgent_task.dart';
import '../services/api_service.dart';

/// Tela de formulario responsavel por criar novas tarefas no banco.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key});

  /// Cria o estado que gerencia controllers, dropdowns e checkboxes.
  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

/// Estado do formulario com GlobalKey, TextEditingControllers e setState.
class _TaskFormScreenState extends State<TaskFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _tituloController = TextEditingController();
  final TextEditingController _descricaoController = TextEditingController();
  final TextEditingController _dataController = TextEditingController();
  final TextEditingController _intervaloController =
      TextEditingController(text: '1');
  final ApiService _apiService = ApiService();

  final List<String> _categorias = const [
    'Pessoal',
    'Trabalho',
    'Estudos',
    'Saúde',
    'Compras',
  ];
  final List<String> _prioridades = const ['alta', 'crítica'];

  String? _categoriaSelecionada;
  String _prioridadeSelecionada = 'alta';
  DateTime? _dataSelecionada;
  bool _urgente = false;
  bool _recorrente = false;
  bool _concluida = false;
  bool _salvando = false;

  /// Libera os controllers usados pelos campos do formulario.
  @override
  void dispose() {
    _tituloController.dispose();
    _descricaoController.dispose();
    _dataController.dispose();
    _intervaloController.dispose();
    super.dispose();
  }

  /// Abre o DatePicker permitindo selecionar apenas hoje ou datas futuras.
  Future<void> _selecionarData() async {
    final DateTime agora = DateTime.now();
    final DateTime hoje = DateTime(agora.year, agora.month, agora.day);
    final DateTime? data = await showDatePicker(
      context: context,
      initialDate: _dataSelecionada ?? hoje,
      firstDate: hoje,
      lastDate: DateTime(agora.year + 5),
    );

    if (data != null) {
      setState(() {
        _dataSelecionada = data;
        _dataController.text = _formatarDataVisual(data);
      });
    }
  }

  /// Valida e salva a tarefa escolhendo a classe correta para persistencia.
  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _salvando = true;
    });

    final Task tarefa = _criarTarefa();

    try {
      await _apiService.criarTarefa(tarefa);

      if (!mounted) {
        return;
      }

      setState(() {
        _salvando = false;
      });
      Navigator.pop(context, true);
    } catch (erro) {
      if (!mounted) {
        return;
      }

      setState(() {
        _salvando = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mensagemErro(erro, 'Não foi possível salvar.')),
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

  /// Cria Task, UrgentTask ou RecurringTask com base nos campos marcados.
  Task _criarTarefa() {
    final String titulo = _tituloController.text.trim();
    final String descricao = _descricaoController.text.trim();
    final String categoria = _categoriaSelecionada!;
    final String dataBanco = _formatarDataBanco(_dataSelecionada!);

    if (_urgente) {
      return UrgentTask(
        titulo: titulo,
        descricao: descricao,
        categoria: categoria,
        dataVencimento: dataBanco,
        concluida: _concluida,
        prioridade: _prioridadeSelecionada,
      );
    } else if (_recorrente) {
      return RecurringTask(
        titulo: titulo,
        descricao: descricao,
        categoria: categoria,
        dataVencimento: dataBanco,
        concluida: _concluida,
        intervaloDias: int.parse(_intervaloController.text),
      );
    }

    return Task(
      titulo: titulo,
      descricao: descricao,
      categoria: categoria,
      dataVencimento: dataBanco,
      concluida: _concluida,
    );
  }

  /// Valida titulo obrigatorio com no minimo tres caracteres.
  String? _validarTitulo(String? valor) {
    final String texto = valor?.trim() ?? '';
    if (texto.isEmpty) {
      return 'Informe o título';
    }

    if (texto.length < 3) {
      return 'Use pelo menos 3 caracteres';
    }

    return null;
  }

  /// Valida se uma categoria foi selecionada.
  String? _validarCategoria(String? valor) {
    if (valor == null || valor.isEmpty) {
      return 'Selecione uma categoria';
    }

    return null;
  }

  /// Valida se a data de vencimento foi escolhida.
  String? _validarData(String? valor) {
    if (_dataSelecionada == null || valor == null || valor.isEmpty) {
      return 'Selecione a data de vencimento';
    }

    return null;
  }

  /// Valida o intervalo da tarefa recorrente quando essa opcao esta ativa.
  String? _validarIntervalo(String? valor) {
    if (!_recorrente) {
      return null;
    }

    final int? numero = int.tryParse(valor ?? '');
    if (numero == null || numero <= 0) {
      return 'Informe um intervalo maior que zero';
    }

    return null;
  }

  /// Formata a data no padrao visual brasileiro.
  String _formatarDataVisual(DateTime data) {
    return DateFormat('dd/MM/yyyy').format(data);
  }

  /// Formata a data no padrao yyyy-MM-dd usado no SQLite.
  String _formatarDataBanco(DateTime data) {
    return DateFormat('yyyy-MM-dd').format(data);
  }

  /// Monta a interface do formulario com campos, dropdowns e checkboxes.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nova tarefa'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _tituloController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  prefixIcon: Icon(Icons.title),
                ),
                validator: _validarTitulo,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descricaoController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: _categoriaSelecionada,
                decoration: const InputDecoration(
                  labelText: 'Categoria',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _categorias.map((categoria) {
                  return DropdownMenuItem<String>(
                    value: categoria,
                    child: Text(categoria),
                  );
                }).toList(),
                onChanged: (valor) {
                  setState(() {
                    _categoriaSelecionada = valor;
                  });
                },
                validator: _validarCategoria,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dataController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Data de vencimento',
                  prefixIcon: Icon(Icons.calendar_today),
                  suffixIcon: Icon(Icons.expand_more),
                ),
                onTap: _selecionarData,
                validator: _validarData,
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Marcar como urgente'),
                subtitle: const Text('Salva a tarefa como UrgentTask'),
                value: _urgente,
                onChanged: (valor) {
                  setState(() {
                    _urgente = valor ?? false;
                    if (_urgente) {
                      _recorrente = false;
                    }
                  });
                },
              ),
              if (_urgente) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: _prioridadeSelecionada,
                  decoration: const InputDecoration(
                    labelText: 'Prioridade',
                    prefixIcon: Icon(Icons.priority_high),
                  ),
                  items: _prioridades.map((prioridade) {
                    return DropdownMenuItem<String>(
                      value: prioridade,
                      child: Text(prioridade),
                    );
                  }).toList(),
                  onChanged: (valor) {
                    setState(() {
                      _prioridadeSelecionada = valor ?? 'alta';
                    });
                  },
                ),
              ],
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tarefa recorrente'),
                subtitle: const Text('Salva a tarefa como RecurringTask'),
                value: _recorrente,
                onChanged: (valor) {
                  setState(() {
                    _recorrente = valor ?? false;
                    if (_recorrente) {
                      _urgente = false;
                    }
                  });
                },
              ),
              if (_recorrente) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _intervaloController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Intervalo em dias',
                    prefixIcon: Icon(Icons.repeat),
                  ),
                  validator: _validarIntervalo,
                ),
              ],
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Já está concluída'),
                value: _concluida,
                onChanged: (valor) {
                  setState(() {
                    _concluida = valor ?? false;
                  });
                },
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _salvando ? null : _salvar,
                icon: _salvando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_salvando ? 'Salvando...' : 'Salvar tarefa'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
