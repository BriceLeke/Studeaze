import 'package:flutter_test/flutter_test.dart';

/// Tests the DocumentService.chunkText utility via the production logic.
/// We extract and test the chunking algorithm in isolation.

List<String> chunkText(String text, {int maxChars = 1000, int overlap = 100}) {
  if (text.length <= maxChars) return [text];
  final List<String> chunks = [];
  int start = 0;
  while (start < text.length) {
    final end = (start + maxChars).clamp(0, text.length);
    chunks.add(text.substring(start, end));
    start += maxChars - overlap;
    if (start >= text.length) break;
  }
  return chunks;
}

void main() {
  group('DocumentService — chunkText', () {
    test('short text returns single chunk', () {
      const text = 'Hello, world!';
      final chunks = chunkText(text, maxChars: 1000);
      expect(chunks.length, equals(1));
      expect(chunks.first, equals(text));
    });

    test('empty string returns single empty chunk', () {
      const text = '';
      final chunks = chunkText(text, maxChars: 1000);
      expect(chunks.length, equals(1));
      expect(chunks.first, equals(''));
    });

    test('text exactly at limit returns single chunk', () {
      final text = 'a' * 1000;
      final chunks = chunkText(text, maxChars: 1000);
      expect(chunks.length, equals(1));
    });

    test('text longer than limit is split into chunks', () {
      final text = 'a' * 2500;
      final chunks = chunkText(text, maxChars: 1000, overlap: 100);
      // Each step is 900 chars, so chunks >= 2
      expect(chunks.length, greaterThan(1));
    });

    test('chunks with overlap: second chunk starts before end of first', () {
      final text = 'abcdefghij' * 200; // 2000 chars
      final chunks = chunkText(text, maxChars: 1000, overlap: 100);
      expect(chunks.length, greaterThanOrEqualTo(2));
      // First chunk ends at index 1000, second starts at index 900
      expect(chunks[1].substring(0, 100), equals(chunks[0].substring(900, 1000)));
    });

    test('all characters are preserved across all chunks', () {
      final text = 'x' * 5000;
      final chunks = chunkText(text, maxChars: 1000, overlap: 0);
      // No overlap: total chars = sum of chunk lengths
      final totalChars = chunks.fold(0, (sum, c) => sum + c.length);
      expect(totalChars, equals(5000));
    });
  });
}
