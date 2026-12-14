import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/app_models.dart';
import '../repositories/flashcard_repository.dart';
import '../config/api_config.dart';

class FlashcardProvider extends ChangeNotifier {
  final FlashcardRepository _repo = FlashcardRepository();
  final List<Flashcard> _dueCards = [];
  bool _isGenerating = false;

  List<Flashcard> get dueCards => _dueCards;
  bool get isGenerating => _isGenerating;

  Future<void> loadDueCards(String userId) async {
    try {
      final cards = await _repo.getDueCards(userId);
      _dueCards.clear();
      _dueCards.addAll(cards);
    } catch (e) {
      debugPrint('FlashcardProvider error: $e');
      _dueCards.clear();
    }
    notifyListeners();
  }

  /// Generates 5 flashcards based on the topic and recent study session.
  Future<void> generateCards({
    required String userId,
    required String topicId,
    required String topicName,
    required String apiKey,
  }) async {
    if (_isGenerating) return;
    _isGenerating = true;
    notifyListeners();

    try {
      if (ApiConfig.useGemini) {
        await _generateCardsGemini(userId, topicId, topicName, apiKey);
      } else {
        await _generateCardsGroq(userId, topicId, topicName, apiKey);
      }
    } catch (e) {
      debugPrint('Error generating flashcards: $e');
    } finally {
      _isGenerating = false;
      notifyListeners();
    }
  }

  Future<void> _generateCardsGemini(String userId, String topicId, String topicName, String apiKey) async {
    final model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: apiKey.isNotEmpty ? apiKey : ApiConfig.googleAiKey,
      generationConfig: GenerationConfig(responseMimeType: 'application/json'),
    );

    final prompt = """
Generate 5 high-quality flashcards for the topic: "$topicName".
Return the response as a JSON object with a key "flashcards" containing an array of objects.
Each object must have "question" and "answer" fields.
Keep questions challenging but concise.
""";

    final response = await model.generateContent([Content.text(prompt)]);
    
    if (response.text != null) {
      final data = jsonDecode(response.text!);
      final List<dynamic> cardsJson = data['flashcards'] ?? data['cards'] ?? [];
      await _saveProcessedCards(userId, topicId, cardsJson);
    }
  }

  Future<void> _generateCardsGroq(String userId, String topicId, String topicName, String apiKey) async {
    final String groqKey = apiKey.isNotEmpty ? apiKey : ApiConfig.groqAiKey;
    const String groqUrl = 'https://api.groq.com/openai/v1/chat/completions';
    
    final prompt = """
Generate 5 high-quality flashcards for the topic: "$topicName".
Format the output as a JSON array of objects with "question" and "answer" fields.
Keep questions challenging but concise.
""";

    final response = await http.post(
      Uri.parse(groqUrl),
      headers: {
        'Authorization': 'Bearer $groqKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': 'llama-3.3-70b-versatile',
        'messages': [
          {'role': 'system', 'content': 'You are a teacher creating flashcards. Return ONLY valid JSON.'},
          {'role': 'user', 'content': prompt},
        ],
        'response_format': {'type': 'json_object'},
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final content = data['choices'][0]['message']['content'];
      final List<dynamic> cardsJson = jsonDecode(content)['flashcards'] ?? jsonDecode(content)['cards'] ?? [];
      await _saveProcessedCards(userId, topicId, cardsJson);
    }
  }

  Future<void> _saveProcessedCards(String userId, String topicId, List<dynamic> cardsJson) async {
    List<Flashcard> newCards = [];
    for (var card in cardsJson) {
      newCards.add(Flashcard(
        id: DateTime.now().millisecondsSinceEpoch.toString() + (newCards.length).toString(),
        userId: userId,
        topicId: topicId,
        question: card['question'] ?? '',
        answer: card['answer'] ?? '',
        createdAt: DateTime.now(),
      ));
    }
    await _repo.saveFlashcards(newCards);
    await loadDueCards(userId);
  }

  /// Updates a card's SM-2 stats after a review.
  /// quality: 0-5 (0: total lapse, 5: perfect response)
  Future<void> reviewCard(Flashcard card, int quality) async {
    // SM-2 Algorithm logic
    if (quality >= 3) {
      if (card.streak == 0) {
        card.interval = 1;
      } else if (card.streak == 1) {
        card.interval = 6;
      } else {
        card.interval = (card.interval * card.ease).round();
      }
      card.streak++;
    } else {
      card.streak = 0;
      card.interval = 1;
    }

    card.ease = card.ease + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
    if (card.ease < 1.3) card.ease = 1.3;
    
    card.nextReview = DateTime.now().add(Duration(days: card.interval));
    
    await _repo.updateCard(card);
    _dueCards.removeWhere((c) => c.id == card.id);
    notifyListeners();
  }

  void clear() {
    _dueCards.clear();
    _isGenerating = false;
    notifyListeners();
  }
}
