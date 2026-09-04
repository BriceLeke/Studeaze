import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/models/app_models.dart';
import '../../core/providers/flashcard_provider.dart';
import '../../core/providers/app_provider.dart';
import '../../core/theme/app_theme.dart';

class FlashcardReviewScreen extends StatefulWidget {
  const FlashcardReviewScreen({super.key});

  @override
  State<FlashcardReviewScreen> createState() => _FlashcardReviewScreenState();
}

class _FlashcardReviewScreenState extends State<FlashcardReviewScreen> {
  bool _showAnswer = false;
  final int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AppProvider>().currentUser;
      if (user != null) {
        context.read<FlashcardProvider>().loadDueCards(user.id);
      }
    });
  }

  void _nextCard(int quality) {
    final flashProv = context.read<FlashcardProvider>();
    flashProv.reviewCard(flashProv.dueCards[_currentIndex], quality);
    
    setState(() {
      _showAnswer = false;
      // Index doesn't increment because we remove the reviewed card from the list
      if (flashProv.dueCards.isEmpty) {
        // Handled in build
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Daily Review', style: GoogleFonts.outfit(fontSize: 18)),
      ),
      body: Consumer<FlashcardProvider>(
        builder: (context, flashProv, _) {
          if (flashProv.dueCards.isEmpty) {
            return _buildEmptyState();
          }

          final card = flashProv.dueCards[_currentIndex];
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: (_currentIndex + 1) / (flashProv.dueCards.length + _currentIndex),
                  backgroundColor: AppColors.divider,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Card ${_currentIndex + 1} of ${flashProv.dueCards.length}',
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SpacerWidget(),
                const SizedBox(height: 40),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showAnswer = !_showAnswer),
                    child: _buildCardUI(card),
                  ),
                ),
                const SizedBox(height: 40),
                if (_showAnswer)
                  _buildRatingButtons()
                else
                  Text(
                    'Tap to reveal answer',
                    style: GoogleFonts.inter(
                        fontSize: 14, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                  ),
                const SpacerWidget(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('✅', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          Text('All caught up!',
              style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('No more cards due for review today.',
              style: GoogleFonts.inter(color: AppColors.textSecondary)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to Dashboard'),
          ),
        ],
      ),
    );
  }

  Widget _buildCardUI(Flashcard card) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (Widget child, Animation<double> animation) {
        return RotationYTransition(animation: animation, child: child);
      },
      child: Container(
        key: ValueKey(_showAnswer),
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
          border: Border.all(color: AppColors.divider),
        ),
        padding: const EdgeInsets.all(32),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _showAnswer ? 'ANSWER' : 'QUESTION',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: _showAnswer ? AppColors.success : AppColors.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _showAnswer ? card.answer : card.question,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRatingButtons() {
    return Column(
      children: [
        Text(
          'How well did you know this?',
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ratingBtn(1, 'Forgot', Colors.red),
            _ratingBtn(3, 'Hard', Colors.orange),
            _ratingBtn(4, 'Good', Colors.blue),
            _ratingBtn(5, 'Easy', Colors.green),
          ],
        ),
      ],
    );
  }

  Widget _ratingBtn(int quality, String label, Color color) {
    return Column(
      children: [
        InkWell(
          onTap: () => _nextCard(quality),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Center(
              child: Text(quality.toString(),
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: GoogleFonts.inter(fontSize: 10, color: AppColors.textSecondary)),
      ],
    );
  }
}

class RotationYTransition extends AnimatedWidget {
  const RotationYTransition({
    super.key,
    required Animation<double> animation,
    required this.child,
  }) : super(listenable: animation);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final rotation = (animation.value - 0.5) * 3.14159;
    return Transform(
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(rotation),
      alignment: Alignment.center,
      child: animation.value > 0.5 ? child : Container(color: Colors.transparent),
    );
  }
}

class SpacerWidget extends StatelessWidget {
  const SpacerWidget({super.key});
  @override
  Widget build(BuildContext context) => const Spacer();
}
