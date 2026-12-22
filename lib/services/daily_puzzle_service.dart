import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../puzzles/chess_puzzle.dart';
import 'auth_service.dart';

/// A player's daily puzzle record, kept on the device.
class DailyPuzzleProgress {
  /// Date (yyyy-MM-dd) the daily reward was last paid out.
  final String lastRewardDate;

  /// Date the daily puzzle was last solved, with or without help.
  final String lastSolvedDate;

  /// Date the player last looked at the solution before solving.
  final String lastRevealedDate;

  /// Days in a row with the daily puzzle solved.
  final int streak;
  final int bestStreak;

  const DailyPuzzleProgress({
    this.lastRewardDate = '',
    this.lastSolvedDate = '',
    this.lastRevealedDate = '',
    this.streak = 0,
    this.bestStreak = 0,
  });

  bool rewardClaimedOn(DateTime day) => lastRewardDate == DailyPuzzles.dateKey(day);
  bool solvedOn(DateTime day) => lastSolvedDate == DailyPuzzles.dateKey(day);
  bool revealedOn(DateTime day) => lastRevealedDate == DailyPuzzles.dateKey(day);

  /// The streak as it stands on [day]: it lapses if yesterday was missed.
  int streakOn(DateTime day) {
    final today = DailyPuzzles.dateKey(day);
    final yesterday = DailyPuzzles.dateKey(DateTime(day.year, day.month, day.day - 1));
    if (lastSolvedDate == today || lastSolvedDate == yesterday) return streak;
    return 0;
  }

  DailyPuzzleProgress copyWith({
    String? lastRewardDate,
    String? lastSolvedDate,
    String? lastRevealedDate,
    int? streak,
    int? bestStreak,
  }) {
    return DailyPuzzleProgress(
      lastRewardDate: lastRewardDate ?? this.lastRewardDate,
      lastSolvedDate: lastSolvedDate ?? this.lastSolvedDate,
      lastRevealedDate: lastRevealedDate ?? this.lastRevealedDate,
      streak: streak ?? this.streak,
      bestStreak: bestStreak ?? this.bestStreak,
    );
  }

  Map<String, dynamic> toMap() => {
        'lastRewardDate': lastRewardDate,
        'lastSolvedDate': lastSolvedDate,
        'lastRevealedDate': lastRevealedDate,
        'streak': streak,
        'bestStreak': bestStreak,
      };

  factory DailyPuzzleProgress.fromMap(Map<String, dynamic> map) {
    int asInt(dynamic v) => v is num ? v.toInt() : 0;
    return DailyPuzzleProgress(
      lastRewardDate: map['lastRewardDate'] as String? ?? '',
      lastSolvedDate: map['lastSolvedDate'] as String? ?? '',
      lastRevealedDate: map['lastRevealedDate'] as String? ?? '',
      streak: asInt(map['streak']),
      bestStreak: asInt(map['bestStreak']),
    );
  }
}

/// What solving the daily puzzle paid out.
class DailyPuzzleReward {
  final int coins;
  final int xp;
  final int streak;

  const DailyPuzzleReward({required this.coins, required this.xp, required this.streak});

  bool get isPaid => coins > 0 || xp > 0;
}

/// Tracks the daily puzzle per player and pays its reward once per day.
class DailyPuzzleService extends ChangeNotifier {
  static final DailyPuzzleService _instance = DailyPuzzleService._internal();
  factory DailyPuzzleService() => _instance;
  DailyPuzzleService._internal();

  static const int rewardCoins = 150;
  static const int rewardXp = 50;
  static const String _prefPrefix = 'chess_daily_puzzle_';

  /// Lets tests fix "today".
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  final Map<String, DailyPuzzleProgress> _cache = {};

  DateTime get today => clock();

  String get _userId => AuthService().currentUser.id;

  DailyPuzzleProgress get progress => _cache[_userId] ?? const DailyPuzzleProgress();

  ChessPuzzle get todaysPuzzle => DailyPuzzles.forDate(today);

  int get todaysNumber => DailyPuzzles.dayNumber(today);

  bool get rewardClaimedToday => progress.rewardClaimedOn(today);

  bool get solvedToday => progress.solvedOn(today);

  /// Loads the current player's record once. Safe to call from build().
  void ensureLoaded() {
    if (!_cache.containsKey(_userId)) load();
  }

  /// Reads the stored record for the current player.
  Future<DailyPuzzleProgress> load() async {
    final id = _userId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefPrefix$id');
      _cache[id] = raw == null || raw.isEmpty
          ? const DailyPuzzleProgress()
          : DailyPuzzleProgress.fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('[DailyPuzzleService] Error loading progress: $e');
      _cache[id] ??= const DailyPuzzleProgress();
    }
    notifyListeners();
    return _cache[id]!;
  }

  Future<void> _save(DailyPuzzleProgress value) async {
    final id = _userId;
    _cache[id] = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefPrefix$id', jsonEncode(value.toMap()));
    } catch (e) {
      debugPrint('[DailyPuzzleService] Error saving progress: $e');
    }
  }

  /// Notes that the player looked at today's solution. After this, solving
  /// today's puzzle no longer pays the reward.
  Future<void> markSolutionRevealed() async {
    await load();
    if (progress.revealedOn(today) || progress.rewardClaimedOn(today)) return;
    await _save(progress.copyWith(lastRevealedDate: DailyPuzzles.dateKey(today)));
  }

  /// Records that today's puzzle was solved and pays the reward if it is
  /// still due. Safe to call again: the reward is paid at most once a day.
  Future<DailyPuzzleReward> recordSolved() {
    // Calls that overlap share one write, so a double tap cannot pay twice.
    return _pending ??= _recordSolved().whenComplete(() => _pending = null);
  }

  Future<DailyPuzzleReward>? _pending;

  Future<DailyPuzzleReward> _recordSolved() async {
    await load();
    final now = today;
    final key = DailyPuzzles.dateKey(now);
    final current = progress;

    var streak = current.streak;
    if (!current.solvedOn(now)) {
      streak = current.streakOn(now) + 1;
    }
    final best = streak > current.bestStreak ? streak : current.bestStreak;

    final payReward = !current.rewardClaimedOn(now) && !current.revealedOn(now);
    await _save(current.copyWith(
      lastSolvedDate: key,
      lastRewardDate: payReward ? key : null,
      streak: streak,
      bestStreak: best,
    ));

    if (!payReward) {
      return DailyPuzzleReward(coins: 0, xp: 0, streak: streak);
    }
    // With a server account the server pays this, once a day.
    final paid = await AuthService().awardPuzzle(coinsReward: rewardCoins, xpReward: rewardXp);
    if (!paid) return DailyPuzzleReward(coins: 0, xp: 0, streak: streak);
    return DailyPuzzleReward(coins: rewardCoins, xp: rewardXp, streak: streak);
  }

  @visibleForTesting
  void resetForTest() {
    _cache.clear();
    _pending = null;
    clock = DateTime.now;
  }
}
