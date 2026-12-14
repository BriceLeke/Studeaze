import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/error/app_error_boundary.dart';

void main() {
  testWidgets('AppErrorBoundary catches build errors and shows fallback UI',
      (WidgetTester tester) async {
    final originalErrorBuilder = ErrorWidget.builder;
    final originalOnError = FlutterError.onError;

    try {
      final throwingWidget = Builder(builder: (context) {
        throw Exception('Intentional Test Exception');
      });

      FlutterError.onError = (FlutterErrorDetails details) {
        if (details.exception.toString().contains('Intentional Test Exception')) {
          return;
        }
        originalOnError?.call(details);
      };

      await tester.pumpWidget(
        AppErrorBoundary(
          child: throwingWidget,
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    } finally {
      ErrorWidget.builder = originalErrorBuilder;
      FlutterError.onError = originalOnError;
    }
  });
}
