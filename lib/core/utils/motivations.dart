import 'dart:math';

class MotivationalQuotes {
  static const List<String> _quotes = [
    "Believe you can and you're halfway there.",
    "The secret of getting ahead is getting started.",
    "It always seems impossible until it's done.",
    "Don't watch the clock; do what it does. Keep going.",
    "Success is the sum of small efforts, repeated day in and day out.",
    "Your future is created by what you do today, not tomorrow.",
    "Every expert was once a beginner.",
    "Doubt kills more dreams than failure ever will.",
    "Push yourself, because no one else is going to do it for you.",
    "Great things never come from comfort zones.",
    "Dream it. Wish it. Do it.",
    "Stay positive, work hard, make it happen.",
    "Focus on your goal. Don't look in any direction but ahead.",
    "You don't have to be great to start, but you have to start to be great.",
    "The expert in anything was once a beginner."
  ];

  static final _random = Random();

  static String getRandomQuote() {
    return _quotes[_random.nextInt(_quotes.length)];
  }
}
