import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/providers/analytics_provider.dart';
import '../../../core/providers/flashcard_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import 'widgets/confidence_dialog.dart';
import '../../../core/config/api_config.dart';

class PomodoroScreen extends StatefulWidget {
  final Topic topic;
  final StudyTask? task;

  const PomodoroScreen({super.key, required this.topic, this.task});

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen>
    with TickerProviderStateMixin {
  // Timer settings
  int _focusMinutes = 25;
  int _breakMinutes = 5;
  int _secondsLeft = 25 * 60;
  bool _isRunning = false;
  bool _isBreak = false;
  int _pomodorosCompleted = 0;
  int _totalMinutesStudied = 0;
  Timer? _timer;
  StudySession? _session;
  late AnimationController _pulseController;

  // Audio for Premium Ambient Sounds
  late AudioPlayer _audioPlayer;
  String? _currentSound;

  @override
  void initState() {
    super.initState();
    _secondsLeft = _focusMinutes * 60;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _audioPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _toggleSound(String sound) async {
    if (_currentSound == sound) {
      await _audioPlayer.stop();
      setState(() => _currentSound = null);
    } else {
      setState(() => _currentSound = sound);
      String url = '';
      if (sound == 'Rain') url = 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3';
      if (sound == 'Lofi') url = 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3';
      if (sound == 'Focus Birds') url = 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3';
      
      try {
        await _audioPlayer.setUrl(url);
        await _audioPlayer.setLoopMode(LoopMode.one);
        await _audioPlayer.play();
      } catch (e) {
        debugPrint('Error playing sound: $e');
        if (mounted) {
          setState(() => _currentSound = null);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not play ambient sound. Check your connection.'),
            ),
          );
        }
      }
    }
  }

  Future<void> _startSession() async {
    final analytics = context.read<AnalyticsProvider>();
    final appProv = context.read<AppProvider>();
    if (appProv.currentUser != null) {
      _session = await analytics.startSession(appProv.currentUser!.id, widget.topic.id);
    }
  }

  void _startTimer() async {
    if (_session == null) await _startSession();
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        _onTimerEnd();
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _secondsLeft = (_isBreak ? _breakMinutes : _focusMinutes) * 60;
    });
  }

  void _onTimerEnd() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      if (!_isBreak) {
        _pomodorosCompleted++;
        _totalMinutesStudied += _focusMinutes;
        _isBreak = true;
        _secondsLeft = _breakMinutes * 60;
      } else {
        _isBreak = false;
        _secondsLeft = _focusMinutes * 60;
      }
    });
  }

  Future<void> _completeSession() async {
    _timer?.cancel();
    final analytics = context.read<AnalyticsProvider>();
    final subjectProv = context.read<SubjectProvider>();
    final scheduleProv = context.read<ScheduleProvider>();
    final appProv = context.read<AppProvider>();
    final userId = appProv.currentUser!.id;

    int confidence = 0;
    if (mounted) {
      confidence = await showConfidenceRatingDialog(
        context,
        topicTitle: widget.topic.title,
      );
    }

    if (_session != null) {
      final elapsedMinutes = DateTime.now().difference(_session!.startedAt).inMinutes;
      if (_totalMinutesStudied > 0 || elapsedMinutes > 0) {
        await analytics.endSession(
          _session!,
          confidenceRating: confidence > 0 ? confidence : null,
        );
      }
    }

    final updatedTopic = widget.topic.copyWith(status: TopicStatus.completed, completedAt: DateTime.now());
    await subjectProv.updateTopic(userId, updatedTopic);

    if (widget.task != null) {
      await scheduleProv.completeTask(widget.task!);
    }

    await subjectProv.refreshTopicsForSubject(userId, widget.topic.subjectId);
    await scheduleProv.loadForToday(userId);

    if (mounted) {
      final flashcardProv = context.read<FlashcardProvider>();
      final apiKey = ApiConfig.currentApiKey;
      
      flashcardProv.generateCards(
        userId: userId,
        topicId: widget.topic.id,
        topicName: widget.topic.title,
        apiKey: apiKey,
      );
    }

    if (!mounted) return;
    _showCompletionDialog();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 12),
            Text('Topic Completed!',
                style: GoogleFonts.outfit(
                    fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              '"${widget.topic.title}" has been marked complete. 5 AI flashcards are ready for review!',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Back to Dashboard'),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  double get _progress {
    final total = (_isBreak ? _breakMinutes : _focusMinutes) * 60;
    return 1 - (_secondsLeft / total);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.topic.title,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(fontSize: 16)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildModeLabel(),
            const SizedBox(height: 32),
            _buildTimerDisplay(),
            const SizedBox(height: 32),
            _buildSoundSelector(),
            const SizedBox(height: 48),
            _buildControls(),
            const SizedBox(height: 48),
            _buildStatsRow(),
            const SizedBox(height: 32),
            _buildTimerSettings(),
            const SizedBox(height: 32),
            _buildCompleteButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildModeLabel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: _isBreak
            ? AppColors.success.withValues(alpha: 0.12)
            : AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _isBreak ? '☕ Break Time' : '🎯 Focus Mode',
        style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _isBreak ? AppColors.success : AppColors.primary),
      ),
    );
  }

  Widget _buildTimerDisplay() {
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: _progress,
            strokeWidth: 10,
            backgroundColor: AppColors.divider,
            color: _isBreak ? AppColors.success : AppColors.primary,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) => Text(
                  _formatTime(_secondsLeft),
                  style: GoogleFonts.outfit(
                    fontSize: 52,
                    fontWeight: FontWeight.w700,
                    color: _isRunning ? (_isBreak ? AppColors.success : AppColors.primary) : AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                _isBreak ? 'Rest & recharge' : 'Stay focused!',
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSoundSelector() {
    final sounds = ['Rain', 'Lofi', 'Focus Birds'];
    return Column(
      children: [
        Text('Premium Ambient Sounds', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: sounds.map((s) {
            final isSelected = _currentSound == s;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(s, style: GoogleFonts.inter(fontSize: 12)),
                selected: isSelected,
                onSelected: (_) => _toggleSound(s),
                selectedColor: AppColors.primary.withValues(alpha: 0.2),
                labelStyle: TextStyle(color: isSelected ? AppColors.primary : AppColors.textSecondary),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(onPressed: _resetTimer, icon: const Icon(Icons.restart_alt_rounded, size: 30)),
        const SizedBox(width: 24),
        GestureDetector(
          onTap: _isRunning ? _pauseTimer : _startTimer,
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isBreak ? AppColors.success : AppColors.primary,
            ),
            child: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 36),
          ),
        ),
        const SizedBox(width: 24),
        IconButton(onPressed: _onTimerEnd, icon: const Icon(Icons.skip_next_rounded, size: 30)),
      ],
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(child: _infoTile('🍅', '$_pomodorosCompleted', 'Sessions')),
        const SizedBox(width: 12),
        Expanded(child: _infoTile('⏱️', '${_totalMinutesStudied}m', 'Studied')),
      ],
    );
  }

  Widget _infoTile(String emoji, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.divider.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          Text(value, style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold)),
          Text(label, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildTimerSettings() {
    return Column(
      children: [
        _timerAdjust('Focus', _focusMinutes, (v) => setState(() { _focusMinutes = v; if (!_isBreak) _secondsLeft = v * 60; })),
        _timerAdjust('Break', _breakMinutes, (v) => setState(() { _breakMinutes = v; if (_isBreak) _secondsLeft = v * 60; })),
      ],
    );
  }

  Widget _timerAdjust(String label, int value, ValueChanged<int> onChange) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 14)),
        Row(
          children: [
            IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: _isRunning ? null : () => onChange((value - 5).clamp(5, 60))),
            Text('${value}m', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
            IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: _isRunning ? null : () => onChange((value + 5).clamp(5, 60))),
          ],
        ),
      ],
    );
  }

  Widget _buildCompleteButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _completeSession,
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, padding: const EdgeInsets.symmetric(vertical: 16)),
        child: const Text('Mark Topic Complete'),
      ),
    );
  }
}
