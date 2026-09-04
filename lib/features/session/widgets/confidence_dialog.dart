import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';

/// Bottom sheet shown after a Pomodoro session completes.
/// Asks the user to rate their confidence (1–5 stars).
class ConfidenceRatingDialog extends StatefulWidget {
  final String topicTitle;
  final void Function(int rating) onRated;

  const ConfidenceRatingDialog({
    super.key,
    required this.topicTitle,
    required this.onRated,
  });

  @override
  State<ConfidenceRatingDialog> createState() => _ConfidenceRatingDialogState();
}

class _ConfidenceRatingDialogState extends State<ConfidenceRatingDialog> {
  int _selectedRating = 0;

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
          // Handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          // Emoji + Title
          const Text('🎯', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text(
            'Session Complete!',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'How confident do you feel about\n"${widget.topicTitle}"?',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 28),
          // Star rating row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final starVal = i + 1;
              final isSelected = _selectedRating >= starVal;
              return GestureDetector(
                onTap: () => setState(() => _selectedRating = starVal),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: isSelected ? const Color(0xFFFFB400) : AppColors.textSecondary,
                    size: 44,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          // Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Not confident', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
              Text('Very confident', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 28),
          // Submit button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _selectedRating == 0
                  ? null
                  : () {
                      widget.onRated(_selectedRating);
                      Navigator.of(context).pop();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Save Rating',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Skip button
          TextButton(
            onPressed: () {
              widget.onRated(0); // 0 means skipped
              Navigator.of(context).pop();
            },
            child: Text(
              'Skip for now',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Helper to show the confidence rating bottom sheet.
Future<int> showConfidenceRatingDialog(
  BuildContext context, {
  required String topicTitle,
}) async {
  int rating = 0;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ConfidenceRatingDialog(
      topicTitle: topicTitle,
      onRated: (r) => rating = r,
    ),
  );
  return rating;
}
