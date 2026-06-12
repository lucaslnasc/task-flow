import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow/main.dart';

/// Teste basico que garante que a tela inicial do TaskFlow renderiza.
void main() {
  testWidgets('exibe a tela de login do TaskFlow', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('TaskFlow'), findsOneWidget);
    expect(find.text('Entrar sem login'), findsOneWidget);
  });
}
