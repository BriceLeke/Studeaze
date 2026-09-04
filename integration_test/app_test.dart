import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:studeaze/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-End App Test', () {
    testWidgets('App starts and displays ConfigErrorScreen when API keys are missing',
        (tester) async {
      // In this test environment, environment variables like SUPABASE_URL are empty by default.
      // So the app should launch into the ConfigErrorScreen.
      app.main();
      
      // Wait for the app to settle
      await tester.pumpAndSettle();

      // Verify that the ConfigErrorScreen is shown
      expect(find.text('Configuration Missing'), findsOneWidget);
      expect(find.byIcon(Icons.settings_suggest_rounded), findsOneWidget);
    });
  });
}
