import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/providers/app_provider.dart';

void main() {
  group('AppProvider.normalizeAuthIdentifier', () {
    test('plain email passes through unchanged', () {
      expect(
        AppProvider.normalizeAuthIdentifier('user@example.com'),
        equals('user@example.com'),
      );
    });

    test('phone number with spaces is stripped and converted', () {
      expect(
        AppProvider.normalizeAuthIdentifier('080 1234 5678'),
        equals('08012345678@studeaze.phone.com'),
      );
    });

    test('phone number with dashes and plus is stripped and converted', () {
      expect(
        AppProvider.normalizeAuthIdentifier('+237-670-123-456'),
        equals('237670123456@studeaze.phone.com'),
      );
    });

    test('plain digits are converted', () {
      expect(
        AppProvider.normalizeAuthIdentifier('08012345678'),
        equals('08012345678@studeaze.phone.com'),
      );
    });

    test('email with subdomains passes through unchanged', () {
      expect(
        AppProvider.normalizeAuthIdentifier('student@school.edu.ng'),
        equals('student@school.edu.ng'),
      );
    });

    test('whitespace-only input returns empty string', () {
      expect(AppProvider.normalizeAuthIdentifier('   '), equals(''));
    });
  });
}
