import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';

/// Repository for semester archiving operations via Firestore.
/// Data is scoped under users/{userId}/terms and users/{userId}/subjects.
class ArchiveRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  CollectionReference _terms(String userId) =>
      _db.collection('users').doc(userId).collection('terms');

  CollectionReference _subjects(String userId) =>
      _db.collection('users').doc(userId).collection('subjects');

  /// Archives all active subjects under a named academic term.
  Future<AcademicTerm> archiveTerm({
    required String userId,
    required String termName,
    required List<Subject> activeSubjects,
  }) async {
    final now = DateTime.now();
    final term = AcademicTerm(
      id: _uuid.v4(),
      userId: userId,
      name: termName,
      startDate: now.subtract(const Duration(days: 120)), // estimate term start
      endDate: now,
      isArchived: true,
    );

    final batch = _db.batch();
    
    // Insert the term record
    batch.set(_terms(userId).doc(term.id), term.toMap());

    // Stamp each subject with this term's ID
    for (final subject in activeSubjects) {
      batch.update(_subjects(userId).doc(subject.id), {'termId': term.id});
    }

    await batch.commit();
    return term;
  }

  Future<List<AcademicTerm>> getArchivedTerms(String userId) async {
    final snapshot = await _terms(userId)
        .where('isArchived', isEqualTo: true)
        .orderBy('endDate', descending: true)
        .get();
    return snapshot.docs
        .map((doc) => AcademicTerm.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  /// Returns subjects that belong to a specific archived term.
  Future<List<Subject>> getSubjectsForTerm(String userId, String termId) async {
    final snapshot = await _subjects(userId)
        .where('termId', isEqualTo: termId)
        .get();
    return snapshot.docs
        .map((doc) => Subject.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  /// Returns only subjects with no termId (the active current subjects).
  Future<List<Subject>> getActiveSubjects(String userId) async {
    final snapshot = await _subjects(userId)
        .where('termId', isNull: true)
        .get();
    return snapshot.docs
        .map((doc) => Subject.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }
}
