import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/providers/app_provider.dart';
import '../../core/providers/subject_provider.dart';
import '../../core/providers/schedule_provider.dart';
import '../../core/providers/flashcard_provider.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/app_theme.dart';

import 'home/home_screen.dart';
import 'study_plan/study_plan_screen.dart';
import 'subjects/subjects_screen.dart';
import 'dashboard/progress_dashboard.dart';
import 'tutor/tutor_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  bool _isOnline = true;
  late final StreamSubscription<bool> _connectivitySub;

  static const List<Widget> _screens = [
    HomeScreen(),
    StudyPlanScreen(),
    SubjectsScreen(),
    ProgressDashboard(),
    TutorScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userId = context.read<AppProvider>().currentUser?.id;
      if (userId != null) {
        context.read<SubjectProvider>().loadSubjects(userId);
        context.read<ScheduleProvider>().loadForToday(userId);
        context.read<ScheduleProvider>().loadAllTasks(userId);
        context.read<FlashcardProvider>().loadDueCards(userId);
      }
    });

    // Monitor connectivity
    final connectivityService = getIt<ConnectivityService>();
    _isOnline = connectivityService.isConnected;
    _connectivitySub = connectivityService.statusStream.listen((isOnline) {
      if (mounted) setState(() => _isOnline = isOnline);
    });
  }

  @override
  void dispose() {
    _connectivitySub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // Crucial for glassmorphism to show background underneath
      body: Stack(
        children: [
          IndexedStack(
            index: _selectedIndex,
            children: _screens,
          ),
          // ── Floating Offline Banner ──────────────────────────────────────────────
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutBack,
                offset: _isOnline ? const Offset(0, -1.5) : const Offset(0, 0.1),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: _isOnline ? 0.0 : 1.0,
                  child: Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.warning.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded,
                            size: 16, color: Colors.black87),
                        const SizedBox(width: 8),
                        Text(
                          "Offline — AI features disabled",
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: const Border(top: BorderSide(color: AppColors.glassBorderDark, width: 0.5)),
        ),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              color: AppColors.glassDark, // The glassmorphic tint
              child: SafeArea(
                child: BottomNavigationBar(
                  backgroundColor: Colors.transparent, // Ensures glass shows through
                  currentIndex: _selectedIndex,
                  onTap: (i) {
                    // Block AI Tutor tab when offline
                    if (i == 4 && !_isOnline) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'AI Tutor requires an internet connection.',
                            style: GoogleFonts.inter(fontSize: 13),
                          ),
                          backgroundColor: AppColors.warning,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      return;
                    }
                    setState(() => _selectedIndex = i);
                  },
                  items: const [
                    BottomNavigationBarItem(
                        icon: Icon(Icons.home_outlined),
                        activeIcon: Icon(Icons.home_rounded),
                        label: 'Home'),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.calendar_today_outlined),
                        activeIcon: Icon(Icons.calendar_today_rounded),
                        label: 'Plan'),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.menu_book_outlined),
                        activeIcon: Icon(Icons.menu_book_rounded),
                        label: 'Subjects'),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.bar_chart_outlined),
                        activeIcon: Icon(Icons.bar_chart_rounded),
                        label: 'Progress'),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.smart_toy_outlined),
                        activeIcon: Icon(Icons.smart_toy_rounded),
                        label: 'Tutor'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
