import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'connectivity_service.dart';
import '../di/service_locator.dart';
import '../models/app_models.dart';
import '../repositories/schedule_repository.dart';

enum QueueActionType {
  completeTask,
  completeRevisionTask,
}

class QueuedAction {
  final int? id;
  final QueueActionType type;
  final Map<String, dynamic> payload;

  QueuedAction({this.id, required this.type, required this.payload});

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.index,
      'payload': jsonEncode(payload),
    };
  }

  factory QueuedAction.fromMap(Map<String, dynamic> map) {
    return QueuedAction(
      id: map['id'],
      type: QueueActionType.values[map['type']],
      payload: jsonDecode(map['payload']),
    );
  }
}

/// Service to handle queueing background actions (e.g. saving progress) when offline.
/// Automatically replays queued actions when the device comes back online.
class OfflineQueueService {
  late final ConnectivityService _connectivity = getIt<ConnectivityService>();
  Database? _db;
  bool _isProcessing = false;

  Future<void> init() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'offline_queue.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute(
          'CREATE TABLE queue (id INTEGER PRIMARY KEY AUTOINCREMENT, type INTEGER, payload TEXT)',
        );
      },
    );

    // Listen for connectivity changes to trigger processing
    _connectivity.statusStream.listen((isConnected) {
      if (isConnected) {
        _processQueue();
      }
    });

    // Check if initially connected to process any lingering items
    if (_connectivity.isConnected) {
      _processQueue();
    }
  }

  /// Queues an action to be executed when the network is available.
  Future<void> queueAction(QueueActionType type, Map<String, dynamic> payload) async {
    if (_db == null) return;
    
    final action = QueuedAction(type: type, payload: payload);
    await _db!.insert('queue', action.toMap());
    debugPrint('[OfflineQueueService] Action queued: $type');

    if (_connectivity.isConnected) {
      _processQueue();
    }
  }

  Future<void> _processQueue() async {
    if (_isProcessing || _db == null) return;
    _isProcessing = true;

    try {
      final List<Map<String, dynamic>> maps = await _db!.query('queue');
      final actions = maps.map((e) => QueuedAction.fromMap(e)).toList();

      if (actions.isEmpty) {
        _isProcessing = false;
        return;
      }

      debugPrint('[OfflineQueueService] Processing ${actions.length} queued actions...');
      
      final scheduleRepo = getIt<ScheduleRepository>();
      
      for (final action in actions) {
        bool success = false;
        try {
          if (action.type == QueueActionType.completeTask) {
            final task = StudyTask.fromMap(action.payload);
            await scheduleRepo.updateTask(task);
            success = true;
          } else if (action.type == QueueActionType.completeRevisionTask) {
            final task = RevisionTask.fromMap(action.payload);
            await scheduleRepo.updateRevisionTask(task);
            success = true;
          }
        } catch (e) {
          debugPrint('[OfflineQueueService] Action failed during replay: $e');
        }

        if (success && action.id != null) {
          await _db!.delete('queue', where: 'id = ?', whereArgs: [action.id]);
        }
      }
    } finally {
      _isProcessing = false;
    }
  }
}
