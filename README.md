# TaskFlow

Gerenciador de tarefas em Flutter com backend local feito em Dart usando
`shelf`.

## Como rodar

Instale as dependências:

```bash
flutter pub get
```

Suba a API:

```bash
dart run bin/taskflow_server.dart
```

Em outro terminal, rode o app:

```bash
flutter run
```

Por padrão, o app usa `http://localhost:8080` no desktop/web e
`http://10.0.2.2:8080` no emulador Android. Para trocar a URL:

```bash
flutter run --dart-define=TASKFLOW_API_URL=http://SEU_IP:8080
```

## Endpoints da API

- `GET /health`
- `POST /auth/login`
- `POST /auth/register`
- `POST /auth/guest`
- `GET /tarefas`
- `POST /tarefas`
- `PATCH /tarefas/:id/conclusao`
- `DELETE /tarefas/:id`

Os dados do backend ficam em `data/taskflow_api.json`.
