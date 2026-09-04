import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_models.dart';

class FlashcardRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference _cards(String userId) =>
      _db.collection('users').doc(userId).collection('flashcards');

  Future<List<Flashcard>> getCardsForTopic(String userId, String topicId) async {
    final snapshot = await _cards(userId)
        .where('topicId', isEqualTo: topicId)
        .get();
    return snapshot.docs
        .map((d) => Flashcard.fromMap(d.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Flashcard>> getDueCards(String userId) async {
    final now = DateTime.now().toIso8601String();
    final snapshot = await _cards(userId)
        .where('nextReview', isLessThanOrEqualTo: now)
        .get();
    return snapshot.docs
        .map((d) => Flashcard.fromMap(d.data() as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveFlashcards(List<Flashcard> cards) async {
    if (cards.isEmpty) return;
    final batch = _db.batch();
    for (final card in cards) {
      batch.set(_cards(card.userId).doc(card.id), card.toMap());
    }
    await batch.commit();
  }

  Future<void> updateCard(Flashcard card) =>
      _cards(card.userId).doc(card.id).update(card.toMap());
}
