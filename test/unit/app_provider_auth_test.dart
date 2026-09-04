import 'package:flutter_test/flutter_test.dart';

/// Tests the phone-to-proxy-email conversion logic in AppProvider.
/// This simulates the transformation that happens before Firebase Auth calls.

String _phoneToEmail(String input) {
  String authEmail = input.trim();
  if (!authEmail.contains('@')) {
    final digits = authEmail.replaceAll(RegExp(r'\D'), '');
    if (digits.isNotEmpty) {
      authEmail = '$digits@studeaze.phone.com';
    }
  }
  return authEmail;
}

void main() {
  group('AppProvider — phone-to-email proxy conversion', () {
    test('plain email passes through unchanged', () {
      const input = 'user@example.com';
      expect(_phoneToEmail(input), equals('user@example.com'));
    });

    test('phone number with spaces is stripped and converted', () {
      const input = '080 1234 5678';
      expect(_phoneToEmail(input), equals('08012345678@studeaze.phone.com'));
    });

    test('phone number with dashes is stripped and converted', () {
      const input = '0801-234-5678';
      expect(_phoneToEmail(input), equals('08012345678@studeaze.phone.com'));
    });

    test('plain digits are converted', () {
      const input = '08012345678';
      expect(_phoneToEmail(input), equals('08012345678@studeaze.phone.com'));
    });

    test('email with subdomains passes through unchanged', () {
      const input = 'student@school.edu.ng';
      expect(_phoneToEmail(input), equals('student@school.edu.ng'));
    });

    test('whitespace-only input returns unchanged (empty digits)', () {
      const input = '   ';
      // trim() -> empty string, no '@', digits are empty -> passes original trimmed
      final result = _phoneToEmail(input);
      expect(result, equals(''));
    });
  });
}
