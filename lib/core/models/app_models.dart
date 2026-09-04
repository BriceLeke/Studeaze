// All data models for Studeaze
import 'dart:convert';

class AppUser {
  final String id;
  String name;
  String email;
  String passwordHash;
  String examType;
  DateTime? examDate;
  String prepLevel; // beginner, intermediate, advanced
  double dailyStudyHours;
  DateTime createdAt;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.examType,
    this.examDate,
    required this.prepLevel,
    required this.dailyStudyHours,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'email': email,
        'passwordHash': passwordHash,
        'examType': examType,
        'examDate': examDate?.toIso8601String(),
        'prepLevel': prepLevel,
        'dailyStudyHours': dailyStudyHours,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppUser.fromMap(Map<String, dynamic> map) => AppUser(
        id: map['id'] ?? '',
        name: map['name'] ?? 'Student',
        email: map['email'] ?? '',
        passwordHash: map['passwordHash'] ?? '',
        examType: map['examType'] ?? '',
        examDate: map['examDate'] != null ? DateTime.tryParse(map['examDate']) : null,
        prepLevel: map['prepLevel'] ?? 'intermediate',
        dailyStudyHours: (map['dailyStudyHours'] as num?)?.toDouble() ?? 2.0,
        createdAt: map['createdAt'] != null
            ? (DateTime.tryParse(map['createdAt']) ?? DateTime.now())
            : DateTime.now(),
      );

  AppUser copyWith({
    String? name,
    String? email,
    String? passwordHash,
    String? examType,
    DateTime? examDate,
    String? prepLevel,
    double? dailyStudyHours,
  }) =>
      AppUser(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        passwordHash: passwordHash ?? this.passwordHash,
        examType: examType ?? this.examType,
        examDate: examDate ?? this.examDate,
        prepLevel: prepLevel ?? this.prepLevel,
        dailyStudyHours: dailyStudyHours ?? this.dailyStudyHours,
        createdAt: createdAt,
      );
}

class Subject {
  final String id;
  final String userId;
  String name;
  String colorHex;
  bool isCustom;
  String? termId; // set when archived into a historical term

  Subject({
    required this.id,
    required this.userId,
    required this.name,
    required this.colorHex,
    required this.isCustom,
    this.termId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'name': name,
        'colorHex': colorHex,
        'isCustom': isCustom, // native Firestore bool
        'termId': termId,
      };

  factory Subject.fromMap(Map<String, dynamic> map) => Subject(
        id: map['id'] ?? '',
        userId: map['userId'] ?? '',
        name: map['name'] ?? '',
        colorHex: map['colorHex'] ?? 'FF2A96B6',
        // Handle both legacy int (0/1 from SQLite era) and native bool (Firestore)
        isCustom: map['isCustom'] is bool
            ? map['isCustom'] as bool
            : (map['isCustom'] as int? ?? 0) == 1,
        termId: map['termId'] as String?,
      );

  Subject copyWith({String? name, String? colorHex, String? termId}) => Subject(
        id: id,
        userId: userId,
        name: name ?? this.name,
        colorHex: colorHex ?? this.colorHex,
        isCustom: isCustom,
        termId: termId ?? this.termId,
      );
}

class Subtopic {
  final String id;
  String title;
  bool isCompleted;

  Subtopic({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory Subtopic.fromMap(Map<String, dynamic> map) => Subtopic(
        id: map['id'],
        title: map['title'],
        isCompleted: map['isCompleted'] == true || map['isCompleted'] == 1,
      );
}

enum TopicStatus { notStarted, inProgress, completed }

class Topic {
  final String id;
  final String subjectId;
  String title;
  String? subtopics;
  int estimatedMinutes;
  TopicStatus status;
  DateTime? completedAt;
  int orderIndex;

  Topic({
    required this.id,
    required this.subjectId,
    required this.title,
    this.subtopics,
    required this.estimatedMinutes,
    this.status = TopicStatus.notStarted,
    this.completedAt,
    this.orderIndex = 0,
  });

  List<Subtopic> get subtopicList {
    if (subtopics == null || subtopics!.isEmpty) return [];
    try {
      final List<dynamic> list = jsonDecode(subtopics!);
      return list.map((e) => Subtopic.fromMap(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  set subtopicList(List<Subtopic> list) {
    if (list.isEmpty) {
      subtopics = null;
    } else {
      subtopics = jsonEncode(list.map((e) => e.toMap()).toList());
    }
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'subjectId': subjectId,
        'title': title,
        'subtopics': subtopics,
        'estimatedMinutes': estimatedMinutes,
        'status': status.name,
        'completedAt': completedAt?.toIso8601String(),
        'orderIndex': orderIndex,
      };

  factory Topic.fromMap(Map<String, dynamic> map) => Topic(
        id: map['id'] ?? '',
        subjectId: map['subjectId'] ?? '',
        title: map['title'] ?? '',
        subtopics: map['subtopics'] as String?,
        estimatedMinutes: (map['estimatedMinutes'] as num?)?.toInt() ?? 30,
        status: TopicStatus.values.firstWhere(
          (e) => e.name == map['status'],
          orElse: () => TopicStatus.notStarted,
        ),
        completedAt: map['completedAt'] != null
            ? DateTime.tryParse(map['completedAt'])
            : null,
        orderIndex: (map['orderIndex'] as num?)?.toInt() ?? 0,
      );

  Topic copyWith({
    String? title,
    String? subtopics,
    int? estimatedMinutes,
    TopicStatus? status,
    DateTime? completedAt,
    int? orderIndex,
  }) =>
      Topic(
        id: id,
        subjectId: subjectId,
        title: title ?? this.title,
        subtopics: subtopics ?? this.subtopics,
        estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
        status: status ?? this.status,
        completedAt: completedAt ?? this.completedAt,
        orderIndex: orderIndex ?? this.orderIndex,
      );
}

class StudyTask {
  final String id;
  final String userId;
  String topicId;
  DateTime scheduledDate;
  int durationMinutes;
  bool isCompleted;
  bool isRevision;
  DateTime? completedAt;
  String? rescheduledFromId; // tracks if this was rebalanced from another task

  StudyTask({
    required this.id,
    required this.userId,
    required this.topicId,
    required this.scheduledDate,
    required this.durationMinutes,
    this.isCompleted = false,
    this.isRevision = false,
    this.completedAt,
    this.rescheduledFromId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'topicId': topicId,
        'scheduledDate': scheduledDate.toIso8601String(),
        'durationMinutes': durationMinutes,
        'isCompleted': isCompleted,     // native Firestore bool
        'isRevision': isRevision,        // native Firestore bool
        'completedAt': completedAt?.toIso8601String(),
        'rescheduledFromId': rescheduledFromId,
      };

  factory StudyTask.fromMap(Map<String, dynamic> map) => StudyTask(
        id: map['id'] ?? '',
        userId: map['userId'] ?? '',
        topicId: map['topicId'] ?? '',
        scheduledDate: DateTime.parse(map['scheduledDate']),
        durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 0,
        // Handle legacy int and native Firestore bool
        isCompleted: map['isCompleted'] is bool
            ? map['isCompleted'] as bool
            : (map['isCompleted'] as int? ?? 0) == 1,
        isRevision: map['isRevision'] is bool
            ? map['isRevision'] as bool
            : (map['isRevision'] as int? ?? 0) == 1,
        completedAt: map['completedAt'] != null ? DateTime.parse(map['completedAt']) : null,
        rescheduledFromId: map['rescheduledFromId'] as String?,
      );

  StudyTask copyWith({bool? isCompleted, DateTime? completedAt, int? durationMinutes, String? rescheduledFromId}) => StudyTask(
        id: id,
        userId: userId,
        topicId: topicId,
        scheduledDate: scheduledDate,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        isCompleted: isCompleted ?? this.isCompleted,
        isRevision: isRevision,
        completedAt: completedAt ?? this.completedAt,
        rescheduledFromId: rescheduledFromId ?? this.rescheduledFromId,
      );
}

class StudySession {
  final String id;
  final String userId;
  final String topicId;
  final DateTime startedAt;
  DateTime? endedAt;
  int minutesLogged;
  int? confidenceRating; // 1-5, recorded after Pomodoro completes

  StudySession({
    required this.id,
    required this.userId,
    required this.topicId,
    required this.startedAt,
    this.endedAt,
    this.minutesLogged = 0,
    this.confidenceRating,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'topicId': topicId,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'minutesLogged': minutesLogged,
        'confidenceRating': confidenceRating,
      };

  factory StudySession.fromMap(Map<String, dynamic> map) => StudySession(
        id: map['id'],
        userId: map['userId'] ?? '',
        topicId: map['topicId'],
        startedAt: DateTime.parse(map['startedAt']),
        endedAt: map['endedAt'] != null ? DateTime.parse(map['endedAt']) : null,
        minutesLogged: map['minutesLogged'] ?? 0,
        confidenceRating: map['confidenceRating'],
      );
}

class RevisionTask {
  final String id;
  final String topicId;
  final String userId;
  DateTime scheduledDate;
  bool isCompleted;
  int revisionRound; // 1,2,3,4,5

  RevisionTask({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.scheduledDate,
    this.isCompleted = false,
    this.revisionRound = 1,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'topicId': topicId,
        'userId': userId,
        'scheduledDate': scheduledDate.toIso8601String(),
        'isCompleted': isCompleted,     // native Firestore bool
        'revisionRound': revisionRound,
      };

  factory RevisionTask.fromMap(Map<String, dynamic> map) => RevisionTask(
        id: map['id'] ?? '',
        topicId: map['topicId'] ?? '',
        userId: map['userId'] ?? '',
        scheduledDate: DateTime.parse(map['scheduledDate']),
        isCompleted: map['isCompleted'] is bool
            ? map['isCompleted'] as bool
            : (map['isCompleted'] as int? ?? 0) == 1,
        revisionRound: (map['revisionRound'] as num?)?.toInt() ?? 1,
      );
}

// ─── Academic Term (Semester Archiving) ──────────────────────────────────────

class AcademicTerm {
  final String id;
  final String userId;
  String name;
  DateTime startDate;
  DateTime? endDate;
  bool isArchived;

  AcademicTerm({
    required this.id,
    required this.userId,
    required this.name,
    required this.startDate,
    this.endDate,
    this.isArchived = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'isArchived': isArchived,         // native Firestore bool
      };

  factory AcademicTerm.fromMap(Map<String, dynamic> map) => AcademicTerm(
        id: map['id'] ?? '',
        userId: map['userId'] ?? '',
        name: map['name'] ?? '',
        startDate: DateTime.parse(map['startDate']),
        endDate: map['endDate'] != null ? DateTime.parse(map['endDate']) : null,
        isArchived: map['isArchived'] is bool
            ? map['isArchived'] as bool
            : (map['isArchived'] as int? ?? 0) == 1,
      );
}

// ─── AI Flashcards ──────────────────────────────────────────────────────────

class Flashcard {
  final String id;
  final String userId;
  final String topicId;
  final String question;
  final String answer;
  final DateTime createdAt;
  DateTime nextReview;
  double ease; // SM-2 ease factor
  int interval; // days
  int streak;

  Flashcard({
    required this.id,
    required this.userId,
    required this.topicId,
    required this.question,
    required this.answer,
    required this.createdAt,
    DateTime? nextReview,
    this.ease = 2.5,
    this.interval = 0,
    this.streak = 0,
  }) : nextReview = nextReview ?? createdAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'topicId': topicId,
        'question': question,
        'answer': answer,
        'createdAt': createdAt.toIso8601String(),
        'nextReview': nextReview.toIso8601String(),
        'ease': ease,
        'interval': interval,
        'streak': streak,
      };

  factory Flashcard.fromMap(Map<String, dynamic> map) => Flashcard(
        id: map['id'] ?? '',
        userId: map['userId'] ?? '',
        topicId: map['topicId'] ?? '',
        question: map['question'] ?? '',
        answer: map['answer'] ?? '',
        createdAt: DateTime.parse(map['createdAt']),
        nextReview: DateTime.parse(map['nextReview']),
        ease: (map['ease'] as num?)?.toDouble() ?? 2.5,
        interval: map['interval'] ?? 0,
        streak: map['streak'] ?? 0,
      );
}
