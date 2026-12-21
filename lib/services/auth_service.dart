import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

const String kApiBaseUrl = 'https://chess.qrbx.tech/api';

/// What happened when the player tapped the Play tab chest.
class ChestClaimResult {
  final bool claimed;
  final int coins;
  final int gems;
  final DateTime? nextChestAt;
  final String? error;

  const ChestClaimResult({
    required this.claimed,
    this.coins = 0,
    this.gems = 0,
    this.nextChestAt,
    this.error,
  });
}

/// What the server said when the player asked for a phone sign-in code.
class OtpRequestResult {
  final bool sent;
  final String? error;

  /// Only set by a local test server (OTP_DEV_MODE). A real server texts it.
  final String? devCode;

  const OtpRequestResult({required this.sent, this.error, this.devCode});
}

/// What the server said about a purchase or a reward.
class WalletResult {
  final bool ok;

  /// Server error code, such as not_enough_coins or already_claimed.
  final String? code;
  final String? message;

  const WalletResult({required this.ok, this.code, this.message});

  static const offline = WalletResult(
    ok: false,
    code: 'offline',
    message: 'Could not reach the server. Try again.',
  );
}

/// Today's date as yyyy-MM-dd in UTC, the day the server counts in.
String utcDayKey([DateTime? now]) => (now ?? DateTime.now()).toUtc().toIso8601String().substring(0, 10);

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    _loadUser();
  }

  static const String _userPrefKey = 'chess_active_user_profile';
  static const String _tokenPrefKey = 'chess_auth_token';
  UserProfile? _currentUser;
  String? _authToken;
  bool _isLoading = true;
  bool _hasStoredProfile = false;
  http.Client? _httpClient;

  /// Lets tests stand in for the server.
  @visibleForTesting
  void debugUseHttpClient(http.Client? client) => _httpClient = client;

  /// Lets tests sign in without the server.
  @visibleForTesting
  void debugSetAuthToken(String? token) => _authToken = token;

  Future<http.Response> _post(String path, Map<String, dynamic> body) {
    final uri = Uri.parse('$kApiBaseUrl$path');
    final encoded = jsonEncode(body);
    final client = _httpClient;
    if (client != null) return client.post(uri, headers: authHeaders, body: encoded);
    return http.post(uri, headers: authHeaders, body: encoded);
  }

  static final List<String> _titles = [
    'Grandmaster', 'Royal', 'Blitz', 'Shadow', 'Iron', 'Mystic',
    'Thunder', 'Golden', 'Crimson', 'Titan', 'Storm', 'Valkyrie',
    'Apex', 'Silent', 'Frozen', 'Dragon', 'Cyber', 'Noble'
  ];
  static final List<String> _nouns = [
    'Knight', 'King', 'Queen', 'Bishop', 'Rook', 'Pawn',
    'Gambit', 'Tactician', 'Master', 'Champion', 'Crusher',
    'Warrior', 'Strategist', 'Striker', 'Hunter', 'Sniper'
  ];

  static String generateRandomName() {
    final rand = Random();
    final t = _titles[rand.nextInt(_titles.length)];
    final n = _nouns[rand.nextInt(_nouns.length)];
    final num = 100 + rand.nextInt(900);
    return '$t${n}_$num';
  }

  UserProfile get currentUser =>
      _currentUser ??
      UserProfile(
        id: 'guest_temp',
        name: 'Grandmaster',
        phoneNumber: '',
        avatar: '♚',
        rating: 1200,
        coins: 600,
        gems: 50,
        isGuest: true,
      );

  bool get hasProfileStored => _hasStoredProfile;
  bool get isLoggedIn => _currentUser != null && !_currentUser!.isGuest && _currentUser!.phoneNumber.isNotEmpty;
  bool get isLoading => _isLoading;
  String? get authToken => _authToken;

  Map<String, String> get authHeaders => {
        'Content-Type': 'application/json',
        if (_authToken != null && _authToken!.isNotEmpty) 'Authorization': 'Bearer $_authToken',
      };

  Future<void> _loadUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _authToken = prefs.getString(_tokenPrefKey);
      final userJson = prefs.getString(_userPrefKey);
      if (userJson != null && userJson.isNotEmpty) {
        _currentUser = UserProfile.fromJson(userJson);
        _hasStoredProfile = true;
      } else {
        _currentUser = null;
        _hasStoredProfile = false;
      }
    } catch (e) {
      debugPrint('[AuthService] Error loading user: $e');
      _hasStoredProfile = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveUser() async {
    if (_currentUser == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userPrefKey, _currentUser!.toJson());
      if (_authToken == null || _authToken!.isEmpty) {
        await prefs.remove(_tokenPrefKey);
      } else {
        await prefs.setString(_tokenPrefKey, _authToken!);
      }
    } catch (e) {
      debugPrint('[AuthService] Error saving user: $e');
    }
  }

  void _rememberToken(Map<String, dynamic> data) {
    final token = data['token'];
    if (token is String && token.isNotEmpty) _authToken = token;
  }

  Future<void> replaceFromServer(Map<String, dynamic> map) async {
    final previous = _currentUser;
    _currentUser = UserProfile.fromMap(map);
    if (previous != null && !map.containsKey('practiceRewardDay')) {
      _currentUser!.practiceRewardDay = previous.practiceRewardDay;
      _currentUser!.practiceRewardsToday = previous.practiceRewardsToday;
    }
    _hasStoredProfile = true;
    await _saveUser();
    notifyListeners();
  }

  bool get hasServerAccount => _authToken != null && _authToken!.isNotEmpty;

  /// Sends a purchase or reward to the server. Whatever happens, the profile
  /// the server sends back replaces this phone's copy, so coins and unlocks
  /// stay the same in both places.
  Future<WalletResult> _walletCall(String path, Map<String, dynamic> body) async {
    try {
      final res = await _post(path, body).timeout(const Duration(seconds: 6));
      final data = jsonDecode(res.body);
      if (data is Map && data['user'] is Map) {
        await replaceFromServer(Map<String, dynamic>.from(data['user'] as Map));
      }
      if (res.statusCode == 200 && data is Map && data['success'] == true) {
        return const WalletResult(ok: true);
      }
      return WalletResult(
        ok: false,
        code: data is Map && data['code'] is String ? data['code'] as String : null,
        message: data is Map && data['message'] is String ? data['message'] as String : null,
      );
    } catch (e) {
      debugPrint('[AuthService] Wallet call $path failed: $e');
      return WalletResult.offline;
    }
  }

  /// Buys a shop offer on the server. Only used with a server account.
  Future<WalletResult> buyShopOffer(String offerId) => _walletCall('/shop/buy', {'offerId': offerId});

  Future<void> applyAuthoritativeResult(Map<String, dynamic> event) async {
    final user = _currentUser;
    if (user == null) return;
    int asInt(dynamic value, int fallback) => value is num ? value.toInt() : fallback;
    user.rating = asInt(event['rating'], user.rating);
    user.coins = asInt(event['coins'], user.coins);
    user.gems = asInt(event['gems'], user.gems);
    user.xp = asInt(event['xp'], user.xp);
    user.wins = asInt(event['wins'], user.wins);
    user.losses = asInt(event['losses'], user.losses);
    user.draws = asInt(event['draws'], user.draws);
    user.currentStreak = asInt(event['currentStreak'], user.currentStreak);
    user.bestStreak = asInt(event['bestStreak'], user.bestStreak);
    if (event['eloHistory'] is List) {
      user.eloHistory = (event['eloHistory'] as List).whereType<num>().map((e) => e.toInt()).toList();
    }
    await _saveUser();
    notifyListeners();
  }

  /// Sets up a new Guest profile with 600 welcome coins and 50 gems.
  /// Persists in MongoDB via backend API and caches locally.
  Future<void> setupGuestProfile({
    required String nickname,
    required String avatar,
  }) async {
    final cleanNick = nickname.trim().isEmpty ? generateRandomName() : nickname.trim();
    final chosenAvatar = avatar.isEmpty ? '♚' : avatar;

    try {
      final res = await http.post(
        Uri.parse('$kApiBaseUrl/auth/guest'),
        headers: authHeaders,
        body: jsonEncode({
          'nickname': cleanNick,
          'avatar': chosenAvatar,
        }),
      ).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['user'] != null) {
          _rememberToken(data as Map<String, dynamic>);
          _currentUser = UserProfile.fromMap(data['user'] as Map<String, dynamic>);
          _hasStoredProfile = true;
          await _saveUser();
          notifyListeners();
          return;
        }
      }
    } catch (e) {
      debugPrint('[AuthService] Server guest creation error: $e');
    }

    // Fallback if offline
    _authToken = null;
    _currentUser = UserProfile(
      id: 'guest_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanNick,
      phoneNumber: '',
      avatar: chosenAvatar,
      rating: 1200,
      coins: 600, // 600 Welcome Coins
      gems: 50,   // 50 Welcome Gems
      isGuest: true,
      eloHistory: [1150, 1170, 1160, 1185, 1200],
    );
    _hasStoredProfile = true;
    await _saveUser();
    notifyListeners();
  }

  /// Asks the server to text a sign-in code to [phoneNumber].
  Future<OtpRequestResult> requestOtp(String phoneNumber) async {
    try {
      final res = await _post('/auth/otp/request', {'phoneNumber': phoneNumber.trim()})
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map && data['success'] == true) {
        final dev = data['devCode'];
        return OtpRequestResult(sent: true, devCode: dev is String ? dev : null);
      }
      final message = data is Map && data['message'] is String ? data['message'] as String : null;
      return OtpRequestResult(sent: false, error: message ?? 'Could not send the code. Try again.');
    } catch (e) {
      debugPrint('[AuthService] OTP request error: $e');
      return const OtpRequestResult(sent: false, error: 'Could not reach the server. Try again.');
    }
  }

  /// Checks the texted code with the server and signs in. The server is the
  /// only one that knows the code, so there is no offline sign-in.
  /// Returns null on success, or a message to show.
  Future<String?> verifyOtp({
    required String phoneNumber,
    required String otp,
    String? name,
    String? avatar,
  }) async {
    final cleanPhone = phoneNumber.trim();
    final cleanOtp = otp.trim();
    if (cleanOtp.isEmpty) return 'Enter the code we sent you.';

    final displayName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (_currentUser?.name ?? generateRandomName());
    final displayAvatar = avatar ?? _currentUser?.avatar ?? '♚';

    try {
      final res = await _post('/auth/login', {
        'phoneNumber': cleanPhone,
        'otp': cleanOtp,
        'name': displayName,
        'avatar': displayAvatar,
      }).timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data is Map<String, dynamic> && data['success'] == true && data['user'] is Map) {
        _rememberToken(data);
        _currentUser = UserProfile.fromMap(Map<String, dynamic>.from(data['user'] as Map));
        _hasStoredProfile = true;
        await _saveUser();
        notifyListeners();
        return null;
      }
      if (data is Map && data['message'] is String) return data['message'] as String;
      return 'Sign-in failed. Try again.';
    } catch (e) {
      debugPrint('[AuthService] Server login error: $e');
      return 'Could not reach the server. Try again.';
    }
  }

  Future<void> updateProfile({String? name, String? avatar}) async {
    if (_currentUser == null) return;
    if (name != null && name.trim().isNotEmpty) {
      _currentUser!.name = name.trim();
    }
    if (avatar != null) {
      _currentUser!.avatar = avatar;
    }
    await _saveUser();
    notifyListeners();

    // Sync to MongoDB in background
    try {
      http.post(
        Uri.parse('$kApiBaseUrl/user/profile'),
        headers: authHeaders,
        body: jsonEncode({
          'name': _currentUser!.name,
          'avatar': _currentUser!.avatar,
          'equippedThemeId': _currentUser!.equippedThemeId,
          'equippedPieceSetId': _currentUser!.equippedPieceSetId,
        }),
      ).ignore();
    } catch (_) {}
  }

  Future<void> recordMatch({
    required bool isWin,
    required bool isDraw,
    int ratingChange = 15,
    String? clientGameId,
    bool syncToServer = true,
  }) async {
    if (_currentUser == null) return;
    _currentUser!.recordMatch(isWin: isWin, isDraw: isDraw, ratingChange: ratingChange);
    await _saveUser();
    notifyListeners();

    if (!syncToServer) return;

    // Sync to MongoDB in background
    try {
      http.post(
        Uri.parse('$kApiBaseUrl/user/match-result'),
        headers: authHeaders,
        body: jsonEncode({
          'isWin': isWin,
          'isDraw': isDraw,
          'clientGameId': ?clientGameId,
        }),
      ).ignore();
    } catch (_) {}
  }

  /// Records a game against the bot. These games are unrated: they pay
  /// practice coins and XP (a few games a day) but never change rating, wins,
  /// losses or streaks, here or on the server.
  Future<PracticeReward> recordPracticeGame({
    required bool isWin,
    required bool isDraw,
    String? clientGameId,
  }) async {
    if (_currentUser == null) return PracticeReward.none;
    final reward = _currentUser!.recordPracticeGame(isWin: isWin, isDraw: isDraw);
    await _saveUser();
    notifyListeners();

    if (_authToken != null && _authToken!.isNotEmpty) {
      try {
        _post('/user/match-result', {
          'isWin': isWin,
          'isDraw': isDraw,
          'mode': 'vsBot',
          'clientGameId': ?clientGameId,
        }).ignore();
      } catch (_) {}
    }
    return reward;
  }

  /// Opens the Play tab chest. With a server account the server decides
  /// whether it is ready, so the timer cannot be skipped from the app.
  Future<ChestClaimResult> claimChest() async {
    final user = _currentUser;
    if (user == null) return const ChestClaimResult(claimed: false, error: 'No player profile');

    if (_authToken == null || _authToken!.isEmpty) {
      final ok = user.claimChestLocally();
      if (ok) {
        await _saveUser();
        notifyListeners();
        return ChestClaimResult(
          claimed: true,
          coins: UserProfile.chestCoins,
          gems: UserProfile.chestGems,
          nextChestAt: user.chestReadyAt(),
        );
      }
      return ChestClaimResult(claimed: false, nextChestAt: user.chestReadyAt());
    }

    try {
      final res = await _post('/user/chest/claim', {}).timeout(const Duration(seconds: 6));
      final data = jsonDecode(res.body);
      DateTime? next;
      if (data is Map && data['nextChestAt'] is num) {
        next = DateTime.fromMillisecondsSinceEpoch((data['nextChestAt'] as num).toInt());
      }
      if (res.statusCode == 200 && data is Map && data['success'] == true) {
        final reward = data['reward'] is Map ? data['reward'] as Map : const {};
        final coins = (reward['coins'] as num?)?.toInt() ?? 0;
        final gems = (reward['gems'] as num?)?.toInt() ?? 0;
        user.coins += coins;
        user.gems += gems;
        if (next != null) {
          user.lastChestClaimAt = next.subtract(UserProfile.chestCooldown).millisecondsSinceEpoch;
        } else {
          user.lastChestClaimAt = DateTime.now().millisecondsSinceEpoch;
        }
        await _saveUser();
        notifyListeners();
        return ChestClaimResult(claimed: true, coins: coins, gems: gems, nextChestAt: next);
      }
      if (res.statusCode == 429 && next != null) {
        user.lastChestClaimAt = next.subtract(UserProfile.chestCooldown).millisecondsSinceEpoch;
        await _saveUser();
        notifyListeners();
        return ChestClaimResult(claimed: false, nextChestAt: next);
      }
      return const ChestClaimResult(claimed: false, error: 'The chest could not be opened. Try again.');
    } catch (e) {
      debugPrint('[AuthService] Chest claim error: $e');
      return const ChestClaimResult(claimed: false, error: 'Could not reach the server. Try again.');
    }
  }

  Future<bool> buyTheme(String themeId, int price) async {
    if (_currentUser == null) return false;
    if (hasServerAccount) {
      return (await _walletCall('/user/themes/buy', {'themeId': themeId})).ok;
    }
    final success = _currentUser!.buyTheme(themeId, price);
    if (success) {
      await _saveUser();
      notifyListeners();
    }
    return success;
  }

  Future<void> equipTheme(String themeId) async {
    if (_currentUser == null) return;
    _currentUser!.equipTheme(themeId);
    await _saveUser();
    notifyListeners();
    if (hasServerAccount) {
      await _walletCall('/user/profile', {'equippedThemeId': _currentUser!.equippedThemeId});
    }
  }

  Future<bool> buyPieceSet(String pieceSetId, int price) async {
    if (_currentUser == null) return false;
    if (hasServerAccount) {
      return (await _walletCall('/user/piece-sets/buy', {'pieceSetId': pieceSetId})).ok;
    }
    final success = _currentUser!.buyPieceSet(pieceSetId, price);
    if (success) {
      await _saveUser();
      notifyListeners();
    }
    return success;
  }

  Future<void> equipPieceSet(String pieceSetId) async {
    if (_currentUser == null) return;
    _currentUser!.equipPieceSet(pieceSetId);
    await _saveUser();
    notifyListeners();
    if (hasServerAccount) {
      await _walletCall('/user/profile', {'equippedPieceSetId': _currentUser!.equippedPieceSetId});
    }
  }

  Future<void> addCoins(int amount) async {
    if (_currentUser == null) return;
    _currentUser!.addCoins(amount);
    await _saveUser();
    notifyListeners();
  }

  Future<void> addGems(int amount) async {
    if (_currentUser == null) return;
    _currentUser!.addGems(amount);
    await _saveUser();
    notifyListeners();
  }

  Future<bool> spendCoins(int amount) async {
    if (_currentUser == null) return false;
    final ok = _currentUser!.spendCoins(amount);
    if (ok) {
      await _saveUser();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> spendGems(int amount) async {
    if (_currentUser == null) return false;
    final ok = _currentUser!.spendGems(amount);
    if (ok) {
      await _saveUser();
      notifyListeners();
    }
    return ok;
  }

  Future<void> updateClub(String? clubId) async {
    if (_currentUser == null) return;
    _currentUser!.clubId = clubId;
    await _saveUser();
    notifyListeners();
  }

  /// Pays the daily puzzle reward. With a server account the server pays it,
  /// at most once a day. Returns whether it was paid.
  Future<bool> awardPuzzle({int coinsReward = 150, int xpReward = 50}) async {
    if (_currentUser == null) return false;
    if (hasServerAccount) {
      return (await _walletCall('/user/daily-puzzle/claim', {})).ok;
    }
    _currentUser!.awardPuzzle(coinsReward: coinsReward, xpReward: xpReward);
    await _saveUser();
    notifyListeners();
    return true;
  }

  Future<bool> canClaimDailyBonus() async {
    if (_currentUser == null) return false;
    return _currentUser!.lastDailyBonusDate != utcDayKey();
  }

  /// Pays the daily login bonus, once per UTC day. Returns whether it was paid.
  Future<WalletResult> claimDailyBonus({int coinsReward = 200, int xpReward = 30}) async {
    if (_currentUser == null) return const WalletResult(ok: false);
    if (hasServerAccount) return _walletCall('/user/daily-bonus/claim', {});
    _currentUser!.awardDailyBonus(coinsReward: coinsReward, xpReward: xpReward);
    await _saveUser();
    notifyListeners();
    return const WalletResult(ok: true);
  }

  /// Clears stored profile from local storage and gates app back to gateway.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userPrefKey);
    await prefs.remove(_tokenPrefKey);
    _authToken = null;
    _hasStoredProfile = false;
    _currentUser = null;
    notifyListeners();
  }
}
