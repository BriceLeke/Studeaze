import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/providers/analytics_provider.dart';
import '../../../core/providers/flashcard_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import '../session/pomodoro_screen.dart';
import '../session/flashcard_review_screen.dart';

import '../settings/settings_screen.dart';
import '../../../core/utils/motivations.dart';
import 'widgets/rebalancer_dialog.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appProv = context.watch<AppProvider>();
    final subjectProv = context.watch<SubjectProvider>();
    final scheduleProv = context.watch<ScheduleProvider>();
    final analyticsProv = context.watch<AnalyticsProvider>();
    final flashcardProv = context.watch<FlashcardProvider>();
    final user = appProv.currentUser;
    if (user == null) return const SizedBox();

    if (!analyticsProv.statsLoaded) {
      analyticsProv.loadStats(
        user.id,
        subjectProv.subjects,
        topicsBySubject: subjectProv.topicsBySubject,
      );
    }

    final daysLeft = user.examDate?.difference(DateTime.now()).inDays;

    // Show rebalancer dialog at most once per session if there are overdue tasks
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && scheduleProv.hasOverdueTasks) {
        scheduleProv.markRebalancerPrompted();
        showRebalancerDialog(
          context,
          overdueCount: scheduleProv.overdueTasks.length,
          onReschedule: () => scheduleProv.rebalance(),
          onDismiss: () {},
        );
      }
    });

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showQuickStartDialog(context, subjectProv, scheduleProv, appProv),
        icon: const Icon(Icons.timer_outlined),
        label: const Text('Quick Study'),
      ),
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context, user, daysLeft),
          SliverPadding(
            padding: const EdgeInsets.all(18),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildMotivationCard(),
                const SizedBox(height: 20),
                _buildStatsRow(subjectProv, scheduleProv, analyticsProv),
                const SizedBox(height: 20),
                _buildSectionHeader(context, "📋 Today's Study Tasks",
                    "${scheduleProv.todayTasks.length} tasks"),
                const SizedBox(height: 12),
                if (scheduleProv.todayTasks.isEmpty)
                  _buildEmptyTasks(context, subjectProv.totalTopicsCount == 0 && subjectProv.subjects.isNotEmpty)
                else
                  ...scheduleProv.todayTasks.map((task) =>
                      _buildTaskCard(context, task, subjectProv, scheduleProv)),
                const SizedBox(height: 20),

                if (flashcardProv.dueCards.isNotEmpty) ...[
                  _buildFlashcardCTA(context, flashcardProv.dueCards.length),
                  const SizedBox(height: 20),
                ],
                _buildWeakPointsSection(context, analyticsProv, subjectProv),
                const SizedBox(height: 20),
                _buildRevisionSection(context, subjectProv, scheduleProv),
                const SizedBox(height: 24),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, AppUser user, int? daysLeft) {
    return SliverAppBar(
      expandedHeight: 140,
      pinned: true,
      backgroundColor: AppColors.backgroundDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.settings_outlined, color: Colors.white),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.9),
                  AppColors.primaryDark,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                        child: Text(
                          user.name.isNotEmpty ? user.name[0].toUpperCase() : 'S',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hello, ${user.name.split(' ').first}! 👋',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: -0.2,
                              ),
                            ),
                            Text(
                              user.examType,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (daysLeft != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: daysLeft <= 30
                                ? AppColors.accent
                                : Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$daysLeft',
                                style: GoogleFonts.outfit(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'days left',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMotivationCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.accent.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: AppColors.primaryLight, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              MotivationalQuotes.getRandomQuote(),
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary.withValues(alpha: 0.9),
                fontStyle: FontStyle.italic,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(SubjectProvider subjectProv, ScheduleProvider scheduleProv, AnalyticsProvider analyticsProv) {
    return Row(
      children: [
        Expanded(
            child: _statCard('🔥', '${scheduleProv.studyStreak}', 'Current Streak',
                AppColors.accent)),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard('🎯', '${subjectProv.completedTopicsCount}', 'Topics Mastered',
                const Color(0xFF6C63FF))),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                '⚡',
                '${(analyticsProv.todayStudyMinutes / 60).toStringAsFixed(1)}h',
                'Study Today',
                AppColors.primary)),
      ],
    );
  }

  Widget _statCard(String emoji, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.15), width: 1),
        boxShadow: [
           BoxShadow(
             color: color.withValues(alpha: 0.05),
             blurRadius: 15,
             offset: const Offset(0, 4),
           ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(height: 12),
          Text(value,
              style: GoogleFonts.outfit(
                  fontSize: 24, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 11, 
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  letterSpacing: -0.2)),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext ctx, String title, String sub) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: GoogleFonts.outfit(
                fontSize: 16, fontWeight: FontWeight.w700,
                color: AppColors.textPrimary)),
        Text(sub,
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildTaskCard(
      BuildContext context, StudyTask task, SubjectProvider subjectProv, ScheduleProvider scheduleProv) {
    Topic? topic;
    Subject? subject;
    for (final entry in subjectProv.topicsBySubject.entries) {
      final t = entry.value.firstWhere(
        (t) => t.id == task.topicId,
        orElse: () => Topic(
          id: '', subjectId: '', title: 'Unknown', estimatedMinutes: 0),
      );
      if (t.id.isNotEmpty) {
        topic = t;
        subject = subjectProv.subjects.firstWhere(
          (s) => s.id == entry.key,
          orElse: () =>
              Subject(id: '', userId: '', name: '', colorHex: 'FF2A96B6', isCustom: false),
        );
        break;
      }
    }

    final color = _parseColor(subject?.colorHex);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: task.isCompleted ? AppColors.success.withValues(alpha: 0.3) : AppColors.glassBorderDark,
          width: 0.5,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            task.isCompleted ? Icons.check_circle_rounded : Icons.menu_book_rounded,
            color: task.isCompleted ? AppColors.success : color,
            size: 24,
          ),
        ),
        title: Text(
          topic?.title ?? 'Topic',
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: task.isCompleted ? Theme.of(context).textTheme.bodySmall?.color : Theme.of(context).textTheme.bodyLarge?.color,
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${subject?.name ?? ''} • ${_formatTaskTime(task.scheduledDate)}',
            style: GoogleFonts.inter(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color),
          ),
        ),
        trailing: task.isCompleted
            ? Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: AppColors.success, size: 20),
              )
            : ElevatedButton(
                onPressed: () {
                  if (topic != null) {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PomodoroScreen(topic: topic!, task: task),
                    ));
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  textStyle: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Study'),
              ),
      ),
    );
  }

  Widget _buildEmptyTasks(BuildContext context, bool needsTopics) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(needsTopics ? '📚' : '🎉', style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 10),
          Text(
            needsTopics ? 'Add topics to generate your plan' : 'No tasks today!',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: needsTopics ? AppColors.primaryLight : AppColors.success,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            needsTopics
                ? 'Open the Subjects tab to add syllabus topics, then tap Regenerate Plan in Study Plan or Settings.'
                : 'Either your plan is complete or no tasks are scheduled.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildRevisionSection(BuildContext context, SubjectProvider subjectProv, ScheduleProvider scheduleProv) {
    final pending = scheduleProv.revisionTasks
        .where((r) =>
            !r.isCompleted &&
            r.scheduledDate.isBefore(DateTime.now().add(const Duration(days: 2))))
        .toList();
    if (pending.isEmpty) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
            context, '🔄 Revisions Due', '${pending.length} pending'),
        const SizedBox(height: 10),
        ...pending.take(3).map((r) => _buildRevisionCard(context, r, subjectProv, scheduleProv)),
      ],
    );
  }

  Widget _buildRevisionCard(
      BuildContext context, RevisionTask rev, SubjectProvider subjectProv, ScheduleProvider scheduleProv) {
    Topic? topic;
    for (final topics in subjectProv.topicsBySubject.values) {
      try {
        topic = topics.firstWhere((t) => t.id == rev.topicId);
        break;
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.refresh_rounded, color: AppColors.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(topic?.title ?? 'Topic',
                    style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                Text('Round ${rev.revisionRound} revision',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => scheduleProv.completeRevisionTask(rev),
            child: Text('Done',
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  Widget _buildFlashcardCTA(BuildContext context, int count) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.white24,
            child: Icon(Icons.style_rounded, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily Review Ready',
                    style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                Text('$count cards due for spaced repetition',
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.white70)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FlashcardReviewScreen())),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: const Text('Start'),
          ),
        ],
      ),
    );
  }

  Widget _buildWeakPointsSection(BuildContext context, AnalyticsProvider analytics, SubjectProvider subjectProv) {
    if (analytics.weakTopicIds.isEmpty) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(context, "📉 Targeted Focus", "Focus areas"),
        const SizedBox(height: 12),
        ...analytics.weakTopicIds.map((topicId) {
          Topic? topic;
          for (var tList in subjectProv.topicsBySubject.values) {
             try { topic = tList.firstWhere((t) => t.id == topicId); break; } catch(_) {}
          }
          if (topic == null) return const SizedBox();
          
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
            ),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.trending_down_rounded, color: AppColors.error, size: 20),
              title: Text(topic.title, style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text('Recent sessions showed lower confidence. Revisit soon!', 
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PomodoroScreen(topic: topic!))),
            ),
          );
        }),
      ],
    );
  }

  Color _parseColor(String? hex) {
    if (hex == null) return AppColors.primary;
    try {
      return Color(int.parse('FF${hex.replaceAll('#', '').padLeft(6, '0').substring(hex.length > 6 ? hex.length - 6 : 0)}', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  void _showQuickStartDialog(BuildContext context, SubjectProvider subjectProv, ScheduleProvider scheduleProv, AppProvider appProv) {
    Subject? selectedSubj;
    Topic? selectedTopic;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quick Study Session', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              DropdownButtonFormField<Subject>(
                decoration: const InputDecoration(labelText: 'Select Subject'),
                initialValue: selectedSubj,
                items: subjectProv.subjects.map((s) => DropdownMenuItem(value: s, child: Text(s.name))).toList(),
                onChanged: (v) => setState(() {
                  selectedSubj = v;
                  selectedTopic = null;
                }),
              ),
              const SizedBox(height: 12),
              if (selectedSubj != null)
                DropdownButtonFormField<Topic>(
                  decoration: const InputDecoration(labelText: 'Select Topic'),
                  initialValue: selectedTopic,
                  items: (subjectProv.topicsBySubject[selectedSubj!.id] ?? [])
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.title))).toList(),
                  onChanged: (v) => setState(() => selectedTopic = v),
                ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start Timer Now'),
                  onPressed: selectedTopic == null ? null : () async {
                    final task = await scheduleProv.addTask(
                      userId: appProv.currentUser!.id,
                      topicId: selectedTopic!.id,
                      scheduledDate: DateTime.now(),
                      durationMinutes: 25,
                    );
                    if (context.mounted) {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PomodoroScreen(topic: selectedTopic!, task: task),
                      ));
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  String _formatTaskTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
