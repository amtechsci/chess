import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

const String kApiBaseUrl = 'https://chess.qrbx.tech/api';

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
  String _currentDemoOtp = '1234';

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
  String get currentDemoOtp => _currentDemoOtp;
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
    _currentUser = UserProfile.fromMap(map);
    _hasStoredProfile = true;
    await _saveUser();
    notifyListeners();
  }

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

  String sendDemoOtp(String phoneNumber) {
    _currentDemoOtp = '1234';
    notifyListeners();
    return _currentDemoOtp;
  }

  /// Verifies demo OTP '1234' and creates/fetches user in MongoDB.
  Future<bool> verifyDemoOtp({
    required String phoneNumber,
    required String otp,
    String? name,
    String? avatar,
  }) async {
    final cleanPhone = phoneNumber.trim();
    final cleanOtp = otp.trim();

    if (cleanOtp != _currentDemoOtp && cleanOtp != '1234') {
      return false;
    }

    final displayName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (_currentUser?.name ?? generateRandomName());
    final displayAvatar = avatar ?? _currentUser?.avatar ?? '♚';

    try {
      final res = await http.post(
        Uri.parse('$kApiBaseUrl/auth/login'),
        headers: authHeaders,
        body: jsonEncode({
          'phoneNumber': cleanPhone,
          'otp': cleanOtp,
          'name': displayName,
          'avatar': displayAvatar,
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
          return true;
        }
      }
    } catch (e) {
      debugPrint('[AuthService] Server login error: $e');
    }

    // Fallback if offline
    _authToken = null;
    _currentUser = UserProfile(
      id: 'phone_${cleanPhone.replaceAll(RegExp(r'\D'), '')}',
      name: displayName,
      phoneNumber: cleanPhone,
      avatar: displayAvatar,
      rating: _currentUser?.rating ?? 1200,
      coins: _currentUser?.coins ?? 600,
      gems: _currentUser?.gems ?? 50,
      xp: _currentUser?.xp ?? 0,
      wins: _currentUser?.wins ?? 0,
      losses: _currentUser?.losses ?? 0,
      draws: _currentUser?.draws ?? 0,
      unlockedThemes: _currentUser?.unlockedThemes ?? ['emerald_green'],
      equippedThemeId: _currentUser?.equippedThemeId ?? 'emerald_green',
      unlockedPieceSets: _currentUser?.unlockedPieceSets ?? ['classic_staunton'],
      equippedPieceSetId: _currentUser?.equippedPieceSetId ?? 'classic_staunton',
      eloHistory: _currentUser?.eloHistory ?? [1150, 1170, 1160, 1185, 1200],
      isGuest: false,
    );

    _hasStoredProfile = true;
    await _saveUser();
    notifyListeners();
    return true;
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

  Future<bool> buyTheme(String themeId, int price) async {
    if (_currentUser == null) return false;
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
  }

  Future<bool> buyPieceSet(String pieceSetId, int price) async {
    if (_currentUser == null) return false;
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

  Future<void> awardPuzzle({int coinsReward = 150, int xpReward = 50}) async {
    if (_currentUser == null) return;
    _currentUser!.awardPuzzle(coinsReward: coinsReward, xpReward: xpReward);
    await _saveUser();
    notifyListeners();
  }

  Future<bool> canClaimDailyBonus() async {
    if (_currentUser == null) return false;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return _currentUser!.lastDailyBonusDate != today;
  }

  Future<void> claimDailyBonus({int coinsReward = 200, int xpReward = 30}) async {
    if (_currentUser == null) return;
    _currentUser!.awardDailyBonus(coinsReward: coinsReward, xpReward: xpReward);
    await _saveUser();
    notifyListeners();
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
