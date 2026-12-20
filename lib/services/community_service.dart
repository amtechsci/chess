import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/community_model.dart';
import 'auth_service.dart';

class CommunityService extends ChangeNotifier {
  static final CommunityService _instance = CommunityService._internal();
  factory CommunityService() => _instance;

  CommunityService._internal() {
    _loadUserClub();
    fetchClubsFromApi();
  }

  static const String _clubPrefKey = 'chess_user_joined_club_id';
  String? _joinedClubId;
  final Random _random = Random();
  List<ChessClub> _fetchedClubs = [];

  String? get joinedClubId => _joinedClubId;

  int get onlinePlayersCount => 2450 + (_random.nextInt(31) - 15);
  int get gamesPlayedToday => 18420 + (_random.nextInt(50));
  int get puzzlesSolvedToday => 9850 + (_random.nextInt(25));

  Future<void> _loadUserClub() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _joinedClubId = prefs.getString(_clubPrefKey);
    } catch (e) {
      debugPrint('[CommunityService] Error loading joined club: $e');
    }
    notifyListeners();
  }

  Future<void> _saveUserClub() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_joinedClubId == null) {
        await prefs.remove(_clubPrefKey);
      } else {
        await prefs.setString(_clubPrefKey, _joinedClubId!);
      }
    } catch (e) {
      debugPrint('[CommunityService] Error saving joined club: $e');
    }
  }

  List<LeaderboardPlayer> get globalLeaderboard => const [
        LeaderboardPlayer(
          rank: 1,
          id: 'p_magnus',
          name: 'Magnus_V',
          avatar: '👑',
          rating: 2840,
          wins: 412,
          club: 'Elite GMs',
          countryFlag: '🇳🇴',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 2,
          id: 'p_hikaru',
          name: 'Hikaru_N',
          avatar: '⚡',
          rating: 2795,
          wins: 388,
          club: 'Speed Kings',
          countryFlag: '🇺🇸',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 3,
          id: 'p_gukesh',
          name: 'Gukesh_D',
          avatar: '🦁',
          rating: 2760,
          wins: 350,
          club: 'Royal Knights',
          countryFlag: '🇮🇳',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 4,
          id: 'p_arjun',
          name: 'Arjun_E',
          avatar: '♚',
          rating: 2745,
          wins: 330,
          club: 'Royal Knights',
          countryFlag: '🇮🇳',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 5,
          id: 'p_fabi',
          name: 'Fabiano_C',
          avatar: '♝',
          rating: 2738,
          wins: 320,
          club: 'Checkmate Syndicate',
          countryFlag: '🇺🇸',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 6,
          id: 'p_alireza',
          name: 'Alireza_F',
          avatar: '♞',
          rating: 2725,
          wins: 310,
          club: 'Paris Chess',
          countryFlag: '🇫🇷',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 7,
          id: 'p_nodirbek',
          name: 'Nodirbek_A',
          avatar: '🦅',
          rating: 2715,
          wins: 295,
          club: 'Tashkent Rooks',
          countryFlag: '🇺🇿',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 8,
          id: 'p_pragg',
          name: 'Praggnanandhaa',
          avatar: '⚡',
          rating: 2710,
          wins: 290,
          club: 'Royal Knights',
          countryFlag: '🇮🇳',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 9,
          id: 'p_ding',
          name: 'Ding_L',
          avatar: '🐉',
          rating: 2705,
          wins: 285,
          club: 'Dragon Dynasty',
          countryFlag: '🇨🇳',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 10,
          id: 'p_ian',
          name: 'Ian_N',
          avatar: '🐺',
          rating: 2700,
          wins: 280,
          club: 'Pawn Stormers',
          countryFlag: '🇷🇺',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 11,
          id: 'p_vincent',
          name: 'Vincent_K',
          avatar: '♟',
          rating: 2692,
          wins: 274,
          club: 'Berlin Knights',
          countryFlag: '🇩🇪',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 12,
          id: 'p_anish',
          name: 'Anish_G',
          avatar: '♜',
          rating: 2685,
          wins: 268,
          club: 'Dutch Tacticians',
          countryFlag: '🇳🇱',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 13,
          id: 'p_wesley',
          name: 'Wesley_S',
          avatar: '♚',
          rating: 2680,
          wins: 260,
          club: 'Checkmate Syndicate',
          countryFlag: '🇺🇸',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 14,
          id: 'p_mvl',
          name: 'Maxime_VL',
          avatar: '⚡',
          rating: 2675,
          wins: 255,
          club: 'Paris Chess',
          countryFlag: '🇫🇷',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 15,
          id: 'p_vidit',
          name: 'Vidit_G',
          avatar: '🦁',
          rating: 2668,
          wins: 248,
          club: 'Royal Knights',
          countryFlag: '🇮🇳',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 16,
          id: 'p_richard',
          name: 'Richard_R',
          avatar: '🐉',
          rating: 2660,
          wins: 242,
          club: 'Budapest Blades',
          countryFlag: '🇷🇴',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 17,
          id: 'p_levon',
          name: 'Levon_A',
          avatar: '👑',
          rating: 2655,
          wins: 238,
          club: 'Speed Kings',
          countryFlag: '🇺🇸',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 18,
          id: 'p_duda',
          name: 'Jan_Krzysztof_D',
          avatar: '♞',
          rating: 2648,
          wins: 230,
          club: 'Warsaw Vanguard',
          countryFlag: '🇵🇱',
          isOnline: false,
        ),
        LeaderboardPlayer(
          rank: 19,
          id: 'p_dubov',
          name: 'Daniil_D',
          avatar: '⚡',
          rating: 2642,
          wins: 225,
          club: 'Pawn Stormers',
          countryFlag: '🇷🇺',
          isOnline: true,
        ),
        LeaderboardPlayer(
          rank: 20,
          id: 'p_nihal',
          name: 'Nihal_S',
          avatar: '♚',
          rating: 2638,
          wins: 220,
          club: 'Royal Knights',
          countryFlag: '🇮🇳',
          isOnline: true,
        ),
      ];

  List<ChessClub> get clubs {
    if (_fetchedClubs.isNotEmpty) {
      return _fetchedClubs.map((c) => c.copyWith(isJoined: c.id == _joinedClubId)).toList();
    }
    return [
      ChessClub(
        id: 'club_royal_knights',
        name: 'Royal Knights',
        description: 'Official Grandmasters training club. Daily blitz battles!',
        badge: '🦁',
        membersCount: 48,
        maxMembers: 50,
        minRating: 1200,
        trophies: 38200,
        isJoined: _joinedClubId == 'club_royal_knights',
      ),
      ChessClub(
        id: 'club_elite_gms',
        name: 'Elite GMs',
        description: 'Top-tier competitive chess. 2000+ ELO required.',
        badge: '👑',
        membersCount: 49,
        maxMembers: 50,
        minRating: 2000,
        trophies: 54100,
        isJoined: _joinedClubId == 'club_elite_gms',
      ),
      ChessClub(
        id: 'club_speed_kings',
        name: 'Speed Kings',
        description: 'Bullet and blitz enthusiasts. Fast clocks only ⚡',
        badge: '⚡',
        membersCount: 45,
        maxMembers: 50,
        minRating: 1400,
        trophies: 41300,
        isJoined: _joinedClubId == 'club_speed_kings',
      ),
      ChessClub(
        id: 'club_pawn_stormers',
        name: 'Pawn Stormers',
        description: 'Aggressive tactical attackers. Everyone welcome!',
        badge: '⚔️',
        membersCount: 36,
        maxMembers: 50,
        minRating: 800,
        trophies: 29800,
        isJoined: _joinedClubId == 'club_pawn_stormers',
      ),
      ChessClub(
        id: 'club_checkmate_syndicate',
        name: 'Checkmate Syndicate',
        description: 'Endgame masters and positional theorists.',
        badge: '🛡️',
        membersCount: 50,
        maxMembers: 50,
        minRating: 1600,
        trophies: 46700,
        isJoined: _joinedClubId == 'club_checkmate_syndicate',
      ),
    ];
  }

  Future<void> fetchClubsFromApi() async {
    try {
      final res = await http
          .get(Uri.parse('https://chess.qrbx.tech/api/community/clubs'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['clubs'] is List) {
          _fetchedClubs = (data['clubs'] as List).map((c) {
            return ChessClub(
              id: c['id'] ?? 'club_${DateTime.now().millisecondsSinceEpoch}',
              name: c['name'] ?? 'Club',
              description: c['description'] ?? '',
              badge: c['badge'] ?? '🛡️',
              membersCount: (c['memberCount'] as num?)?.toInt() ?? 1,
              maxMembers: 50,
              minRating: (c['requiredElo'] as num?)?.toInt() ?? 1200,
              trophies: (c['trophies'] as num?)?.toInt() ?? 1200,
              isJoined: c['id'] == _joinedClubId,
            );
          }).toList();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<bool> joinClub(String clubId) async {
    ChessClub? club;
    for (final candidate in clubs) {
      if (candidate.id == clubId) club = candidate;
    }
    final auth = AuthService();
    if (club != null && auth.currentUser.rating < club.minRating) return false;

    if (auth.authToken != null) {
      try {
        final res = await http.post(
          Uri.parse('https://chess.qrbx.tech/api/community/clubs/join'),
          headers: auth.authHeaders,
          body: jsonEncode({'clubId': clubId}),
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data is Map && data['user'] is Map) {
            await auth.replaceFromServer(Map<String, dynamic>.from(data['user'] as Map));
          }
          _joinedClubId = clubId;
          await _saveUserClub();
          notifyListeners();
          return true;
        }
        if (res.statusCode == 400 || res.statusCode == 403) return false;
      } catch (_) {}
    }

    _joinedClubId = clubId;
    await _saveUserClub();
    await auth.updateClub(clubId);
    notifyListeners();
    return true;
  }

  Future<void> leaveClub() async {
    _joinedClubId = null;
    await _saveUserClub();
    AuthService().updateClub(null);
    notifyListeners();
  }

  Future<bool> createClub({
    required String name,
    required String description,
    required String badge,
    required int minRating,
  }) async {
    final auth = AuthService();
    if (auth.currentUser.coins < 500) return false;

    if (auth.authToken != null) {
      try {
        final res = await http.post(
          Uri.parse('https://chess.qrbx.tech/api/community/clubs'),
          headers: auth.authHeaders,
          body: jsonEncode({
            'name': name,
            'badge': badge,
            'description': description,
            'requiredElo': minRating,
            'isPublic': true,
          }),
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data is Map && data['success'] == true) {
            final serverDeducted = data['user'] is Map;
            if (serverDeducted) {
              await auth.replaceFromServer(Map<String, dynamic>.from(data['user'] as Map));
            }
            final club = data['club'];
            if (club is Map && club['id'] is String) {
              _joinedClubId = club['id'] as String;
              await _saveUserClub();
            }
            if (!serverDeducted) {
              await auth.spendCoins(500);
              await auth.updateClub(_joinedClubId);
            }
            notifyListeners();
            fetchClubsFromApi();
            return true;
          }
        }
        if (res.statusCode == 400 || res.statusCode == 401) return false;
      } catch (_) {}
    }

    await auth.spendCoins(500);
    final newId = 'club_${DateTime.now().millisecondsSinceEpoch}';
    _joinedClubId = newId;
    await _saveUserClub();
    await auth.updateClub(newId);
    notifyListeners();
    return true;
  }
}
