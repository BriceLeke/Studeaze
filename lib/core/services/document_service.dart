import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';
import 'rag_service.dart';
import '../di/service_locator.dart';

/// Handles document ingestion: OCR for images, text extraction for PDFs.
/// Chunks the extracted text and stores embeddings in Supabase via RagService.
class DocumentService {
  final TextRecognizer _textRecognizer = TextRecognizer();
  late final RagService _ragService = getIt<RagService>();

  /// Extracts text from a file (Image or PDF) and indexes it in Supabase.
  Future<String> processAndIndexDocument(File file, String userId) async {
    String text = '';
    final extension = file.path.split('.').last.toLowerCase();

    if (extension == 'pdf') {
      text = await extractTextFromPdf(file);
    } else {
      text = await extractTextFromImage(file);
    }

    if (text.isNotEmpty && text != 'No text found' && !text.startsWith('Error')) {
      final chunks = chunkText(text);
      final documentId = '${extension}_${DateTime.now().millisecondsSinceEpoch}';
      try {
        await _ragService.storeDocumentChunks(
          documentId: documentId,
          chunks: chunks,
          metadata: {'userId': userId, 'source': file.path.split('/').last},
        );
      } on OfflineException catch (e) {
        return 'Error: ${e.message}';
      }
    }
    return text;
  }

  /// Extracts text from an image file using Google ML Kit OCR.
  Future<String> extractTextFromImage(File imageFile) async {
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);
      return recognizedText.text.isEmpty ? 'No text found' : recognizedText.text;
    } catch (e) {
      debugPrint('[DocumentService] OCR error: $e');
      return 'Error reading image: $e';
    }
  }

  /// Extracts text from a PDF using the pdfx package (real extraction).
  Future<String> extractTextFromPdf(File pdfFile) async {
    try {
      final document = await PdfDocument.openFile(pdfFile.path);
      final StringBuffer buffer = StringBuffer();

      for (int i = 1; i <= document.pagesCount; i++) {
        final page = await document.getPage(i);
        // pdfx renders pages as images; we run OCR on each page for full text
        final pageImage = await page.render(
          width: page.width * 2,
          height: page.height * 2,
          format: PdfPageImageFormat.jpeg,
          backgroundColor: '#ffffff',
        );
        await page.close();

        if (pageImage != null) {
          final tempFile = File(
            '${Directory.systemTemp.path}/pdf_page_$i.jpg',
          );
          await tempFile.writeAsBytes(pageImage.bytes);
          final pageText = await extractTextFromImage(tempFile);
          if (!pageText.startsWith('Error') && pageText != 'No text found') {
            buffer.writeln('--- Page $i ---');
            buffer.writeln(pageText);
          }
          await tempFile.delete();
        }
      }

      await document.close();
      final result = buffer.toString().trim();
      return result.isEmpty ? 'No text found in PDF' : result;
    } catch (e) {
      debugPrint('[DocumentService] PDF extraction error: $e');
      return 'Error reading PDF: $e';
    }
  }

  /// Chunks text into overlapping segments for better semantic retrieval.
  /// Uses a 100-char overlap between chunks to avoid cutting context at boundaries.
  List<String> chunkText(String text, {int maxChars = 1000, int overlap = 100}) =>
      splitTextIntoChunks(text, maxChars: maxChars, overlap: overlap);

  static List<String> splitTextIntoChunks(
    String text, {
    int maxChars = 1000,
    int overlap = 100,
  }) {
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

  void dispose() {
    _textRecognizer.close();
  }
}
