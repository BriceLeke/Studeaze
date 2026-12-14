import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';
import '../config/api_config.dart';

/// Repository that manages communication with AI providers (Gemini or Groq).
class ChatRepository {
  final GenerativeModel? _geminiModel;
  final String? _groqKey;

  ChatRepository({String apiKey = ''})
      : _geminiModel = ApiConfig.useGemini
            ? GenerativeModel(
                model: 'gemini-1.5-flash',
                apiKey: apiKey.isNotEmpty ? apiKey : ApiConfig.googleAiKey,
              )
            : null,
        _groqKey = !ApiConfig.useGemini ? (apiKey.isNotEmpty ? apiKey : ApiConfig.groqAiKey) : null;

  static const String modelFast = 'llama-3.1-8b-instant';
  static const String modelSmart = 'llama-3.3-70b-versatile';

  /// Sends messages to the selected AI provider.
  Future<String> sendMessage(List<Map<String, dynamic>> messages, {String? model}) async {
    if (ApiConfig.useGemini && _geminiModel != null) {
      return _sendGeminiMessage(messages);
    } else {
      return _sendGroqMessage(messages, model ?? modelSmart);
    }
  }

  /// Streams chunks of text from the AI provider.
  Stream<String> streamMessage(List<Map<String, dynamic>> messages, {String? model}) async* {
    if (ApiConfig.useGemini) {
      yield* _streamGeminiMessage(messages);
    } else {
      yield* _streamGroqMessage(messages, model ?? modelSmart);
    }
  }

  Future<String> _sendGeminiMessage(List<Map<String, dynamic>> messages) async {
    final List<Content> history = _prepareGeminiHistory(messages);
    final lastMessage = history.removeLast();
    final chat = _geminiModel!.startChat(history: history);
    final response = await chat.sendMessage(lastMessage);
    return response.text ?? 'Sorry, I got an empty response.';
  }

  Stream<String> _streamGeminiMessage(List<Map<String, dynamic>> messages) async* {
    final List<Content> history = _prepareGeminiHistory(messages);
    final lastMessage = history.removeLast();
    final chat = _geminiModel!.startChat(history: history);
    final response = chat.sendMessageStream(lastMessage);
    await for (final chunk in response) {
      if (chunk.text != null) yield chunk.text!;
    }
  }

  List<Content> _prepareGeminiHistory(List<Map<String, dynamic>> messages) {
    return messages.map((m) {
      final role = m['role'] == 'user' ? 'user' : 'model';
      return Content(role, [TextPart(m['content'] as String)]);
    }).toList();
  }

  Future<String> _sendGroqMessage(List<Map<String, dynamic>> messages, String modelId) async {
    final response = await _callGroq(messages, modelId, stream: false);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return (data['choices'][0]['message']['content'] as String?) ?? '';
    }
    throw Exception('Groq API error ${response.statusCode}: ${response.body}');
  }

  Stream<String> _streamGroqMessage(List<Map<String, dynamic>> messages, String modelId) async* {
    final request = _buildGroqRequest(messages, modelId, stream: true);
    final client = http.Client();
    
    try {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        throw Exception('Groq Stream Error ${response.statusCode}: $body');
      }

      await for (final line in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.startsWith('data: ')) {
          final data = line.substring(6).trim();
          if (data == '[DONE]') break;
          try {
            final json = jsonDecode(data);
            final delta = json['choices'][0]['delta']['content'] as String?;
            if (delta != null) yield delta;
          } catch (_) {
            continue;
          }
        }
      }
    } finally {
      client.close();
    }
  }

  http.BaseRequest _buildGroqRequest(List<Map<String, dynamic>> messages, String modelId, {required bool stream}) {
    final String endpointUrl = ApiConfig.hasAiProxy
        ? ApiConfig.aiProxyUrl
        : 'https://api.groq.com/openai/v1/chat/completions';
    final request = http.Request('POST', Uri.parse(endpointUrl));
    request.headers.addAll({
      if (!ApiConfig.hasAiProxy) 'Authorization': 'Bearer $_groqKey',
      'Content-Type': 'application/json',
    });
    
    final groqMessages = messages.map((m) => {
      'role': m['role'] == 'model' ? 'assistant' : m['role'],
      'content': m['content'],
    }).toList();

    request.body = jsonEncode({
      'model': modelId,
      'messages': groqMessages,
      'stream': stream,
      'temperature': 0.7,
      'max_tokens': 2048,
    });
    
    return request;
  }

  Future<http.Response> _callGroq(List<Map<String, dynamic>> messages, String modelId, {required bool stream}) async {
    final request = _buildGroqRequest(messages, modelId, stream: stream);
    // Since http.post is cleaner for non-streaming, we keep it simple or use the request
    final client = http.Client();
    final streamedResponse = await client.send(request);
    return http.Response.fromStream(streamedResponse);
  }
}
