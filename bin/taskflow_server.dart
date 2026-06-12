import 'dart:io';

import 'package:shelf/shelf_io.dart';
import 'package:taskflow/server/taskflow_api.dart';
import 'package:taskflow/server/taskflow_data_store.dart';

/// Sobe a API shelf local do TaskFlow.
Future<void> main(List<String> args) async {
  final int port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final File arquivo = File(
    Directory.current.uri.resolve('data/taskflow_api.json').toFilePath(),
  );
  final TaskflowDataStore store = TaskflowDataStore(arquivo);

  await store.inicializar();

  final HttpServer server = await serve(
    TaskflowApi(store).handler,
    InternetAddress.anyIPv4,
    port,
  );

  stdout.writeln(
    'TaskFlow API rodando em http://${server.address.address}:$port',
  );
  stdout.writeln('Dados salvos em ${arquivo.path}');
}
