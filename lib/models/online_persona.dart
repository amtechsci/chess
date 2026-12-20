import 'dart:math';
import '../bot/chess_bot.dart';

class OnlinePersona {
  final String name;
  final String country;
  final String flag;
  final int rating;
  final BotDifficulty difficulty;

  const OnlinePersona({
    required this.name,
    required this.country,
    required this.flag,
    required this.rating,
    required this.difficulty,
  });

  static const List<Map<String, String>> _personaPool = [
    {'name': 'Alexander Scott', 'country': 'United Kingdom', 'flag': '🇬🇧'},
    {'name': 'Elena Rostova', 'country': 'Czechia', 'flag': '🇨🇿'},
    {'name': 'Marcus Chen', 'country': 'Singapore', 'flag': '🇸🇬'},
    {'name': 'Sophia Miller', 'country': 'Germany', 'flag': '🇩🇪'},
    {'name': 'Liam O\'Connor', 'country': 'Ireland', 'flag': '🇮🇪'},
    {'name': 'Dev Patel', 'country': 'India', 'flag': '🇮🇳'},
    {'name': 'Lucas Müller', 'country': 'Austria', 'flag': '🇦🇹'},
    {'name': 'Chloe Bennett', 'country': 'Australia', 'flag': '🇦🇺'},
    {'name': 'Mateo Silva', 'country': 'Brazil', 'flag': '🇧🇷'},
    {'name': 'Aria Takahashi', 'country': 'Japan', 'flag': '🇯🇵'},
    {'name': 'Hannah Schmidt', 'country': 'Germany', 'flag': '🇩🇪'},
    {'name': 'Vikram Malhotra', 'country': 'India', 'flag': '🇮🇳'},
    {'name': 'Carlos Mendez', 'country': 'Spain', 'flag': '🇪🇸'},
    {'name': 'Emily Watson', 'country': 'Canada', 'flag': '🇨🇦'},
    {'name': 'David Kim', 'country': 'South Korea', 'flag': '🇰🇷'},
    {'name': 'Isabella Rossi', 'country': 'Italy', 'flag': '🇮🇹'},
    {'name': 'Noah Al-Mansoor', 'country': 'UAE', 'flag': '🇦🇪'},
    {'name': 'Camila Fernandez', 'country': 'Argentina', 'flag': '🇦🇷'},
    {'name': 'Julian Dubois', 'country': 'France', 'flag': '🇫🇷'},
    {'name': 'Freja Lindqvist', 'country': 'Sweden', 'flag': '🇸🇪'},
  ];

  /// Generates a realistic human opponent with rating slightly lower than the player
  static OnlinePersona generateForPlayerRating(int playerRating) {
    final rand = Random();
    final p = _personaPool[rand.nextInt(_personaPool.length)];

    // Target rating 30 to 75 points lower than player rating, minimum 450
    final ratingDiff = 30 + rand.nextInt(45);
    final opponentRating = (playerRating - ratingDiff).clamp(450, 3200);

    // Difficulty level calibrated slightly lower than player rating
    final BotDifficulty diff;
    if (playerRating < 1050) {
      diff = BotDifficulty.easy;
    } else if (playerRating < 1550) {
      diff = BotDifficulty.easy; // slightly lower than mid-tier players
    } else {
      diff = BotDifficulty.medium; // slightly lower than master players (~1300 vs 1500+)
    }

    return OnlinePersona(
      name: p['name']!,
      country: p['country']!,
      flag: p['flag']!,
      rating: opponentRating,
      difficulty: diff,
    );
  }

  String get displayNameWithRating => '$flag $name ($rating)';
}
