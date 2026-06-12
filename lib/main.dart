import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/task_detail_screen.dart';
import 'screens/task_form_screen.dart';

/// Inicia o aplicativo Flutter e garante que os plugins estejam prontos.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

/// Widget raiz que configura tema, rotas nomeadas e tela inicial do TaskFlow.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  /// Constrói o MaterialApp com tema customizado e as rotas obrigatórias.
  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = ColorScheme.fromSeed(
      seedColor: const Color(0xFF256D5A),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'TaskFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: esquema,
        scaffoldBackgroundColor: const Color(0xFFF7F9F7),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Color(0xFF183B34),
          ),
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF183B34),
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF183B34),
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            color: Color(0xFF39544F),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: esquema.primary,
          foregroundColor: esquema.onPrimary,
          centerTitle: false,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: esquema.primary,
          foregroundColor: esquema.onPrimary,
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/cadastro': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/nova-tarefa': (context) => const TaskFormScreen(),
        '/detalhe': (context) => const TaskDetailScreen(),
      },
    );
  }
}
