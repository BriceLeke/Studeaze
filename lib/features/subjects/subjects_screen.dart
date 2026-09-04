import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sp = context.watch<SubjectProvider>();
    final appProv = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Subjects'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSubjectDialog(context, appProv, sp),
        icon: const Icon(Icons.add),
        label: const Text('Add Subject'),
      ),
      body: sp.subjects.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.menu_book_outlined,
                      size: 64, color: AppColors.textSecondary),
                  const SizedBox(height: 12),
                  Text('No subjects yet',
                      style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.bodyLarge?.color)),
                  const SizedBox(height: 6),
                  Text('Add your exam subjects to get started',
                      style: GoogleFonts.inter(
                          fontSize: 13, color: Theme.of(context).textTheme.bodySmall?.color)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              itemCount: sp.subjects.length,
              itemBuilder: (ctx, i) {
                final subject = sp.subjects[i];
                return _buildSubjectCard(ctx, subject, sp, appProv);
              },
            ),
    );
  }

  Widget _buildSubjectCard(BuildContext context, Subject subject,
      SubjectProvider sp, AppProvider appProv) {
    final topics = sp.topicsBySubject[subject.id] ?? [];
    final completed = topics.where((t) => t.status == TopicStatus.completed).length;
    final color = _parseColor(subject.colorHex);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ExpansionTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_stories_rounded, color: color, size: 22),
          ),
          title: Text(subject.name,
              style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyLarge?.color)),
          subtitle: Text('$completed/${topics.length} topics done',
              style: GoogleFonts.inter(
                  fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                color: AppColors.error,
                onPressed: () => _confirmDelete(context, subject, sp),
              ),
              const Icon(Icons.expand_more),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                children: [
                  ...topics.map((t) => _buildTopicTile(context, t, subject, sp, appProv)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Topic'),
                      onPressed: () =>
                          _showAddTopicDialog(context, subject, sp),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopicTile(BuildContext context, Topic topic, Subject subject,
      SubjectProvider sp, AppProvider appProv) {
    final color = _statusColor(topic.status);
    final subtopics = topic.subtopicList;
    final completedCount = subtopics.where((s) => s.isCompleted).length;
    final totalCount = subtopics.length;
    final progress = totalCount > 0 ? completedCount / totalCount : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.glassBorderDark, width: 0.5),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: Icon(_statusIcon(topic.status), color: color, size: 20),
          title: Text(topic.title,
              style: GoogleFonts.inter(
                  fontSize: 13, fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyLarge?.color)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${topic.estimatedMinutes} min',
                  style: GoogleFonts.inter(
                      fontSize: 11, color: Theme.of(context).textTheme.bodySmall?.color)),
              if (totalCount > 0) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: progress,
                  backgroundColor: color.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ],
          ),
          trailing: PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18),
            onSelected: (val) async {
              final userId = appProv.currentUser!.id;
              if (val == 'complete') {
                await sp.updateTopic(userId, topic.copyWith(status: TopicStatus.completed, completedAt: DateTime.now()));
              } else if (val == 'progress') {
                await sp.updateTopic(userId, topic.copyWith(status: TopicStatus.inProgress));
              } else if (val == 'reset') {
                await sp.updateTopic(userId, topic.copyWith(status: TopicStatus.notStarted, completedAt: null));
              } else if (val == 'delete') {
                await sp.deleteTopic(userId, topic.subjectId, topic.id);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'complete', child: Text('Mark Complete')),
              const PopupMenuItem(value: 'progress', child: Text('Mark In Progress')),
              const PopupMenuItem(value: 'reset', child: Text('Reset')),
              const PopupMenuItem(value: 'delete',
                  child: Text('Delete', style: TextStyle(color: AppColors.error))),
            ],
          ),
          children: subtopics.isEmpty ? [] : [
            Padding(
               padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
               child: Column(
                 children: subtopics.map((s) => CheckboxListTile(
                   title: Text(s.title, style: GoogleFonts.inter(fontSize: 13, color: Theme.of(context).textTheme.bodyLarge?.color, decoration: s.isCompleted ? TextDecoration.lineThrough : null)),
                   value: s.isCompleted,
                   dense: true,
                   activeColor: AppColors.primary,
                   controlAffinity: ListTileControlAffinity.leading,
                   contentPadding: EdgeInsets.zero,
                   onChanged: (val) async {
                     s.isCompleted = val ?? false;
                     topic.subtopicList = subtopics; // uses setter to encode JSON
                     await sp.updateTopic(appProv.currentUser!.id, topic);
                   },
                 )).toList(),
               ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _statusIcon(TopicStatus status) {
    switch (status) {
      case TopicStatus.completed:
        return Icons.check_circle_rounded;
      case TopicStatus.inProgress:
        return Icons.timelapse_rounded;
      case TopicStatus.notStarted:
        return Icons.radio_button_unchecked;
    }
  }

  Color _statusColor(TopicStatus status) {
    switch (status) {
      case TopicStatus.completed:
        return AppColors.success;
      case TopicStatus.inProgress:
        return AppColors.accent;
      case TopicStatus.notStarted:
        return AppColors.textSecondary;
    }
  }

  void _showAddSubjectDialog(
      BuildContext context, AppProvider appProv, SubjectProvider sp) {
    final ctrl = TextEditingController();
    String colorHex = 'FF2A96B6';
    final colors = AppColors.subjectColors;
    int selectedColorIdx = 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add Subject',
                style: GoogleFonts.outfit(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextFormField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Subject name',
                prefixIcon: Icon(Icons.menu_book_outlined),
              ),
            ),
            const SizedBox(height: 16),
            Text('Color',
                style: GoogleFonts.inter(
                    fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            StatefulBuilder(
              builder: (_, setState) => Wrap(
                spacing: 10,
                children: List.generate(colors.length, (i) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedColorIdx = i;
                        colorHex = colors[i].toARGB32().toRadixString(16);
                      });
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selectedColorIdx == i
                              ? Colors.black
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  if (ctrl.text.isNotEmpty) {
                    await sp.addSubject(
                        userId: appProv.currentUser!.id,
                        name: ctrl.text.trim(),
                        colorHex: colorHex);
                    if (context.mounted) Navigator.of(ctx).pop();
                  }
                },
                child: const Text('Add Subject'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTopicDialog(
      BuildContext context, Subject subject, SubjectProvider sp) {
    final titleCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    int duration = 60;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: StatefulBuilder(
          builder: (_, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add Topic to ${subject.name}',
                  style: GoogleFonts.outfit(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextFormField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Topic title',
                  prefixIcon: Icon(Icons.bookmark_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: subCtrl,
                decoration: const InputDecoration(
                  hintText: 'Subtopics (optional)',
                  prefixIcon: Icon(Icons.list),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Text('Estimated Duration: $duration minutes',
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              Slider(
                value: duration.toDouble(),
                min: 15,
                max: 300,
                divisions: 19,
                label: '$duration min',
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => duration = v.toInt()),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.isNotEmpty) {
                      String? subtopicsJson;
                      if (subCtrl.text.trim().isNotEmpty) {
                        final lines = subCtrl.text.trim().split('\n');
                        int idCounter = 1;
                        final subtopicsList = lines
                            .where((l) => l.trim().isNotEmpty)
                            .map((l) => Subtopic(id: 's_${idCounter++}', title: l.trim()))
                            .toList();
                        if (subtopicsList.isNotEmpty) {
                          subtopicsJson = jsonEncode(subtopicsList.map((e) => e.toMap()).toList());
                        }
                      }
                      await sp.addTopic(
                          userId: subject.userId,
                          subjectId: subject.id,
                          title: titleCtrl.text.trim(),
                          estimatedMinutes: duration,
                          subtopics: subtopicsJson);
                      if (context.mounted) Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Add Topic'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(
      BuildContext context, Subject subject, SubjectProvider sp) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${subject.name}?',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
        content: Text('All topics under this subject will also be removed.',
            style: GoogleFonts.inter()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              final userId = Provider.of<AppProvider>(context, listen: false).currentUser!.id;
              sp.deleteSubject(userId, subject.id);
              Navigator.pop(context);
            },
            child: const Text('Delete'),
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
