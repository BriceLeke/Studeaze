import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/api_config.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/providers/subject_provider.dart';
import '../../../core/providers/schedule_provider.dart';
import '../../../core/providers/analytics_provider.dart';
import '../../../core/providers/flashcard_provider.dart';
import '../../../core/models/app_models.dart';
import '../../../core/theme/app_theme.dart';
import '../auth/login_screen.dart';
import 'edit_profile_screen.dart';
import 'widgets/archive_term_dialog.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _clearAllProviders(BuildContext context) {
    context.read<SubjectProvider>().clear();
    context.read<ScheduleProvider>().clear();
    context.read<AnalyticsProvider>().clear();
    context.read<FlashcardProvider>().clear();
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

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
          _buildProfileCard(context, user, appProv),
          const SizedBox(height: 16),
          _buildSection(context, 'Exam Settings', [
            _buildInfoTile(Icons.school_outlined, 'Exam Type', user.examType),
            _buildInfoTile(
                Icons.calendar_today_outlined,
                'Exam Date',
                user.examDate != null
                    ? DateFormat('MMMM d, yyyy').format(user.examDate!)
                    : 'Not set'),
            _buildInfoTile(Icons.bar_chart_outlined, 'Prep Level',
                _prepLabel(user.prepLevel)),
            _buildInfoTile(Icons.timer_outlined, 'Daily Study',
                '${user.dailyStudyHours.toStringAsFixed(1)} hrs/day'),
          ]),
          const SizedBox(height: 16),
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
                await scheduleProv.loadAllTasks(appProv.currentUser!.id);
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
              () => showArchiveTermDialog(
                context,
                onArchive: (termName) async {
                  final userId = appProv.currentUser!.id;
                  await context
                      .read<SubjectProvider>()
                      .archiveCurrentTerm(userId, termName);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Semester archived!'),
                          backgroundColor: AppColors.success),
                    );
                  }
                },
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _buildSection(context, 'Legal & Support', [
            _buildActionTile(
              context,
              Icons.privacy_tip_outlined,
              'Privacy Policy',
              'How we handle and protect your data',
              AppColors.primary,
              () => _launchUrl(ApiConfig.privacyPolicyUrl),
            ),
            _buildActionTile(
              context,
              Icons.description_outlined,
              'Terms of Service',
              'Usage terms and open-source notice',
              AppColors.primary,
              () => _launchUrl(ApiConfig.termsOfServiceUrl),
            ),
            _buildActionTile(
              context,
              Icons.support_agent_outlined,
              'Contact Support',
              ApiConfig.supportEmail,
              AppColors.primary,
              () async {
                final uri = Uri(
                  scheme: 'mailto',
                  path: ApiConfig.supportEmail,
                  queryParameters: {'subject': 'Studeaze Support Request'},
                );
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              },
            ),
            _buildActionTile(
              context,
              Icons.info_outline,
              'About Studeaze',
              'By Leke Tech • Open Source (GPL-3.0)',
              AppColors.primary,
              () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Row(
                      children: [
                        const Icon(Icons.info_outline, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text('About Studeaze',
                            style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                      ],
                    ),
                    content: Text(
                      'Studeaze is an AI-assisted study planner designed to help you organize exam preparation effectively.\n\n'
                      'How to use:\n'
                      '1. Add your subjects and break them into topics/subtopics.\n'
                      '2. Schedule study sessions in the Plan tab.\n'
                      '3. Use the Focus Timer to track study durations.\n'
                      '4. Chat with the AI Tutor for explanations and quizzes.',
                      style: GoogleFonts.inter(),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close')),
                    ],
                  ),
                );
              },
            ),
          ]),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.logout, color: AppColors.warning),
              label: const Text('Sign Out',
                  style: TextStyle(color: AppColors.warning)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.warning),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () async {
                _clearAllProviders(context);
                await appProv.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (_) => false,
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.delete_forever_outlined,
                  color: AppColors.error),
              label: const Text('Delete Account & Data',
                  style: TextStyle(color: AppColors.error)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () => _confirmDeleteAccount(context, appProv),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
      BuildContext context, AppProvider appProv) async {
    final passwordCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Account?',
            style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700, color: AppColors.error)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently deletes your account, subjects, study plans, chat history, flashcards, and indexed notes. This action cannot be undone.',
              style: GoogleFonts.inter(fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password (if signed in with email)',
                hintText: 'Leave blank if using Google Sign-In',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      passwordCtrl.dispose();
      return;
    }

    final ok = await appProv.deleteAccount(password: passwordCtrl.text);
    passwordCtrl.dispose();
    if (!context.mounted) return;

    if (ok) {
      _clearAllProviders(context);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } else {
      final msg = appProv.error == 'REAUTH_REQUIRED'
          ? 'Please enter your password or sign out and sign back in before deleting your account.'
          : (appProv.error ?? 'Failed to delete account.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.error),
      );
    }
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

  Widget _buildSection(
      BuildContext context, String title, List<Widget> children) {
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
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
      subtitle: Text(subtitle,
          style:
              GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
      trailing:
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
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
}
