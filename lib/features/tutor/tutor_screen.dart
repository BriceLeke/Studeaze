import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../../core/theme/app_theme.dart';
import '../../core/providers/chat_provider.dart';
import '../../core/providers/subject_provider.dart';
import '../../core/providers/schedule_provider.dart';
import '../../core/providers/app_provider.dart';
import '../../core/services/document_service.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

// API keys are now handled globally via ApiConfig and ServiceLocator.
// No hardcoded keys here for production safety.

// ─── Quick-action suggestion chips ───────────────────────────────────────────
const List<Map<String, String>> _quickActions = [
  {'icon': '📅', 'label': 'Plan my day', 'prompt': 'Based on my subjects and schedule, create a focused study plan for today.'},
  {'icon': '🧠', 'label': 'Quiz me', 'prompt': 'Quiz me on one of my weakest subjects. Start with 5 questions.'},
  {'icon': '💪', 'label': 'Motivate me', 'prompt': 'Give me some motivation and remind me why I am studying hard.'},
  {'icon': '📊', 'label': 'My progress', 'prompt': 'Summarize my study progress so far and tell me what I should focus on next.'},
  {'icon': '🔥', 'label': 'Exam tips', 'prompt': 'Give me the top exam strategies and tips specific to my exam type.'},
  {'icon': '⏱️', 'label': 'Pomodoro plan', 'prompt': 'Create a Pomodoro-based study session plan for the next 2 hours.'},
];

class TutorScreen extends StatefulWidget {
  const TutorScreen({super.key});

  @override
  State<TutorScreen> createState() => _TutorScreenState();
}

class _TutorScreenState extends State<TutorScreen> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _dotController;
  bool _isInit = false;
  
  final DocumentService _docService = DocumentService();
  final ImagePicker _picker = ImagePicker();
  bool _isProcessingDoc = false;

  // Voice Mode
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _isListening = false;
  bool _voiceEnabled = false;

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _initVoice();
  }

  Future<void> _initVoice() async {
    await _tts.setLanguage("en-US");
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      _initChat();
      _isInit = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _dotController.dispose();
    super.dispose();
  }

  Future<void> _initChat() async {
    final appProv = context.read<AppProvider>();
    final subjectProv = context.read<SubjectProvider>();
    final scheduleProv = context.read<ScheduleProvider>();
    final user = appProv.currentUser;
    if (user == null) return;

    // Build voice mode button in appBar actions
    // This is handled in build

    // Build subject context string
    final subjectContext = StringBuffer();
    if (subjectProv.subjects.isEmpty) {
      subjectContext.writeln('No subjects added yet.');
    } else {
      for (final sub in subjectProv.subjects) {
        final pct =
            (subjectProv.getSubjectProgress(user.id, sub.id) * 100).round();
        subjectContext.writeln('- **${sub.name}**: $pct% complete');
      }
    }

    // Build schedule context string
    final scheduleContext = StringBuffer();
    if (scheduleProv.todayTasks.isEmpty) {
      scheduleContext.writeln('No tasks scheduled for today.');
    } else {
      final done = scheduleProv.todayTasks.where((t) => t.isCompleted).length;
      scheduleContext
          .writeln('${scheduleProv.todayTasks.length} tasks today, $done done.');
    }
    if (scheduleProv.overdueTasks.isNotEmpty) {
      scheduleContext.writeln(
          '**⚠️ ${scheduleProv.overdueTasks.length} overdue tasks** that haven\'t been rescheduled yet.');
    }

    final chatProv = context.read<ChatProvider>();
    await chatProv.initialize(
      userId: user.id,
      user: user,
      subjectContext: subjectContext.toString(),
      scheduleContext: scheduleContext.toString(),
    );

    if (mounted) setState(() {});
    _scrollToBottom();
  }

  void _toggleVoice() {
    setState(() {
      _voiceEnabled = !_voiceEnabled;
      if (!_voiceEnabled) _tts.stop();
    });
  }

  Future<void> _toggleListening() async {
    if (!_isListening) {
      bool available = false;
      try {
        available = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (mounted && _isListening) setState(() => _isListening = false);
            }
          },
          onError: (error) {
            debugPrint('Speech Error: $error');
            if (mounted) {
              setState(() => _isListening = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Speech recognition error: ${error.errorMsg}')),
              );
            }
          },
        );
      } catch (e) {
        available = false;
      }
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (result) {
            setState(() {
              _controller.text = result.recognizedWords;
              if (result.finalResult) {
                _isListening = false;
                _sendMessage(result.recognizedWords);
              }
            });
          },
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Microphone permission is required for voice input. Please enable it in your device settings.',
              ),
            ),
          );
        }
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;
    
    // Stop listening if user manually sends
    if (_isListening) {
      setState(() => _isListening = false);
      _speech.stop();
    }
    
    _controller.clear();
    setState(() {}); // Deactivate send button
    final appProv = context.read<AppProvider>();
    if (appProv.currentUser == null) return;

    final chatProv = context.read<ChatProvider>();
    await chatProv.sendMessage(appProv.currentUser!.id, text);
    _scrollToBottom();

    // Auto-read response if voice enabled
    if (_voiceEnabled && chatProv.messages.isNotEmpty) {
      final lastMsg = chatProv.messages.last;
      if (!lastMsg.isUser) {
        await _tts.speak(lastMsg.text);
      }
    }
  }

  Future<void> _clearChat() async {
    final appProv = context.read<AppProvider>();
    final chatProv = context.read<ChatProvider>();
    if (appProv.currentUser == null) return;
    await chatProv.clearHistory(appProv.currentUser!.id);
    await _initChat();
  }

  Future<void> _pickAttachment() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
              title: const Text('Take Photo of Notes'),
              onTap: () {
                Navigator.pop(context);
                _processImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.image_rounded, color: AppColors.primary),
              title: const Text('Upload from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _processImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary),
              title: const Text('Upload PDF'),
              onTap: () {
                Navigator.pop(context);
                _processPdf();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processImage(ImageSource source) async {
    final appProv = context.read<AppProvider>();
    final XFile? image = await _picker.pickImage(source: source);
    if (image == null) return;

    setState(() => _isProcessingDoc = true);
    try {
      final text = await _docService.processAndIndexDocument(
        File(image.path), 
        appProv.currentUser?.id ?? 'anon'
      );
      
      if (text.trim().isEmpty) {
        throw 'No text found in image. Please try a clearer photo.';
      }
      if (!mounted) return;
      final chatProv = context.read<ChatProvider>();
      chatProv.attachDocument(image.name, text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read notes: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessingDoc = false);
    }
  }

  Future<void> _processPdf() async {
    final appProv = context.read<AppProvider>();
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null) return;

    setState(() => _isProcessingDoc = true);
    try {
      final file = File(result.files.single.path!);
      final text = await _docService.processAndIndexDocument(
        file, 
        appProv.currentUser?.id ?? 'anon'
      );
      if (!mounted) return;
      final chatProv = context.read<ChatProvider>();
      chatProv.attachDocument(result.files.single.name, text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessingDoc = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, chat, _) {
        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: _buildAppBar(context, chat),
          body: Column(
            children: [
              Expanded(
                child: _buildMessageList(chat),
              ),
              if (_isProcessingDoc)
                const LinearProgressIndicator(minHeight: 2),
              if (chat.activeDocumentName != null)
                _buildContextChip(chat),
              if (chat.isTyping) _buildTypingIndicator(),
              _buildInputArea(context, chat),
            ],
          ),
        );
      },
    );
  }

  AppBar _buildAppBar(BuildContext context, ChatProvider chat) {
    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Studeaze AI',
                  style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              Text(
                chat.isTyping ? 'Thinking...' : 'Online • Expert Tutor',
                style: GoogleFonts.inter(
                    fontSize: 11,
                    color: chat.isTyping
                        ? AppColors.primaryLight
                        : Colors.white60),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(_voiceEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          color: _voiceEnabled ? AppColors.primary : AppColors.textSecondary,
          onPressed: _toggleVoice,
          tooltip: 'Toggle Voice Mode',
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
          tooltip: 'New Chat',
          onPressed: _clearChat,
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildMessageList(ChatProvider chat) {
    if (!chat.initialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: chat.messages.length +
          (chat.messages.isNotEmpty && chat.messages.length == 1 && !chat.messages.first.isUser
              ? 1
              : 0),
      itemBuilder: (context, index) {
        // After the welcome message, show quick actions
        if (chat.messages.length == 1 && index == 1) {
          return _buildQuickActionsSection();
        }
        final msg = chat.messages[index];
        return _buildMessageBubble(msg);
      },
    );
  }

  Widget _buildQuickActionsSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text('Quick Actions',
                style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary)),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickActions.map((action) {
              return GestureDetector(
                onTap: () => _sendMessage(action['prompt']!),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(action['icon']!,
                          style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 6),
                      Text(action['label']!,
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primary)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isUser = msg.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            // Sender label for AI
            if (!isUser)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.auto_awesome,
                          color: Colors.white, size: 10),
                    ),
                    const SizedBox(width: 4),
                    Text('Studeaze AI',
                        style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)),
                  ],
                ),
              ),

            // Bubble
            Container(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.82),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.primary
                    : Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 20),
                ),
                border: isUser
                    ? null
                    : Border.all(color: AppColors.glassBorderDark, width: 0.5),
                boxShadow: [
                  BoxShadow(
                    color: isUser 
                        ? AppColors.primary.withValues(alpha: 0.2) 
                        : Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              child: isUser
                  ? Text(msg.text,
                      style: GoogleFonts.inter(
                          color: Colors.white, fontSize: 14, height: 1.5))
                  : MarkdownBody(
                      data: msg.text,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet(
                        p: GoogleFonts.inter(
                          color:
                              Theme.of(context).textTheme.bodyLarge?.color,
                          fontSize: 14,
                          height: 1.55,
                        ),
                        strong: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimary),
                        code: GoogleFonts.sourceCodePro(
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.1),
                          color: AppColors.primary,
                          fontSize: 13,
                        ),
                        codeblockDecoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        blockquoteDecoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                                color: AppColors.primary, width: 3),
                          ),
                        ),
                      ),
                    ),
            ),

            // Timestamp + Copy
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(msg.timestamp),
                    style: GoogleFonts.inter(
                        fontSize: 10, color: AppColors.textSecondary),
                  ),
                  if (!isUser) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: msg.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Copied to clipboard'),
                            duration: Duration(seconds: 1),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      child: const Icon(Icons.copy_rounded,
                          size: 18, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
            ),
            border: Border.all(color: AppColors.divider),
          ),
          child: AnimatedBuilder(
            animation: _dotController,
            builder: (context, child) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final delay = i / 3.0;
                  final value = (_dotController.value - delay).abs();
                  final opacity =
                      (1.0 - (value * 3).clamp(0.0, 1.0)).clamp(0.3, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Opacity(
                      opacity: opacity,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContextChip(ChatProvider chat) {
    return Container(
      width: double.infinity,
      color: AppColors.primary.withValues(alpha: 0.05),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.description_rounded, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Context active: ${chat.activeDocumentName}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.textSecondary),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => chat.detachDocument(),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea(BuildContext context, ChatProvider chat) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: const Border(top: BorderSide(color: AppColors.glassBorderDark, width: 0.5)),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, size: 24),
              color: AppColors.textSecondary,
              onPressed: _isProcessingDoc ? null : _pickAttachment,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: (val) => setState(() {}),
                maxLines: 5,
                minLines: 1,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: 'Message Studeaze AI…',
                  hintStyle: GoogleFonts.inter(
                      fontSize: 15, color: AppColors.textSecondary),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                style: GoogleFonts.inter(
                    fontSize: 15,
                    color: Theme.of(context).textTheme.bodyLarge?.color),
              ),
            ),
            IconButton(
              icon: Icon(_isListening ? Icons.mic_rounded : Icons.mic_none_rounded),
              iconSize: 22,
              color: _isListening ? AppColors.error : AppColors.textSecondary,
              onPressed: chat.isTyping ? null : _toggleListening,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: chat.isTyping || _controller.text.trim().isEmpty
                  ? null
                  : () => _sendMessage(_controller.text),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: (chat.isTyping || _controller.text.trim().isEmpty)
                      ? null
                      : const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryLight],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  color: (chat.isTyping || _controller.text.trim().isEmpty)
                      ? Colors.transparent
                      : null,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    Icons.arrow_upward_rounded,
                    color: (chat.isTyping || _controller.text.trim().isEmpty)
                        ? AppColors.textSecondary
                        : Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
