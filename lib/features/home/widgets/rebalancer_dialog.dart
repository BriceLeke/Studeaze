import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';

/// Dialog shown on app launch when overdue study tasks are detected.
/// Prompts the user to reschedule them across the next N days.
class RebalancerDialog extends StatelessWidget {
  final int overdueCount;
  final int spreadDays;
  final VoidCallback onReschedule;
  final VoidCallback onDismiss;

  const RebalancerDialog({
    super.key,
    required this.overdueCount,
    required this.spreadDays,
    required this.onReschedule,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          const Text('😴', style: TextStyle(fontSize: 44)),
          const SizedBox(height: 16),
          Text(
            'Looks like yesterday was tough.',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'You have $overdueCount missed ${overdueCount == 1 ? 'topic' : 'topics'}.\nShould I redistribute them across the next $spreadDays days?',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          // Reschedule button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                onReschedule();
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.autorenew_rounded, color: Colors.white),
              label: Text(
                'Yes, reschedule for me',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Dismiss button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                onDismiss();
                Navigator.of(context).pop();
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.divider),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'I\'ll handle it myself',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Helper to show the rebalancer bottom sheet.
void showRebalancerDialog(
  BuildContext context, {
  required int overdueCount,
  required VoidCallback onReschedule,
  required VoidCallback onDismiss,
  int spreadDays = 2,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: false,
    builder: (_) => RebalancerDialog(
      overdueCount: overdueCount,
      spreadDays: spreadDays,
      onReschedule: onReschedule,
      onDismiss: onDismiss,
    ),
  );
}
