import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import '../auth/login_screen.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appProv = context.watch<AppProvider>();
    final user = appProv.currentUser;
    if (user == null) return const SizedBox();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile card
          _buildProfileCard(context, user, appProv),
          const SizedBox(height: 16),
          // Exam settings
          _buildSection(context, 'Exam Settings', [
            _buildInfoTile(
                Icons.school_outlined, 'Exam Type', user.examType),
            _buildInfoTile(
                Icons.calendar_today_outlined,
                'Exam Date',
                user.examDate != null
                    ? DateFormat('MMMM d, yyyy').format(user.examDate!)
                    : 'Not set'),
            _buildInfoTile(
                Icons.bar_chart_outlined, 'Prep Level',
                _prepLabel(user.prepLevel)),
            _buildInfoTile(
                Icons.timer_outlined, 'Daily Study',
                '${user.dailyStudyHours.toStringAsFixed(1)} hrs/day'),
          ]),
          const SizedBox(height: 16),
          // Actions
          _buildSection(context, 'Study Plan', [
            _buildActionTile(
              context,
              Icons.refresh_rounded,
              'Regenerate Study Plan',
              'Rebuild your plan from current topics',
              AppColors.primary,
              () async {
                final subjectProv = context.read<SubjectProvider>();
                final scheduleProv = context.read<ScheduleProvider>();
                await appProv.generateStudyPlan();
                await subjectProv.loadSubjects(appProv.currentUser!.id);
                await scheduleProv.loadForToday(appProv.currentUser!.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Study plan regenerated!'),
                        backgroundColor: AppColors.success),
                  );
                }
              },
            ),
            _buildActionTile(
              context,
              Icons.archive_outlined,
              'Archive Current Semester',
              'Clear active subjects and save to history',
              Colors.orange,
              () => _showArchiveDialog(context, appProv),
            ),
          ]),
          const SizedBox(height: 16),
          // About
          _buildSection(context, 'About', [
            _buildActionTile(
              context,
              Icons.info_outline,
              'About Studeaze',
              'By Leke Tech',
              AppColors.primary,
              () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Row(
                      children: [
                        const Icon(Icons.info_outline, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text('About Studeaze', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                      ],
                    ),
                    content: Text(
                      'Studeaze is an intelligent study planner designed to help you organize your exam preparation effectively.\n\n'
                      'How to use:\n'
                      '1. Add your subjects and break them into topics/subtopics.\n'
                      '2. Schedule study sessions in the Plan tab.\n'
                      '3. Use the Focus Timer to track study durations.\n'
                      '4. Chat with the AI Tutor for quick help and explanations.',
                      style: GoogleFonts.inter(),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                    ],
                  ),
                );
              },
            ),
          ]),
          const SizedBox(height: 20),
          // Logout
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: const Text('Sign Out',
                  style: TextStyle(color: AppColors.error)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () async {
                await appProv.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (_) => false,
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildProfileCard(
      BuildContext context, AppUser user, AppProvider appProv) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white24,
            child: Text(
              user.name.isNotEmpty ? user.name[0].toUpperCase() : 'S',
              style: GoogleFonts.outfit(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name,
                    style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
                Text(user.email,
                    style: GoogleFonts.inter(
                        fontSize: 13, color: Colors.white70)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white70),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(title,
              style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.5)),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: AppColors.primary, size: 22),
      title: Text(label,
          style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500)),
      trailing: Text(value,
          style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
    );
  }

  Widget _buildActionTile(BuildContext context, IconData icon, String title,
      String subtitle, Color color, VoidCallback onTap) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title,
          style: GoogleFonts.outfit(
              fontSize: 14, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(subtitle,
          style: GoogleFonts.inter(
              fontSize: 12, color: AppColors.textSecondary)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      onTap: onTap,
    );
  }

  String _prepLabel(String level) {
    switch (level) {
      case 'beginner':
        return '🌱 Beginner';
      case 'intermediate':
        return '📈 Intermediate';
      case 'advanced':
        return '🚀 Advanced';
      default:
        return level;
    }
  }

  void _showArchiveDialog(BuildContext context, AppProvider appProv) {
    final TextEditingController nameCtrl = TextEditingController(
      text: 'Semester ${DateFormat('MMM yyyy').format(DateTime.now())}',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Semester'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This will archive all your current subjects and topics. You can start fresh for your next term.'),
            const SizedBox(height: 16),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Semester Name',
                hintText: 'e.g. Fall 2025',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final userId = appProv.currentUser!.id;
              await context.read<SubjectProvider>().archiveCurrentTerm(userId, nameCtrl.text);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Semester archived!'), backgroundColor: AppColors.success),
                );
              }
            },
            child: const Text('Archive Now'),
          ),
        ],
      ),
    );
  }
}
