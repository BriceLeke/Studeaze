import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/app_models.dart';
import '../repositories/chat_repository.dart';
import '../services/rag_service.dart';
import '../services/analytics_service.dart';
import '../di/service_locator.dart';

/// A single chat message in the conversation.
class ChatMessage {
  final String id;
  final String role; // 'user' | 'model'
  final String text;
  final DateTime timestamp;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
  });

  bool get isUser => role == 'user';

  Map<String, dynamic> toMap() => {
        'id': id,
        'role': role,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        id: map['id'] ?? '',
        role: map['role'] ?? 'model',
        text: map['text'] ?? '',
        timestamp: map['timestamp'] != null
            ? DateTime.parse(map['timestamp'])
            : DateTime.now(),
      );
}

/// Manages AI tutor state: message history, typing indicator, and persistence.
class ChatProvider extends ChangeNotifier {
  final ChatRepository _repo;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final RagService _ragService = getIt<RagService>();
  late final AnalyticsService _analytics = getIt<AnalyticsService>();

  ChatProvider({required ChatRepository repo}) : _repo = repo;

  final List<ChatMessage> _messages = [];
  // The API-format messages (role + content) for sending to the LLM
  final List<Map<String, dynamic>> _apiMessages = [];

  bool _isTyping = false;
  bool _initialized = false;
  String? _currentUserId;
  String? _notificationContext; // Extra context from uploaded notes
  String? _activeDocumentName;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isTyping => _isTyping;
  bool get initialized => _initialized;
  String? get activeDocumentName => _activeDocumentName;

  CollectionReference _chatCol(String userId) =>
      _db.collection('users').doc(userId).collection('chats');

  /// Initialize the chat with user profile context and load history.
  Future<void> initialize({
    required String userId,
    required AppUser user,
    required String subjectContext,
    required String scheduleContext,
  }) async {
    if (_initialized && _currentUserId == userId) return;
    _currentUserId = userId;

    // Build rich system prompt
    final today = DateTime.now();
    final daysLeft = user.examDate?.difference(today).inDays;

    final systemPrompt = StringBuffer();
    systemPrompt.writeln(
        "You are Studeaze AI, an expert Study Coach inside the Studeaze app. You are knowledgeable, encouraging, and highly personalized.");
    systemPrompt.writeln("\n## Student Profile");
    systemPrompt.writeln("- **Name**: ${user.name}");
    systemPrompt.writeln("- **Target Exam**: ${user.examType}");
    systemPrompt.writeln(
        "- **Preparation Level**: ${user.prepLevel}");
    systemPrompt.writeln(
        "- **Daily Study Goal**: ${user.dailyStudyHours} hrs/day");
    if (daysLeft != null) {
      systemPrompt.writeln("- **Time Until Exam**: $daysLeft days");
    }
    systemPrompt.writeln("\n## Subjects & Progress");
    systemPrompt.writeln(subjectContext);
    systemPrompt.writeln("\n## Today's Schedule");
    systemPrompt.writeln(scheduleContext);
    systemPrompt.writeln("""
\n## Your Behavior
- Always be encouraging and supportive.
- Reference the student's specific subjects, progress, and exam timeline when giving advice.
- When asked to quiz the student, create questions relevant to their weakest subjects.
- When asked for a study plan, base it on the exam date and overdue tasks.
- Format responses clearly with **bold**, bullet points, and numbered lists where appropriate.
- Keep responses concise unless a detailed explanation is needed.
""");

    _apiMessages.add({'role': 'system', 'content': systemPrompt.toString()});

    // If there's an active document context, inject it immediately
    if (_notificationContext != null) {
      _apiMessages.add({
        'role': 'system', 
        'content': "## STUDENT'S NOTES SOURCE\n${_notificationContext!}\n\nReference these notes whenever possible in your responses."
      });
    }

    // Load Firestore history
    try {
      final snapshot = await _chatCol(userId)
          .orderBy('timestamp', descending: false)
          .limit(40)
          .get();

      if (snapshot.docs.isNotEmpty) {
        for (final doc in snapshot.docs) {
          final msg =
              ChatMessage.fromMap(doc.data() as Map<String, dynamic>);
          _messages.add(msg);
          _apiMessages.add({
            'role': msg.isUser ? 'user' : 'model',
            'content': msg.text,
          });
        }
      } else {
        // Welcome message only on first session
        final greeting = ChatMessage(
          id: 'welcome',
          role: 'model',
          text:
              "👋 Hey **${user.name}**! I'm **Studeaze AI**, your personal study coach.\n\nI can see your subjects and schedule. Here's what I suggest:\n- Tap a **Quick Action** below to get started fast\n- Or just **ask me anything** — concepts, quiz questions, or a personalized study plan!",
          timestamp: DateTime.now(),
        );
        _messages.add(greeting);
      }
    } catch (_) {
      // Offline fallback — just show the greeting
      final greeting = ChatMessage(
        id: 'welcome',
        role: 'model',
        text:
            "👋 Hey **${user.name}**! I'm your Studeaze AI Study Coach. Ask me anything!",
        timestamp: DateTime.now(),
      );
      _messages.add(greeting);
    }

    _initialized = true;
    notifyListeners();
  }

  /// Send a new user message and get the AI response (Streaming).
  Future<void> sendMessage(String userId, String text) async {
    if (text.trim().isEmpty) return;

    final userMsg = ChatMessage(
      id: '${DateTime.now().millisecondsSinceEpoch}_user',
      role: 'user',
      text: text.trim(),
      timestamp: DateTime.now(),
    );

    _messages.add(userMsg);
    _apiMessages.add({'role': 'user', 'content': text.trim()});
    _isTyping = true;
    notifyListeners();

    // Persist user message
    _chatCol(userId).doc(userMsg.id).set(userMsg.toMap());

    try {
      // 1. Smart Model Selection & RAG Decision
      final isSimple = text.trim().length < 60 && 
                       !text.toLowerCase().contains('quiz') && 
                       !text.toLowerCase().contains('plan') && 
                       !text.toLowerCase().contains('explain');
      
      final useFastModel = isSimple && _notificationContext == null;
      final selectedModel = useFastModel ? ChatRepository.modelFast : ChatRepository.modelSmart;

      // 2. RAG: Fetch relevant context only if NOT a simple conversational filler
      List<String> relevantContext = [];
      if (!isSimple || _notificationContext != null) {
        relevantContext = await _ragService.getRelevantContext(text);
      }

      if (relevantContext.isNotEmpty) {
        final contextBlock = relevantContext.join('\n\n');
        _apiMessages.insert(0, {
          'role': 'system',
          'content': 'RELEVANT CONTEXT FROM NOTES:\n\n$contextBlock'
        });
      }

      // 3. Initiate Streaming Response
      final responseStream = _repo.streamMessage(_apiMessages, model: selectedModel);
      
      final aiMsgId = '${DateTime.now().millisecondsSinceEpoch}_model';
      final aiMsg = ChatMessage(
        id: aiMsgId,
        role: 'model',
        text: '', // Start empty
        timestamp: DateTime.now(),
      );
      
      _messages.add(aiMsg);
      _isTyping = false; // Hide typing indicator as we start receiving tokens
      
      StringBuffer fullResponse = StringBuffer();
      int notifyCounter = 0;

      await for (final chunk in responseStream) {
        fullResponse.write(chunk);
        
        // Update the message in the list
        final index = _messages.indexWhere((m) => m.id == aiMsgId);
        if (index != -1) {
          _messages[index] = ChatMessage(
            id: aiMsgId,
            role: 'model',
            text: fullResponse.toString(),
            timestamp: aiMsg.timestamp,
          );
        }

        // Throttle notifications to ensure smooth UI performance
        notifyCounter++;
        if (notifyCounter % 3 == 0) notifyListeners();
      }
      
      // Final notification to ensure everything is rendered
      notifyListeners();

      _analytics.logAiQuery(queryType: relevantContext.isNotEmpty ? 'rag' : (useFastModel ? 'fast' : 'direct'));

      // 4. Cleanup and Persistence
      if (relevantContext.isNotEmpty) {
        _apiMessages.removeAt(0);
      }
      _apiMessages.add({'role': 'model', 'content': fullResponse.toString()});

      // Persist final full response
      _chatCol(userId).doc(aiMsgId).set(_messages.last.toMap());

    } catch (e, s) {
      _analytics.recordError(e, s, reason: 'chat_send_message_stream');
      _handleError(e);
    }
  }

  void _handleError(dynamic e) {
    String errorText = '⚠️ Connection error. Please try again.';
    if (e.toString().contains('401') || e.toString().contains('invalid_api_key')) {
      errorText = '🔑 **Invalid or Missing API Key**\n\nPlease check your configuration.';
    }
    
    final errMsg = ChatMessage(
      id: '${DateTime.now().millisecondsSinceEpoch}_err',
      role: 'model',
      text: errorText,
      timestamp: DateTime.now(),
    );
    _messages.add(errMsg);
    _isTyping = false;
    notifyListeners();
  }

  /// Clears all messages for the user (new chat).
  Future<void> clearHistory(String userId) async {
    _messages.clear();
    _apiMessages.removeWhere((m) => m['role'] != 'system');
    _initialized = false;
    notifyListeners();

    // Delete from Firestore
    final snapshot = await _chatCol(userId).get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  /// Injects text from a document (OCR/PDF) into the conversation context.
  void attachDocument(String fileName, String content) {
    _activeDocumentName = fileName;
    _notificationContext = content;
    
    // Inject into the active session if initialized
    if (_initialized) {
      _apiMessages.add({
        'role': 'system',
        'content': "## NEW STUDENT NOTES ATTACHED: $fileName\n$content\n\nPriority: Use these notes to answer questions."
      });
      // Add a status message for the user
      _messages.add(ChatMessage(
        id: '${DateTime.now().millisecondsSinceEpoch}_system',
        role: 'model',
        text: "📎 **Linked notes: $fileName**. I've read your notes and am ready to answer questions based on them!",
        timestamp: DateTime.now(),
      ));
    }
    notifyListeners();
  }

  void detachDocument() {
    _activeDocumentName = null;
    _notificationContext = null;
    notifyListeners();
  }
}
