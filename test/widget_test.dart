// This is a basic Flutter widget test.
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/error/app_error_boundary.dart';
import 'package:flutter/material.dart';

void main() {
  testWidgets('AppErrorBoundary catches build errors and shows fallback UI', (WidgetTester tester) async {
    // Store original builder and restore it after test to avoid Flutter test framework assertions
    final originalErrorBuilder = ErrorWidget.builder;
    addTearDown(() {
      ErrorWidget.builder = originalErrorBuilder;
    });

    // A widget that intentionally throws an error during build
    final throwingWidget = Builder(builder: (context) {
      throw Exception('Intentional Test Exception');
    });

    // Ignore the intentional exception so it doesn't fail the test runner
    final originalOnError = FlutterError.onError;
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

    // Wait for the post-frame callback to trigger the setState and show error screen
    await tester.pumpAndSettle();

    // Verify the error screen is shown
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
