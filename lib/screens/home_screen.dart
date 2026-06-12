import 'package:flutter/material.dart';

import '../models/task.dart';
import '../models/urgent_task.dart';
import '../services/api_service.dart';
import '../widgets/task_card.dart';

/// Tela principal que lista tarefas, filtros e acoes de CRUD.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Cria o estado mutavel com lista dinamica e filtros controlados por setState.
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Estado da HomeScreen com List, filtros, carregamento e acesso ao banco.
class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  final List<String> _categorias = const [
    'Todos',
    'Pessoal',
    'Trabalho',
    'Estudos',
    'Saúde',
    'Compras',
  ];

  List<Task> _tarefas = [];
  String _filtroCategoria = 'Todos';
  bool _mostrarConcluidas = false;
  bool _carregando = true;
  int _totalPendentes = 0;
  String? _erroCarregamento;
  UsuarioSessao _sessao = UsuarioSessao.visitantePadrao;

  /// Carrega sessao e tarefas do SQLite ao abrir a tela.
  @override
  void initState() {
    super.initState();
    _inicializar();
  }

  /// Recupera o usuario atual antes de buscar as tarefas dele.
  Future<void> _inicializar() async {
    final UsuarioSessao sessao = await _apiService.obterSessaoAtual();

    if (!mounted) {
      return;
    }

    setState(() {
      _sessao = sessao;
    });
    await _carregarTarefas();
  }

  /// Busca tarefas na API, filtra e ordena a lista.
  Future<void> _carregarTarefas() async {
    setState(() {
      _carregando = true;
      _erroCarregamento = null;
    });

    try {
      final TaskListResult resultado = await _apiService.buscarTarefas(
        categoria: _filtroCategoria,
        mostrarConcluidas: _mostrarConcluidas,
      );

      final List<Task> tarefasFiltradas = List<Task>.from(resultado.tarefas);
      _ordenarTarefas(tarefasFiltradas);

      if (!mounted) {
        return;
      }

      setState(() {
        _tarefas = tarefasFiltradas;
        _totalPendentes = resultado.totalPendentes;
        _carregando = false;
      });
    } catch (erro) {
      if (!mounted) {
        return;
      }

      setState(() {
        _tarefas = [];
        _totalPendentes = 0;
        _erroCarregamento = _mensagemErro(
          erro,
          'Não foi possível carregar as tarefas.',
        );
        _carregando = false;
      });
    }
  }

  /// Ordena tarefas colocando urgentes primeiro e depois data crescente.
  void _ordenarTarefas(List<Task> tarefas) {
    tarefas.sort((Task a, Task b) {
      final int pesoA = a is UrgentTask ? 0 : 1;
      final int pesoB = b is UrgentTask ? 0 : 1;

      if (pesoA != pesoB) {
        return pesoA.compareTo(pesoB);
      }

      final DateTime dataA = DateTime.parse(a.dataVencimento);
      final DateTime dataB = DateTime.parse(b.dataVencimento);
      return dataA.compareTo(dataB);
    });
  }

  /// Alterna o estado concluido da tarefa selecionada.
  Future<void> _marcarConcluida(Task tarefa) async {
    if (tarefa.id == null) {
      return;
    }

    try {
      await _apiService.marcarConcluida(tarefa.id!, !tarefa.concluida);
      await _carregarTarefas();
    } catch (erro) {
      _mostrarErro(_mensagemErro(erro, 'Não foi possível atualizar a tarefa.'));
    }
  }

  /// Remove uma tarefa pelo id e atualiza a lista exibida.
  Future<void> _deletarTarefa(Task tarefa) async {
    if (tarefa.id == null) {
      return;
    }

    try {
      await _apiService.deletarTarefa(tarefa.id!);

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tarefa "${tarefa.titulo}" excluída')),
      );
      await _carregarTarefas();
    } catch (erro) {
      _mostrarErro(_mensagemErro(erro, 'Não foi possível excluir a tarefa.'));
    }
  }

  /// Abre o formulario e recarrega a Home quando ele retorna true.
  Future<void> _abrirFormulario() async {
    final Object? resultado =
        await Navigator.pushNamed(context, '/nova-tarefa');

    if (!mounted) {
      return;
    }

    if (resultado == true) {
      await _carregarTarefas();
    }
  }

  /// Abre a tela de detalhes usando argumentos via Navigator.pushNamed.
  Future<void> _abrirDetalhe(Task tarefa) async {
    final Object? resultado = await Navigator.pushNamed(
      context,
      '/detalhe',
      arguments: tarefa,
    );

    if (!mounted) {
      return;
    }

    if (resultado == true) {
      await _carregarTarefas();
    }
  }

  /// Confirma a exclusao por gesto de deslizar antes de remover a tarefa.
  Future<bool> _confirmarExclusao(Task tarefa) async {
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

    return confirmou ?? false;
  }

  /// Altera a categoria filtrada e recarrega a lista.
  Future<void> _alterarCategoria(String categoria) async {
    setState(() {
      _filtroCategoria = categoria;
    });
    await _carregarTarefas();
  }

  /// Altera a visibilidade de tarefas concluidas e recarrega a lista.
  Future<void> _alternarConcluidas(bool valor) async {
    setState(() {
      _mostrarConcluidas = valor;
    });
    await _carregarTarefas();
  }

  /// Exibe um painel inferior com as mesmas opcoes de filtro da tela.
  Future<void> _abrirFiltros() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, atualizarModal) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filtros',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categorias.map((categoria) {
                      return FilterChip(
                        label: Text(categoria),
                        selected: _filtroCategoria == categoria,
                        onSelected: (_) {
                          setState(() {
                            _filtroCategoria = categoria;
                          });
                          atualizarModal(() {});
                          _carregarTarefas();
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mostrar concluídas'),
                    value: _mostrarConcluidas,
                    onChanged: (valor) {
                      setState(() {
                        _mostrarConcluidas = valor;
                      });
                      atualizarModal(() {});
                      _carregarTarefas();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Encerra a sessao local e retorna para a tela de login.
  Future<void> _logout() async {
    await _apiService.logout();

    if (!mounted) {
      return;
    }

    Navigator.pushReplacementNamed(context, '/');
  }

  /// Extrai mensagem amigavel de erros da API.
  String _mensagemErro(Object erro, String padrao) {
    if (erro is ApiException) {
      return erro.mensagem;
    }

    return padrao;
  }

  /// Mostra uma mensagem de erro sem interromper a tela.
  void _mostrarErro(String mensagem) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem)),
    );
  }

  /// Constroi a barra superior com titulo, contador, filtro e logout.
  PreferredSizeWidget _construirAppBar() {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('TaskFlow'),
          Text(
            '${_sessao.nome} - $_totalPendentes tarefa(s) pendente(s)',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Filtrar tarefas',
          icon: const Icon(Icons.filter_alt),
          onPressed: _abrirFiltros,
        ),
        IconButton(
          tooltip: 'Sair',
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
      ],
    );
  }

  /// Constroi a faixa de chips de categoria e controle de concluidas.
  Widget _construirFiltrosRapidos() {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: _categorias.map((categoria) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(categoria),
                    selected: _filtroCategoria == categoria,
                    onSelected: (_) => _alterarCategoria(categoria),
                  ),
                );
              }).toList(),
            ),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: const Text('Mostrar tarefas concluídas'),
            value: _mostrarConcluidas,
            onChanged: _alternarConcluidas,
          ),
        ],
      ),
    );
  }

  /// Constroi o estado vazio exibido quando nenhuma tarefa passa pelos filtros.
  Widget _construirEstadoVazio() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 72,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 12),
            Text(
              'Não há tarefas para exibir',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Crie uma nova tarefa ou altere os filtros ativos.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  /// Constroi o estado de erro exibido quando a API nao responde.
  Widget _construirEstadoErro() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 72,
              color: Colors.red.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              _erroCarregamento ?? 'Não foi possível carregar as tarefas.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _carregarTarefas,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  /// Constroi a lista dinamica com Dismissible e TaskCard reutilizavel.
  Widget _construirListaTarefas() {
    return ListView.builder(
      itemCount: _tarefas.length,
      itemBuilder: (context, index) {
        final Task tarefa = _tarefas[index];
        return Dismissible(
          key: ValueKey('tarefa_${tarefa.id ?? tarefa.titulo}_$index'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            color: Colors.red.shade700,
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          confirmDismiss: (_) => _confirmarExclusao(tarefa),
          onDismissed: (_) => _deletarTarefa(tarefa),
          child: TaskCard(
            task: tarefa,
            onTap: () => _abrirDetalhe(tarefa),
            onToggle: () => _marcarConcluida(tarefa),
            onDelete: () => _deletarTarefa(tarefa),
          ),
        );
      },
    );
  }

  /// Monta a tela principal com AppBar, filtros, lista e FloatingActionButton.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _construirAppBar(),
      body: Column(
        children: [
          _construirFiltrosRapidos(),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erroCarregamento != null
                    ? _construirEstadoErro()
                    : _tarefas.isEmpty
                        ? _construirEstadoVazio()
                        : _construirListaTarefas(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nova tarefa',
        onPressed: _abrirFormulario,
        child: const Icon(Icons.add),
      ),
    );
  }
}
