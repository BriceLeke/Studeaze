import 'dart:async';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/api_config.dart';
import '../di/service_locator.dart';
import 'connectivity_service.dart';

class OfflineException implements Exception {
  final String message;
  OfflineException([this.message = 'Network unavailable']);
  @override
  String toString() => message;
}

/// Service for Retrieval-Augmented Generation (RAG) using Supabase and Gemini Embeddings.
/// Implements parallel chunk processing with a concurrency limiter and retry-backoff.
class RagService {
  final SupabaseClient _supabase = Supabase.instance.client;
  late final ConnectivityService _connectivity = getIt<ConnectivityService>();

  // Ordered fallback list for maximum API key compatibility
  final List<String> _embeddingModels = [
    'gemini-embedding-001',
    'text-embedding-004',
    'embedding-001',
  ];

  // Maximum parallel embedding requests (avoids rate-limit errors)
  static const int _concurrencyLimit = 3;

  /// Stores document chunks and their embeddings in Supabase using parallel processing.
  /// Processes [_concurrencyLimit] chunks simultaneously for 3-5x speedup.
  Future<void> storeDocumentChunks({
    required String documentId,
    required List<String> chunks,
    Map<String, dynamic>? metadata,
  }) async {
    if (!_connectivity.isConnected) {
      throw OfflineException('Network unavailable: Cannot process documents while offline.');
    }
    // Process in parallel batches of _concurrencyLimit
    for (int i = 0; i < chunks.length; i += _concurrencyLimit) {
      final batch = chunks.skip(i).take(_concurrencyLimit).toList();
      await Future.wait(
        batch.map((chunk) => _storeChunkWithRetry(
              chunk: chunk,
              documentId: documentId,
              metadata: metadata,
            )),
      );
    }
  }

  /// Stores a single chunk with exponential backoff retry for transient errors.
  Future<void> _storeChunkWithRetry({
    required String chunk,
    required String documentId,
    Map<String, dynamic>? metadata,
    int maxRetries = 3,
  }) async {
    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final embedding = await _generateEmbedding(chunk);
        await _supabase.from('document_sections').insert({
          'document_id': documentId,
          'content': chunk,
          'metadata': metadata,
          'embedding': embedding,
        });
        return; // success
      } catch (e) {
        if (attempt == maxRetries) rethrow;
        // Exponential backoff: 500ms, 1s, 2s
        await Future.delayed(Duration(milliseconds: 500 * (1 << attempt)));
      }
    }
  }

  /// Retrieves the most relevant context chunks for a query.
  Future<List<String>> getRelevantContext(String query, {int limit = 3}) async {
    if (!_connectivity.isConnected) return [];

    try {
      final queryEmbedding = await _generateEmbedding(query);

      final List<dynamic> response = await _supabase.rpc(
        'match_document_sections',
        params: {
          'query_embedding': queryEmbedding,
          'match_threshold': 0.5,
          'match_count': limit,
        },
      );

      return response.map((item) => item['content'] as String).toList();
    } catch (_) {
      // RAG context is best-effort — gracefully return empty if it fails
      return [];
    }
  }

  /// Deletes all indexed document sections belonging to [userId].
  Future<void> deleteUserDocuments(String userId) async {
    if (!_connectivity.isConnected) return;
    try {
      await _supabase
          .from('document_sections')
          .delete()
          .eq('metadata->>userId', userId);
    } catch (_) {
      // Best-effort cleanup; ignore if table/RLS doesn't allow direct delete
    }
  }

  Future<List<double>> _generateEmbedding(String text) async {
    if (ApiConfig.googleAiKey.isEmpty) {
      throw Exception('GOOGLE_AI_KEY is not configured for document embeddings.');
    }
    Object? lastError;

    for (final modelName in _embeddingModels) {
      try {
        final model = GenerativeModel(
          model: modelName,
          apiKey: ApiConfig.googleAiKey,
        );
        final content = Content.text(text);
        final result = await model.embedContent(content);
        return result.embedding.values;
      } catch (e) {
        lastError = e;
        continue;
      }
    }

    throw Exception('All embedding models failed. Last error: $lastError');
  }
}
