import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import '../session/pomodoro_screen.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/motivations.dart';

class StudyPlanScreen extends StatefulWidget {
  const StudyPlanScreen({super.key});

  @override
  State<StudyPlanScreen> createState() => _StudyPlanScreenState();
}

class _StudyPlanScreenState extends State<StudyPlanScreen> {
  DateTime _selectedWeek = DateTime.now();

  DateTime get _weekStart {
    final d = _selectedWeek;
    return d.subtract(Duration(days: d.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final studyProv = context.watch<ScheduleProvider>();
    final subjectProv = context.watch<SubjectProvider>();
    final appProv = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Plan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              final scaffoldMsg = ScaffoldMessenger.of(context);
              await appProv.generateStudyPlan();
              if (!mounted) return;
              await studyProv.loadAllTasks(appProv.currentUser!.id);
              scaffoldMsg.showSnackBar(
                const SnackBar(content: Text('Study plan regenerated!')),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTaskDialog(context, studyProv, subjectProv, appProv),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          _buildWeekNavigator(),
          Expanded(child: _buildTaskList(studyProv, subjectProv)),
        ],
      ),
    );
  }

  Widget _buildWeekNavigator() {
    final start = _weekStart;
    final end = start.add(const Duration(days: 6));
    return Container(
      color: AppColors.primary,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: Colors.white),
                onPressed: () => setState(() =>
                    _selectedWeek = _selectedWeek.subtract(const Duration(days: 7))),
              ),
              Text(
                '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d').format(end)}',
                style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, color: Colors.white),
                onPressed: () => setState(() =>
                    _selectedWeek = _selectedWeek.add(const Duration(days: 7))),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList(ScheduleProvider sp, SubjectProvider subjectProv) {
    final days = List.generate(7, (i) => _weekStart.add(Duration(days: i)));
    final weekTasks = <DateTime, List<StudyTask>>{};
    for (final day in days) {
      weekTasks[day] = sp.allTasks.where((t) {
        final td = t.scheduledDate;
        return td.year == day.year && td.month == day.month && td.day == day.day;
      }).toList();
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 7,
      itemBuilder: (ctx, i) {
        final day = days[i];
        final tasks = weekTasks[day] ?? [];
        final isToday = _isToday(day);
        return _buildDaySection(ctx, day, tasks, isToday, sp, subjectProv);
      },
    );
  }

  Widget _buildDaySection(BuildContext ctx, DateTime day, List<StudyTask> tasks,
      bool isToday, ScheduleProvider sp, SubjectProvider subjectProv) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 8, top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isToday ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Text(
                DateFormat('EEEE, MMM d').format(day),
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isToday ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                tasks.isEmpty ? 'No tasks' : '${tasks.length} task${tasks.length > 1 ? 's' : ''}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: isToday ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 14, bottom: 8),
            child: Text('Rest day or no scheduled topics',
                style: GoogleFonts.inter(
                    fontSize: 12, color: AppColors.textSecondary)),
          )
        else
          ...tasks.map((task) => _buildPlanTaskTile(ctx, task, sp, subjectProv)),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _buildPlanTaskTile(BuildContext ctx, StudyTask task, ScheduleProvider sp, SubjectProvider subjectProv) {
    Topic? topic;
    Subject? subject;
    for (final entry in subjectProv.topicsBySubject.entries) {
      try {
        topic = entry.value.firstWhere((t) => t.id == task.topicId);
        subject = subjectProv.subjects.firstWhere((s) => s.id == entry.key);
        break;
      } catch (_) {}
    }

    final color = _parseColor(subject?.colorHex);

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(left: 14, bottom: 8),
        decoration: BoxDecoration(
            color: AppColors.error, borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => sp.deleteTask(task),
      child: Container(
        margin: const EdgeInsets.only(left: 14, bottom: 8),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (topic != null && !task.isCompleted) {
                Navigator.of(ctx).push(MaterialPageRoute(
                  builder: (_) => PomodoroScreen(topic: topic!, task: task),
                ));
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: task.isCompleted
                    ? AppColors.success.withValues(alpha: 0.06)
                    : Theme.of(ctx).cardTheme.color,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: task.isCompleted
                      ? AppColors.success.withValues(alpha: 0.3)
                      : AppColors.glassBorderDark,
                  width: 0.5,
                ),
                boxShadow: [
                  if (!task.isCompleted)
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 40,
                    decoration: BoxDecoration(
                      color: task.isCompleted ? AppColors.success : color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(topic?.title ?? 'Topic',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: task.isCompleted
                                  ? Theme.of(ctx).textTheme.bodySmall?.color
                                  : Theme.of(ctx).textTheme.bodyLarge?.color,
                              decoration: task.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            )),
                        Text(
                          '${subject?.name ?? 'Subject'} • ${DateFormat.jm().format(task.scheduledDate)}',
                          style: GoogleFonts.inter(
                              fontSize: 12, color: Theme.of(ctx).textTheme.bodySmall?.color),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    task.isCompleted
                        ? Icons.check_circle_rounded
                        : Icons.play_circle_outline_rounded,
                    color: task.isCompleted ? AppColors.success : color,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  Color _parseColor(String? hex) {
    if (hex == null) return AppColors.primary;
    try {
      final clean = hex.replaceAll('#', '').padLeft(6, '0');
      final sub = clean.length > 6 ? clean.substring(clean.length - 6) : clean;
      return Color(int.parse('FF$sub', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  void _showAddTaskDialog(BuildContext context, ScheduleProvider sp, SubjectProvider subjectProv, AppProvider appProv) {
    Subject? selectedSubj;
    Topic? selectedTopic;
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();
    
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
              Text('Add Custom Task', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              
              DropdownButtonFormField<Subject>(
                decoration: const InputDecoration(labelText: 'Select Subject'),
                initialValue: selectedSubj,
                items: subjectProv.subjects.map((s) => DropdownMenuItem(value: s, child: Text(s.name))).toList(),
                onChanged: (v) => setState(() {
                  selectedSubj = v;
                  selectedTopic = null; // reset topic when subject changes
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
              if (selectedSubj != null) const SizedBox(height: 12),
              
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      title: Text(DateFormat('MMM d').format(selectedDate)),
                      trailing: const Icon(Icons.calendar_today, size: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.divider),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 30)),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) setState(() => selectedDate = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ListTile(
                      title: Text(selectedTime.format(context)),
                      trailing: const Icon(Icons.access_time, size: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.divider),
                      ),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: selectedTime,
                        );
                        if (picked != null) setState(() => selectedTime = picked);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: selectedTopic == null ? null : () async {
                    final scheduledDateTime = DateTime(
                      selectedDate.year, 
                      selectedDate.month, 
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute
                    );
                    final task = await sp.addTask(
                      userId: appProv.currentUser!.id,
                      topicId: selectedTopic!.id,
                      scheduledDate: scheduledDateTime,
                      durationMinutes: 60,
                    );
                    
                    await NotificationService().scheduleStudyReminderNotification(
                      id: task.id.hashCode,
                      title: 'Time to study ${selectedSubj?.name ?? "your topic"}!',
                      body: MotivationalQuotes.getRandomQuote(),
                      scheduledDate: scheduledDateTime,
                    );

                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Add to Plan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
