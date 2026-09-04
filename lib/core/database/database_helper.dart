import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/app_models.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'studeaze.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        passwordHash TEXT NOT NULL,
        examType TEXT NOT NULL,
        examDate TEXT,
        prepLevel TEXT NOT NULL,
        dailyStudyHours REAL NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE subjects (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        name TEXT NOT NULL,
        colorHex TEXT NOT NULL,
        isCustom INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (userId) REFERENCES users(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE topics (
        id TEXT PRIMARY KEY,
        subjectId TEXT NOT NULL,
        title TEXT NOT NULL,
        subtopics TEXT,
        estimatedMinutes INTEGER NOT NULL DEFAULT 60,
        status TEXT NOT NULL DEFAULT 'notStarted',
        completedAt TEXT,
        orderIndex INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (subjectId) REFERENCES subjects(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE study_tasks (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        topicId TEXT NOT NULL,
        scheduledDate TEXT NOT NULL,
        durationMinutes INTEGER NOT NULL,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        isRevision INTEGER NOT NULL DEFAULT 0,
        completedAt TEXT,
        FOREIGN KEY (userId) REFERENCES users(id),
        FOREIGN KEY (topicId) REFERENCES topics(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE study_sessions (
        id TEXT PRIMARY KEY,
        topicId TEXT NOT NULL,
        startedAt TEXT NOT NULL,
        endedAt TEXT,
        minutesLogged INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (topicId) REFERENCES topics(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE revision_tasks (
        id TEXT PRIMARY KEY,
        topicId TEXT NOT NULL,
        userId TEXT NOT NULL,
        scheduledDate TEXT NOT NULL,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        revisionRound INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (topicId) REFERENCES topics(id),
        FOREIGN KEY (userId) REFERENCES users(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE terms (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        name TEXT NOT NULL,
        startDate TEXT NOT NULL,
        endDate TEXT,
        isArchived INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (userId) REFERENCES users(id)
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add confidence rating to study sessions
      await db.execute(
          'ALTER TABLE study_sessions ADD COLUMN confidenceRating INTEGER');
      // Add rescheduledFromId to study tasks (rebalancer tracking)
      await db.execute(
          'ALTER TABLE study_tasks ADD COLUMN rescheduledFromId TEXT');
      // Add termId to subjects (semester archiving)
      await db.execute('ALTER TABLE subjects ADD COLUMN termId TEXT');
      // Create the terms table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS terms (
          id TEXT PRIMARY KEY,
          userId TEXT NOT NULL,
          name TEXT NOT NULL,
          startDate TEXT NOT NULL,
          endDate TEXT,
          isArchived INTEGER NOT NULL DEFAULT 0,
          FOREIGN KEY (userId) REFERENCES users(id)
        )
      ''');
    }
  }

  // ─── User ────────────────────────────────────────────────────────────────────

  Future<void> insertUser(AppUser user) async {
    final db = await database;
    await db.insert('users', user.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<AppUser?> getUserByEmail(String email) async {
    final db = await database;
    final res = await db.query('users', where: 'email = ?', whereArgs: [email]);
    return res.isEmpty ? null : AppUser.fromMap(res.first);
  }

  Future<AppUser?> getUserById(String id) async {
    final db = await database;
    final res = await db.query('users', where: 'id = ?', whereArgs: [id]);
    return res.isEmpty ? null : AppUser.fromMap(res.first);
  }

  Future<void> updateUser(AppUser user) async {
    final db = await database;
    await db.update('users', user.toMap(), where: 'id = ?', whereArgs: [user.id]);
  }

  // ─── Subjects ────────────────────────────────────────────────────────────────

  Future<void> insertSubject(Subject subject) async {
    final db = await database;
    await db.insert('subjects', subject.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Subject>> getSubjectsByUser(String userId) async {
    final db = await database;
    final res = await db.query('subjects', where: 'userId = ?', whereArgs: [userId]);
    return res.map((e) => Subject.fromMap(e)).toList();
  }

  Future<Subject?> getSubjectById(String id) async {
    final db = await database;
    final res = await db.query('subjects', where: 'id = ?', whereArgs: [id]);
    return res.isEmpty ? null : Subject.fromMap(res.first);
  }

  Future<void> updateSubject(Subject subject) async {
    final db = await database;
    await db.update('subjects', subject.toMap(), where: 'id = ?', whereArgs: [subject.id]);
  }

  Future<void> deleteSubject(String id) async {
    final db = await database;
    await db.delete('subjects', where: 'id = ?', whereArgs: [id]);
  }

  // ─── Topics ──────────────────────────────────────────────────────────────────

  Future<void> insertTopic(Topic topic) async {
    final db = await database;
    await db.insert('topics', topic.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Topic>> getTopicsBySubject(String subjectId) async {
    final db = await database;
    final res = await db.query('topics',
        where: 'subjectId = ?', whereArgs: [subjectId], orderBy: 'orderIndex ASC');
    return res.map((e) => Topic.fromMap(e)).toList();
  }

  Future<Topic?> getTopicById(String id) async {
    final db = await database;
    final res = await db.query('topics', where: 'id = ?', whereArgs: [id]);
    return res.isEmpty ? null : Topic.fromMap(res.first);
  }

  Future<void> updateTopic(Topic topic) async {
    final db = await database;
    await db.update('topics', topic.toMap(), where: 'id = ?', whereArgs: [topic.id]);
  }

  Future<void> deleteTopic(String id) async {
    final db = await database;
    await db.delete('topics', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Topic>> getAllTopicsByUser(String userId) async {
    final db = await database;
    final res = await db.rawQuery('''
      SELECT t.* FROM topics t
      INNER JOIN subjects s ON t.subjectId = s.id
      WHERE s.userId = ?
    ''', [userId]);
    return res.map((e) => Topic.fromMap(e)).toList();
  }

  // ─── Study Tasks ─────────────────────────────────────────────────────────────

  Future<void> insertStudyTask(StudyTask task) async {
    final db = await database;
    await db.insert('study_tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertStudyTasks(List<StudyTask> tasks) async {
    final db = await database;
    final batch = db.batch();
    for (final t in tasks) {
      batch.insert('study_tasks', t.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<List<StudyTask>> getTasksByDate(String userId, DateTime date) async {
    final db = await database;
    final dateStr = date.toIso8601String().split('T')[0];
    final res = await db.query(
      'study_tasks',
      where: "userId = ? AND scheduledDate LIKE ?",
      whereArgs: [userId, '$dateStr%'],
    );
    return res.map((e) => StudyTask.fromMap(e)).toList();
  }

  Future<List<StudyTask>> getStudyTasksByUser(String userId) async {
    final db = await database;
    final res = await db.query('study_tasks',
        where: 'userId = ? AND isRevision = 0', whereArgs: [userId], orderBy: 'scheduledDate ASC');
    return res.map((e) => StudyTask.fromMap(e)).toList();
  }

  Future<List<StudyTask>> getPendingTasksByUser(String userId) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final res = await db.query(
      'study_tasks',
      where: 'userId = ? AND isCompleted = 0 AND scheduledDate < ?',
      whereArgs: [userId, now],
      orderBy: 'scheduledDate ASC',
    );
    return res.map((e) => StudyTask.fromMap(e)).toList();
  }

  Future<void> updateStudyTask(StudyTask task) async {
    final db = await database;
    await db.update('study_tasks', task.toMap(), where: 'id = ?', whereArgs: [task.id]);
  }

  Future<void> deleteTasksForUser(String userId) async {
    final db = await database;
    await db.delete('study_tasks', where: 'userId = ?', whereArgs: [userId]);
  }

  // ─── Study Sessions ──────────────────────────────────────────────────────────

  Future<void> insertStudySession(StudySession session) async {
    final db = await database;
    await db.insert('study_sessions', session.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateStudySession(StudySession session) async {
    final db = await database;
    await db.update('study_sessions', session.toMap(), where: 'id = ?', whereArgs: [session.id]);
  }

  Future<List<StudySession>> getSessionsByTopic(String topicId) async {
    final db = await database;
    final res = await db.query('study_sessions',
        where: 'topicId = ?', whereArgs: [topicId], orderBy: 'startedAt DESC');
    return res.map((e) => StudySession.fromMap(e)).toList();
  }

  Future<int> getTotalMinutesByUser(String userId) async {
    final db = await database;
    final res = await db.rawQuery('''
      SELECT SUM(ss.minutesLogged) as total FROM study_sessions ss
      INNER JOIN topics t ON ss.topicId = t.id
      INNER JOIN subjects s ON t.subjectId = s.id
      WHERE s.userId = ?
    ''', [userId]);
    return (res.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<int> getTodayMinutesByUser(String userId) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    final res = await db.rawQuery('''
      SELECT SUM(ss.minutesLogged) as total FROM study_sessions ss
      INNER JOIN topics t ON ss.topicId = t.id
      INNER JOIN subjects s ON t.subjectId = s.id
      WHERE s.userId = ? AND ss.startedAt LIKE ?
    ''', [userId, '$today%']);
    return (res.first['total'] as num?)?.toInt() ?? 0;
  }

  // ─── Revision Tasks ──────────────────────────────────────────────────────────

  Future<void> insertRevisionTask(RevisionTask task) async {
    final db = await database;
    await db.insert('revision_tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<RevisionTask>> getRevisionTasksByUser(String userId) async {
    final db = await database;
    final res = await db.query('revision_tasks',
        where: 'userId = ?', whereArgs: [userId], orderBy: 'scheduledDate ASC');
    return res.map((e) => RevisionTask.fromMap(e)).toList();
  }

  Future<List<RevisionTask>> getPendingRevisionsByUser(String userId) async {
    final db = await database;
    final res = await db.query(
      'revision_tasks',
      where: 'userId = ? AND isCompleted = 0',
      whereArgs: [userId],
      orderBy: 'scheduledDate ASC',
    );
    return res.map((e) => RevisionTask.fromMap(e)).toList();
  }

  Future<void> updateRevisionTask(RevisionTask task) async {
    final db = await database;
    await db.update('revision_tasks', task.toMap(), where: 'id = ?', whereArgs: [task.id]);
  }
}
