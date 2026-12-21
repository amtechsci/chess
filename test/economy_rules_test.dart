import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/engine/chess_engine.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/models/user_profile.dart';
import 'package:chess_app/screens/tabs/play_tab.dart';
import 'package:chess_app/services/auth_service.dart';
import 'package:chess_app/widgets/game_over_dialog.dart';

UserProfile _player() => UserProfile(id: 'p1', name: 'Tester', phoneNumber: '');

Map<String, dynamic> _serverUser({int coins = 600, int gems = 50}) => {
      'id': 'phone_555',
      'name': 'Tester',
      'phoneNumber': '555',
      'rating': 1200,
      'coins': coins,
      'gems': gems,
      'isGuest': false,
    };

void main() {
  group('Bot games are unrated practice', () {
    test('a bot win pays coins and XP but leaves rating, wins and streak alone', () {
      final user = _player();
      final reward = user.recordPracticeGame(isWin: true, isDraw: false);

      expect(reward.coins, 100);
      expect(reward.xp, 80);
      expect(user.coins, 700);
      expect(user.xp, 80);
      expect(user.rating, 1200);
      expect(user.wins, 0);
      expect(user.losses, 0);
      expect(user.currentStreak, 0);
      expect(user.eloHistory.last, 1200);
    });

    test('practice rewards stop after the daily limit and come back the next day', () {
      final user = _player();
      final day1 = DateTime.utc(2026, 12, 20, 10);
      for (var i = 0; i < UserProfile.practiceRewardsPerDay; i++) {
        expect(user.recordPracticeGame(isWin: true, isDraw: false, now: day1).isNone, isFalse);
      }
      final coinsAtLimit = user.coins;
      expect(user.recordPracticeGame(isWin: true, isDraw: false, now: day1).isNone, isTrue);
      expect(user.coins, coinsAtLimit);

      final day2 = DateTime.utc(2026, 12, 21, 1);
      expect(user.recordPracticeGame(isWin: false, isDraw: true, now: day2).coins, 30);
    });

    testWidgets('the game over card shows practice rewards as unrated', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GameOverDialog(
            status: GameStatus.checkmate,
            winner: PieceColor.white,
            playerColor: PieceColor.white,
            practiceReward: PracticeReward.none,
            onRematch: () {},
            onHome: () {},
          ),
        ),
      ));
      expect(find.text('Unrated'), findsOneWidget);
      expect(find.text('+0'), findsOneWidget);
      expect(find.text('+15 ELO'), findsNothing);
    });
  });

  group('Play tab chest', () {
    test('opens once, then stays locked for the cooldown', () {
      final user = _player();
      final now = DateTime(2026, 12, 20, 9);
      expect(user.canClaimChest(now: now), isTrue);
      expect(user.claimChestLocally(now: now), isTrue);
      expect(user.coins, 700);
      expect(user.gems, 60);

      final soon = now.add(const Duration(minutes: 5));
      expect(user.claimChestLocally(now: soon), isFalse);
      expect(user.coins, 700);
      expect(user.chestReadyAt(now: soon), now.add(UserProfile.chestCooldown));

      final later = now.add(UserProfile.chestCooldown);
      expect(user.claimChestLocally(now: later), isTrue);
      expect(user.coins, 800);
    });

    test('the timer survives saving and loading the profile', () {
      final user = _player()..lastChestClaimAt = 1234567;
      final loaded = UserProfile.fromJson(user.toJson());
      expect(loaded.lastChestClaimAt, 1234567);
    });

    test('countdown label reads hours and minutes, or Open!', () {
      final now = DateTime(2026, 12, 20, 9);
      expect(chestCountdownLabel(null, now: now), 'Open!');
      expect(chestCountdownLabel(now.add(const Duration(hours: 14, minutes: 33)), now: now), '14h 33m');
      expect(chestCountdownLabel(now.add(const Duration(seconds: 20)), now: now), '1m');
      expect(chestCountdownLabel(now.subtract(const Duration(minutes: 1)), now: now), 'Open!');
    });
  });

  group('Signed-in chest goes through the server', () {
    late AuthService auth;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      auth = AuthService();
      await auth.replaceFromServer(_serverUser());
      auth.debugSetAuthToken('t' * 40);
    });

    tearDown(() {
      auth.debugUseHttpClient(null);
      auth.debugSetAuthToken(null);
    });

    test('the server decides: one payout, then locked', () async {
      var claims = 0;
      final readyAt = DateTime.now().add(UserProfile.chestCooldown).millisecondsSinceEpoch;
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/user/chest/claim');
        expect(request.headers['Authorization'], startsWith('Bearer '));
        claims++;
        if (claims == 1) {
          return http.Response(
            jsonEncode({
              'success': true,
              'reward': {'coins': 100, 'gems': 10},
              'nextChestAt': readyAt,
              'user': _serverUser(coins: 700, gems: 60),
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': false, 'nextChestAt': readyAt}), 429);
      }));

      final first = await auth.claimChest();
      expect(first.claimed, isTrue);
      expect(auth.currentUser.coins, 700);
      expect(auth.currentUser.gems, 60);
      expect(auth.currentUser.canClaimChest(), isFalse);

      // Even if the phone's own timer is wiped, the server still says no.
      auth.currentUser.lastChestClaimAt = 0;
      final second = await auth.claimChest();
      expect(second.claimed, isFalse);
      expect(second.nextChestAt?.millisecondsSinceEpoch, readyAt);
      expect(auth.currentUser.coins, 700);
      expect(auth.currentUser.canClaimChest(), isFalse);
    });

    test('no payout when the server cannot be reached', () async {
      auth.debugUseHttpClient(MockClient((request) async => throw Exception('offline')));
      final result = await auth.claimChest();
      expect(result.claimed, isFalse);
      expect(result.error, isNotNull);
      expect(auth.currentUser.coins, 600);
    });

    test('bot results are sent as unrated practice', () async {
      Map<String, dynamic>? sent;
      auth.debugUseHttpClient(MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'success': true}), 200);
      }));
      await auth.recordPracticeGame(isWin: true, isDraw: false, clientGameId: 'g1');
      await Future<void>.delayed(Duration.zero);
      expect(sent?['mode'], 'vsBot');
      expect(sent?['clientGameId'], 'g1');
      expect(auth.currentUser.rating, 1200);
      expect(auth.currentUser.wins, 0);
    });
  });
}
