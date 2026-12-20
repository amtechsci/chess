import 'dart:convert';

class UserProfile {
  final String id;
  String name;
  String phoneNumber;
  String avatar;
  int rating;
  int coins;
  int gems;
  int xp;
  int wins;
  int losses;
  int draws;
  int currentStreak;
  int bestStreak;
  int puzzlesSolved;
  String lastDailyBonusDate;
  List<String> unlockedThemes;
  String equippedThemeId;
  List<String> unlockedPieceSets;
  String equippedPieceSetId;
  List<int> eloHistory;
  bool isGuest;
  String? clubId;

  UserProfile({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.avatar = '♚',
    this.rating = 1200,
    this.coins = 600, // Starting welcome bonus
    this.gems = 50,  // Starting welcome gems
    this.xp = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.puzzlesSolved = 0,
    this.lastDailyBonusDate = '',
    List<String>? unlockedThemes,
    this.equippedThemeId = 'emerald_green',
    List<String>? unlockedPieceSets,
    this.equippedPieceSetId = 'classic_staunton',
    List<int>? eloHistory,
    this.isGuest = true,
    this.clubId,
  })  : unlockedThemes = unlockedThemes ?? ['emerald_green'],
        unlockedPieceSets = unlockedPieceSets ?? ['classic_staunton'],
        eloHistory = eloHistory ?? [1150, 1170, 1160, 1185, 1200];

  int get totalGames => wins + losses + draws;

  double get winRate => totalGames == 0 ? 0.0 : ((wins / totalGames) * 100);

  // Each level requires 150 XP
  int get level => 1 + (xp / 150).floor();

  int get currentLevelXp => xp % 150;

  int get xpForNextLevel => 150;

  double get levelProgress => (currentLevelXp / xpForNextLevel).clamp(0.0, 1.0);

  String get rankTitle {
    final lvl = level;
    if (lvl < 5) return 'Pawn Striker';
    if (lvl < 10) return 'Knight Raider';
    if (lvl < 15) return 'Bishop Tactician';
    if (lvl < 20) return 'Rook Defender';
    if (lvl < 30) return 'Queen Strategist';
    if (lvl < 50) return "King's Vanguard";
    return 'Grandmaster';
  }

  bool isThemeUnlocked(String themeId) {
    if (themeId == 'emerald_green') return true;
    return unlockedThemes.contains(themeId);
  }

  bool buyTheme(String themeId, int price) {
    if (isThemeUnlocked(themeId)) {
      equippedThemeId = themeId;
      return true;
    }
    if (coins >= price) {
      coins -= price;
      unlockedThemes.add(themeId);
      equippedThemeId = themeId;
      return true;
    }
    return false;
  }

  void equipTheme(String themeId) {
    if (isThemeUnlocked(themeId)) {
      equippedThemeId = themeId;
    }
  }

  bool isPieceSetUnlocked(String pieceSetId) {
    if (pieceSetId == 'classic_staunton') return true;
    return unlockedPieceSets.contains(pieceSetId);
  }

  bool buyPieceSet(String pieceSetId, int price) {
    if (isPieceSetUnlocked(pieceSetId)) {
      equippedPieceSetId = pieceSetId;
      return true;
    }
    if (coins >= price) {
      coins -= price;
      unlockedPieceSets.add(pieceSetId);
      equippedPieceSetId = pieceSetId;
      return true;
    }
    return false;
  }

  void equipPieceSet(String pieceSetId) {
    if (isPieceSetUnlocked(pieceSetId)) {
      equippedPieceSetId = pieceSetId;
    }
  }

  void addCoins(int amount) {
    coins += amount;
  }

  void addGems(int amount) {
    gems += amount;
  }

  bool spendCoins(int amount) {
    if (coins >= amount) {
      coins -= amount;
      return true;
    }
    return false;
  }

  bool spendGems(int amount) {
    if (gems >= amount) {
      gems -= amount;
      return true;
    }
    return false;
  }

  void recordMatch({required bool isWin, required bool isDraw, int ratingChange = 15}) {
    if (isWin) {
      wins++;
      coins += 100;
      xp += 80;
      rating += ratingChange;
      currentStreak++;
      if (currentStreak > bestStreak) bestStreak = currentStreak;
    } else if (isDraw) {
      draws++;
      coins += 30;
      xp += 30;
      currentStreak = 0;
    } else {
      losses++;
      coins += 10;
      xp += 15;
      rating = (rating - ratingChange).clamp(400, 3000);
      currentStreak = 0;
    }
    eloHistory.add(rating);
    if (eloHistory.length > 15) {
      eloHistory.removeAt(0);
    }
  }

  void awardPuzzle({int coinsReward = 150, int xpReward = 50}) {
    coins += coinsReward;
    xp += xpReward;
    puzzlesSolved++;
  }

  void awardDailyBonus({int coinsReward = 200, int xpReward = 30}) {
    coins += coinsReward;
    xp += xpReward;
    lastDailyBonusDate = DateTime.now().toIso8601String().substring(0, 10);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phoneNumber': phoneNumber,
      'avatar': avatar,
      'rating': rating,
      'coins': coins,
      'gems': gems,
      'xp': xp,
      'wins': wins,
      'losses': losses,
      'draws': draws,
      'currentStreak': currentStreak,
      'bestStreak': bestStreak,
      'puzzlesSolved': puzzlesSolved,
      'lastDailyBonusDate': lastDailyBonusDate,
      'unlockedThemes': unlockedThemes,
      'equippedThemeId': equippedThemeId,
      'unlockedPieceSets': unlockedPieceSets,
      'equippedPieceSetId': equippedPieceSetId,
      'eloHistory': eloHistory,
      'isGuest': isGuest,
      'clubId': clubId,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
      name: map['name'] ?? 'Player',
      phoneNumber: map['phoneNumber'] ?? '',
      avatar: map['avatar'] ?? '♚',
      rating: map['rating'] ?? 1200,
      coins: map['coins'] ?? 600,
      gems: map['gems'] ?? 50,
      xp: map['xp'] ?? 0,
      wins: map['wins'] ?? 0,
      losses: map['losses'] ?? 0,
      draws: map['draws'] ?? 0,
      currentStreak: map['currentStreak'] ?? 0,
      bestStreak: map['bestStreak'] ?? 0,
      puzzlesSolved: map['puzzlesSolved'] ?? 0,
      lastDailyBonusDate: map['lastDailyBonusDate'] ?? '',
      unlockedThemes: (map['unlockedThemes'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? ['emerald_green'],
      equippedThemeId: map['equippedThemeId'] ?? 'emerald_green',
      unlockedPieceSets: (map['unlockedPieceSets'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? ['classic_staunton'],
      equippedPieceSetId: map['equippedPieceSetId'] ?? 'classic_staunton',
      eloHistory: (map['eloHistory'] as List<dynamic>?)?.map((e) => (e as num).toInt()).toList() ?? [1150, 1170, 1160, 1185, 1200],
      isGuest: map['isGuest'] ?? (map['phoneNumber'] == null || (map['phoneNumber'] as String).isEmpty),
      clubId: map['clubId'],
    );
  }

  String toJson() => jsonEncode(toMap());

  factory UserProfile.fromJson(String source) => UserProfile.fromMap(jsonDecode(source));
}
