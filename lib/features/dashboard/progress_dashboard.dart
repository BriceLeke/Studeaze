import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:percent_indicator/percent_indicator.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/providers/analytics_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import '../home/widgets/mastery_tree_widget.dart';

class ProgressDashboard extends StatelessWidget {
  const ProgressDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final appProv = context.watch<AppProvider>();
    final subjectProv = context.watch<SubjectProvider>();
    final scheduleProv = context.watch<ScheduleProvider>();
    final analyticsProv = context.watch<AnalyticsProvider>();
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

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _buildOverviewCard(subjectProv, scheduleProv, daysLeft),
          const SizedBox(height: 16),
          _buildSyllabusCard(context, scheduleProv, analyticsProv),
          const SizedBox(height: 16),
          if (subjectProv.subjects.length >= 3) ...[
            MasteryTreeWidget(
              masteryData: analyticsProv.subjectMastery,
              subjects: subjectProv.subjects,
            ),
            const SizedBox(height: 16),
          ],
          _buildSubjectProgress(context, subjectProv, user.id),
          const SizedBox(height: 16),
          _buildStudyStats(context, subjectProv, scheduleProv, analyticsProv),
        ],
      ),
    );
  }

  Widget _buildOverviewCard(SubjectProvider subjectProv, ScheduleProvider scheduleProv, int? daysLeft) {
    final pct = subjectProv.syllabusPercentage;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary.withValues(alpha: 0.9), AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall Progress',
                      style: GoogleFonts.inter(
                          fontSize: 13, color: Colors.white70)),
                  const SizedBox(height: 4),
                  Text('${(pct * 100).toStringAsFixed(0)}% Complete',
                      style: GoogleFonts.outfit(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.5)),
                ],
              ),
              CircularPercentIndicator(
                radius: 48,
                lineWidth: 8,
                percent: pct.clamp(0.0, 1.0),
                center: Text(
                  '${(pct * 100).toStringAsFixed(0)}%',
                  style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                ),
                progressColor: AppColors.accent,
                backgroundColor: Colors.white24,
                circularStrokeCap: CircularStrokeCap.round,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _overviewStat(Icons.check_circle_outline, '${subjectProv.completedTopicsCount}',
                  'Done'),
              _divider(),
              _overviewStat(Icons.pending_outlined,
                  '${subjectProv.totalTopicsCount - subjectProv.completedTopicsCount}', 'Remaining'),
              _divider(),
              _overviewStat(Icons.local_fire_department_outlined,
                  '${scheduleProv.studyStreak}', 'Streak'),
              if (daysLeft != null) ...[
                _divider(),
                _overviewStat(Icons.calendar_today_outlined, '$daysLeft', 'Days Left'),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _overviewStat(IconData icon, String value, String label) => Expanded(
        child: Column(
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(height: 4),
            Text(value,
                style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            Text(label,
                style: GoogleFonts.inter(fontSize: 11, color: Colors.white60)),
          ],
        ),
      );

  Widget _divider() => Container(
      height: 36, width: 1, color: Colors.white24,
      margin: const EdgeInsets.symmetric(horizontal: 4));

  Widget _buildSyllabusCard(
      BuildContext context, ScheduleProvider scheduleProv, AnalyticsProvider analyticsProv) {
    final totalHours = (analyticsProv.totalStudyMinutes / 60).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Study Hours',
              style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$totalHours hrs',
                        style: GoogleFonts.outfit(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary)),
                    Text('Total time studied',
                        style: GoogleFonts.inter(
                            fontSize: 13, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.timer_outlined,
                    color: AppColors.primary, size: 36),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department, color: AppColors.accent, size: 20),
                const SizedBox(width: 8),
                Text('${scheduleProv.studyStreak} day study streak',
                    style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectProgress(BuildContext context, SubjectProvider subjectProv, String userId) {
    if (subjectProv.subjects.isEmpty) return const SizedBox();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Subject Progress',
              style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          ...subjectProv.subjects.map((s) => _buildSubjectBar(s, subjectProv, userId)),
        ],
      ),
    );
  }

  Widget _buildSubjectBar(Subject subject, SubjectProvider subjectProv, String userId) {
    final progress = subjectProv.getSubjectProgress(userId, subject.id);
    final topics = subjectProv.topicsBySubject[subject.id] ?? [];
    final completed = topics.where((t) => t.status == TopicStatus.completed).length;
    final color = _parseColor(subject.colorHex);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(subject.name,
                    style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary),
                    overflow: TextOverflow.ellipsis),
              ),
              Text('$completed/${topics.length} topics',
                  style: GoogleFonts.inter(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 6),
          LinearPercentIndicator(
            lineHeight: 8,
            percent: progress.clamp(0.0, 1.0),
            backgroundColor: color.withValues(alpha: 0.15),
            progressColor: color,
            barRadius: const Radius.circular(4),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _buildStudyStats(BuildContext context, SubjectProvider subjectProv, ScheduleProvider scheduleProv, AnalyticsProvider analyticsProv) {
    final todayHours = (analyticsProv.todayStudyMinutes / 60).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick Stats',
              style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                  child: _quickStat('Today', '$todayHours hrs',
                      Icons.wb_sunny_outlined, AppColors.accent)),
              const SizedBox(width: 10),
              Expanded(
                  child: _quickStat('Revisions', '${scheduleProv.revisionTasks.where((r) => !r.isCompleted).length}',
                      Icons.refresh_rounded, AppColors.primary)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _quickStat('Topics Total', '${subjectProv.totalTopicsCount}',
                      Icons.list_rounded, AppColors.primaryDark)),
              const SizedBox(width: 10),
              Expanded(
                  child: _quickStat('Completed', '${subjectProv.completedTopicsCount}',
                      Icons.check_circle_outline, AppColors.success)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickStat(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: color)),
                Text(label,
                    style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _parseColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '').padLeft(6, '0');
      final sub = clean.length > 6 ? clean.substring(clean.length - 6) : clean;
      return Color(int.parse('FF$sub', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }
}
