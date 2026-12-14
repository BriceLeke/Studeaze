import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/services/document_service.dart';

void main() {
  group('DocumentService.splitTextIntoChunks', () {
    test('short text returns single chunk', () {
      const text = 'Hello, world!';
      final chunks = DocumentService.splitTextIntoChunks(text, maxChars: 1000);
      expect(chunks.length, equals(1));
      expect(chunks.first, equals(text));
    });

    test('empty string returns single empty chunk', () {
      const text = '';
      final chunks = DocumentService.splitTextIntoChunks(text, maxChars: 1000);
      expect(chunks.length, equals(1));
      expect(chunks.first, equals(''));
    });

    test('text exactly at limit returns single chunk', () {
      final text = 'a' * 1000;
      final chunks = DocumentService.splitTextIntoChunks(text, maxChars: 1000);
      expect(chunks.length, equals(1));
    });

    test('text longer than limit is split into chunks', () {
      final text = 'a' * 2500;
      final chunks = DocumentService.splitTextIntoChunks(
        text,
        maxChars: 1000,
        overlap: 100,
      );
      expect(chunks.length, greaterThan(1));
    });

    test('chunks with overlap: second chunk starts before end of first', () {
      final text = 'abcdefghij' * 200; // 2000 chars
      final chunks = DocumentService.splitTextIntoChunks(
        text,
        maxChars: 1000,
        overlap: 100,
      );
      expect(chunks.length, greaterThanOrEqualTo(2));
      expect(chunks[1].substring(0, 100), equals(chunks[0].substring(900, 1000)));
    });

    test('all characters are preserved across all chunks', () {
      final text = 'x' * 5000;
      final chunks = DocumentService.splitTextIntoChunks(
        text,
        maxChars: 1000,
        overlap: 0,
      );
      final totalChars = chunks.fold(0, (sum, c) => sum + c.length);
      expect(totalChars, equals(5000));
    });
  });
}
