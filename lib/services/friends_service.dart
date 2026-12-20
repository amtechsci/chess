import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/friend_model.dart';

class FriendsService extends ChangeNotifier {
  static final FriendsService _instance = FriendsService._internal();
  factory FriendsService() => _instance;
  FriendsService._internal() {
    _loadFriends();
  }

  static const String _storageKey = 'chess_friends_v1';
  List<Friend> _friends = [];

  List<Friend> get allFriends => List.unmodifiable(_friends);
  List<Friend> get onlineFriends =>
      _friends.where((f) => f.status == FriendStatus.online).toList();
  List<Friend> get inMatchFriends =>
      _friends.where((f) => f.status == FriendStatus.inMatch).toList();
  List<Friend> get activeFriends =>
      _friends.where((f) => f.status != FriendStatus.offline).toList();

  Future<void> _loadFriends() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> list = jsonDecode(raw);
        _friends = list.map((e) => Friend.fromJson(e)).toList();
      } else {
        _friends = List.from(_defaultFriends());
        await _save();
      }
      notifyListeners();
    } catch (_) {
      _friends = List.from(_defaultFriends());
      notifyListeners();
    }
  }

  List<Friend> _defaultFriends() {
    return const [
      Friend(
        id: 'usr_f1',
        name: 'VanguardHero_277',
        avatar: '🦁',
        rating: 1380,
        status: FriendStatus.online,
        activityNote: 'Browsing Blitz Lobby',
        isFavorite: true,
      ),
      Friend(
        id: 'usr_f2',
        name: 'LunarMonarch_569',
        avatar: '👑',
        rating: 1450,
        status: FriendStatus.inMatch,
        activityNote: 'Match vs Grandmaster (Turn 18)',
      ),
      Friend(
        id: 'usr_f3',
        name: 'ThunderRook_319',
        avatar: '⚡',
        rating: 1220,
        status: FriendStatus.online,
        activityNote: 'Ready for Quick Match',
        isFavorite: true,
      ),
      Friend(
        id: 'usr_f4',
        name: 'ShadowKnight_42',
        avatar: '⚔️',
        rating: 1180,
        status: FriendStatus.online,
        activityNote: 'Solved Daily Mate in 1',
      ),
      Friend(
        id: 'usr_f5',
        name: 'BlitzKing_88',
        avatar: '🛡️',
        rating: 1290,
        status: FriendStatus.offline,
        activityNote: 'Offline (24m ago)',
      ),
      Friend(
        id: 'usr_f6',
        name: 'PawnDestroyer_9',
        avatar: '🐉',
        rating: 980,
        status: FriendStatus.offline,
        activityNote: 'Offline (3h ago)',
      ),
    ];
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _friends.map((f) => f.toJson()).toList();
      await prefs.setString(_storageKey, jsonEncode(list));
    } catch (_) {}
  }

  bool isFriend(String name) {
    return _friends.any((f) => f.name.toLowerCase() == name.toLowerCase());
  }

  Future<bool> addFriend({
    required String name,
    String avatar = '♟️',
    int rating = 1200,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return false;
    if (isFriend(cleanName)) return false;

    final newFriend = Friend(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      avatar: avatar,
      rating: rating,
      status: FriendStatus.online,
      activityNote: 'Just added',
    );

    _friends.insert(0, newFriend);
    await _save();
    notifyListeners();
    return true;
  }

  Future<void> removeFriend(String id) async {
    _friends.removeWhere((f) => f.id == id);
    await _save();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final idx = _friends.indexWhere((f) => f.id == id);
    if (idx != -1) {
      final current = _friends[idx];
      _friends[idx] = Friend(
        id: current.id,
        name: current.name,
        avatar: current.avatar,
        rating: current.rating,
        status: current.status,
        activityNote: current.activityNote,
        isFavorite: !current.isFavorite,
      );
      await _save();
      notifyListeners();
    }
  }
}
