import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/providers/app_provider.dart';
import '../../core/providers/subject_provider.dart';
import '../../core/providers/schedule_provider.dart';
import '../../core/theme/app_theme.dart';
import '../main_shell.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  // Step data
  String? _examType;
  final List<String> _selectedSubjects = [];
  DateTime? _examDate;
  String _prepLevel = 'intermediate';
  double _dailyHours = 2.0;

  static const examTypes = [
    'GCE Advanced Level',
    'GCE Ordinary Level',
    'Baccalauréat',
    'BEPC',
    'Probatoire',
    'Custom / Other',
  ];

  static const commonSubjects = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English Language',
    'French',
    'History',
    'Geography',
    'Economics',
    'Literature',
    'Computer Science',
    'Further Mathematics',
    'Technical Drawing',
    'Agriculture',
    'Food & Nutrition',
  ];

  final _customSubjectCtrl = TextEditingController();
  final _customExamNameCtrl = TextEditingController();

  void _next() {
    if (_page < 4) {
      _pageController.nextPage(
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      setState(() => _page++);
    } else {
      _finish();
    }
  }

  void _back() {
    if (_page > 0) {
      _pageController.previousPage(
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      setState(() => _page--);
    }
  }

  bool get _canProceed {
    switch (_page) {
      case 0:
        if (_examType == 'Custom / Other') {
          return _customExamNameCtrl.text.trim().isNotEmpty;
        }
        return _examType != null;
      case 1:
        return _selectedSubjects.isNotEmpty;
      case 2:
        return _examDate != null;
      case 3:
        return true;
      case 4:
        return true;
    }
    return false;
  }

  Future<void> _finish() async {
    final appProv = context.read<AppProvider>();
    final subjectProv = context.read<SubjectProvider>();
    final scheduleProv = context.read<ScheduleProvider>();
    final nav = Navigator.of(context);
    
    await appProv.completeOnboarding(
      examType: _examType == 'Custom / Other' 
          ? _customExamNameCtrl.text.trim() 
          : _examType!,
      examDate: _examDate!,
      prepLevel: _prepLevel,
      dailyHours: _dailyHours,
      subjectNames: _selectedSubjects,
    );
    await appProv.generateStudyPlan();
    if (!mounted) return;
    await subjectProv.loadSubjects(appProv.currentUser!.id);
    await scheduleProv.loadForToday(appProv.currentUser!.id);
    if (!mounted) return;
    nav.pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appProv = context.watch<AppProvider>();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Progress bar
            _buildProgressBar(),
            // Page content
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildExamTypePage(),
                  _buildSubjectsPage(),
                  _buildExamDatePage(),
                  _buildPrepLevelPage(),
                  _buildDailyHoursPage(),
                ],
              ),
            ),
            // Navigation buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Row(
                children: [
                  if (_page > 0)
                    OutlinedButton(
                      onPressed: _back,
                      child: const Text('Back'),
                    ),
                  if (_page > 0) const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: (_canProceed && !appProv.isLoading)
                          ? _next
                          : null,
                      child: appProv.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Text(_page == 4 ? 'Generate My Plan 🚀' : 'Continue'),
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

  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      child: Row(
        children: List.generate(5, (i) {
          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 4,
              decoration: BoxDecoration(
                color: i <= _page ? AppColors.primary : AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPageHeader(String emoji, String title, String subtitle) {
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 48)),
        const SizedBox(height: 16),
        Text(title,
            style: GoogleFonts.outfit(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary),
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(subtitle,
            style: GoogleFonts.inter(
                fontSize: 14, color: AppColors.textSecondary),
            textAlign: TextAlign.center),
        const SizedBox(height: 28),
      ],
    );
  }

  // Step 1 – Exam Type
  Widget _buildExamTypePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildPageHeader('🎓', 'Which exam are\nyou preparing for?',
              'Choose your national exam'),
          ...examTypes.map((e) => _selectCard(
                e,
                _examType == e,
                () {
                  setState(() {
                    _examType = e;
                    if (e != 'Custom / Other') {
                      _customExamNameCtrl.clear();
                    }
                  });
                },
              )),
          if (_examType == 'Custom / Other') ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _customExamNameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Enter exam name (e.g. Semester Finals)',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
              onChanged: (v) => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }

  // Step 2 – Subjects
  Widget _buildSubjectsPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: _buildPageHeader(
                '📚', 'Select your subjects', 'Choose all subjects you\'ll study'),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: commonSubjects.map((s) {
              final sel = _selectedSubjects.contains(s);
              return FilterChip(
                label: Text(s,
                    style: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.white,
                        fontWeight: FontWeight.w600)),
                selected: sel,
                selectedColor: AppColors.accent,
                backgroundColor: AppColors.primary,
                checkmarkColor: Colors.white,
                onSelected: (_) => setState(() {
                  sel
                      ? _selectedSubjects.remove(s)
                      : _selectedSubjects.add(s);
                }),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                showCheckmark: false,
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          // Custom subject
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _customSubjectCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Add custom subject...',
                    prefixIcon: Icon(Icons.add_circle_outline),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  final val = _customSubjectCtrl.text.trim();
                  if (val.isNotEmpty && !_selectedSubjects.contains(val)) {
                    setState(() {
                      _selectedSubjects.add(val);
                      _customSubjectCtrl.clear();
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14)),
                child: const Text('Add'),
              ),
            ],
          ),
          if (_selectedSubjects.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Selected: ${_selectedSubjects.length} subject(s)',
                style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  // Step 3 – Exam Date
  Widget _buildExamDatePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildPageHeader('📅', 'When is your exam?',
              'We\'ll build your plan around this date'),
          GestureDetector(
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                initialDate:
                    DateTime.now().add(const Duration(days: 90)),
                firstDate: DateTime.now().add(const Duration(days: 1)),
                lastDate:
                    DateTime.now().add(const Duration(days: 365 * 2)),
                builder: (context, child) => Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: AppColors.primary,
                    ),
                  ),
                  child: child!,
                ),
              );
              if (date != null) setState(() => _examDate = date);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _examDate != null
                    ? AppColors.primary.withValues(alpha: 0.08)
                    : Theme.of(context).cardColor,
                border: Border.all(
                  color: _examDate != null
                      ? AppColors.primary
                      : AppColors.divider,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 48,
                    color: _examDate != null
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _examDate != null
                        ? DateFormat('MMMM d, yyyy').format(_examDate!)
                        : 'Tap to select exam date',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: _examDate != null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                  if (_examDate != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${_examDate!.difference(DateTime.now()).inDays} days remaining',
                        style: GoogleFonts.inter(
                            fontSize: 14, color: AppColors.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Step 4 – Prep Level
  Widget _buildPrepLevelPage() {
    const levels = [
      ('beginner', '🌱', 'Beginner',
          'Just starting out, need a full overview of all topics'),
      ('intermediate', '📈', 'Intermediate',
          'Have some knowledge, need structured revision'),
      ('advanced', '🚀', 'Advanced',
          'Well prepared, need focused practice and revision'),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildPageHeader('📊', 'Your preparation level',
              'Be honest — we\'ll tailor the plan for you'),
          ...levels.map((l) => _selectCard(
                '${l.$2} ${l.$3}\n${l.$4}',
                _prepLevel == l.$1,
                () => setState(() => _prepLevel = l.$1),
                subtitle: l.$4,
                title: '${l.$2} ${l.$3}',
              )),
        ],
      ),
    );
  }

  // Step 5 – Daily Hours
  Widget _buildDailyHoursPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildPageHeader('⏱️', 'Daily study hours',
              'How many hours can you study each day?'),
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border.all(color: AppColors.divider),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  '${_dailyHours.toStringAsFixed(1)} hrs/day',
                  style: GoogleFonts.outfit(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 20),
                Slider(
                  value: _dailyHours,
                  min: 0.5,
                  max: 10.0,
                  divisions: 19,
                  activeColor: AppColors.primary,
                  inactiveColor: AppColors.divider,
                  onChanged: (v) => setState(() => _dailyHours = v),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('30 min',
                        style: GoogleFonts.inter(
                            fontSize: 12, color: AppColors.textSecondary)),
                    Text('10 hrs',
                        style: GoogleFonts.inter(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _dailyHours <= 1.5
                      ? '💪 Short but focused — every minute counts!'
                      : _dailyHours <= 4
                          ? '📚 Great balance for steady progress'
                          : '🔥 Intensive mode — stay healthy!',
                  style: GoogleFonts.inter(
                      fontSize: 13, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectCard(String label, bool selected, VoidCallback onTap,
      {String? title, String? subtitle}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.08) : Theme.of(context).cardColor,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: title != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.textPrimary)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(subtitle,
                              style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ],
                      ],
                    )
                  : Text(label,
                      style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? AppColors.primary
                              : AppColors.textPrimary)),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? AppColors.primary : Colors.transparent,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.divider,
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
