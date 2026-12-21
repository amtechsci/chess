import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/services/auth_service.dart';
import 'package:chess_app/services/shop_service.dart';

Map<String, dynamic> _serverUser({
  int coins = 600,
  int gems = 50,
  List<String> themes = const ['emerald_green'],
  String equippedTheme = 'emerald_green',
}) =>
    {
      'id': 'phone_555',
      'name': 'Tester',
      'phoneNumber': '555',
      'avatar': '♚',
      'rating': 1200,
      'coins': coins,
      'gems': gems,
      'xp': 0,
      'wins': 0,
      'losses': 0,
      'draws': 0,
      'unlockedThemes': themes,
      'equippedThemeId': equippedTheme,
      'unlockedPieceSets': ['classic_staunton'],
      'equippedPieceSetId': 'classic_staunton',
      'eloHistory': [1200],
      'isGuest': false,
    };

/// A JSON answer in UTF-8, like the real server sends.
http.Response _res(String body, int status) => http.Response(
      body,
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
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

  group('Signed-in purchases and rewards go through the server', () {
    test('buying a theme shows the server balance, not a phone-side sum', () async {
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/user/themes/buy');
        expect(jsonDecode(request.body)['themeId'], 'classic_wood');
        return _res(jsonEncode({
            'success': true,
            'user': _serverUser(coins: 300, themes: ['emerald_green', 'classic_wood'], equippedTheme: 'classic_wood'),
          }),
          200,
        );
      }));
      final ok = await auth.buyTheme('classic_wood', 300);
      expect(ok, isTrue);
      expect(auth.currentUser.coins, 300);
      expect(auth.currentUser.unlockedThemes, contains('classic_wood'));
      expect(auth.currentUser.equippedThemeId, 'classic_wood');
    });

    test('a refused purchase changes nothing on the phone', () async {
      auth.debugUseHttpClient(MockClient((request) async {
        return _res(jsonEncode({'success': false, 'code': 'not_enough_coins', 'user': _serverUser(coins: 100)}),
          400,
        );
      }));
      final ok = await auth.buyTheme('cyber_neon', 3000);
      expect(ok, isFalse);
      expect(auth.currentUser.coins, 100);
      expect(auth.currentUser.unlockedThemes, isNot(contains('cyber_neon')));
    });

    test('no purchase when the server cannot be reached', () async {
      auth.debugUseHttpClient(MockClient((request) async => throw Exception('offline')));
      final ok = await auth.buyPieceSet('neo_geometric', 400);
      expect(ok, isFalse);
      expect(auth.currentUser.coins, 600);
      expect(auth.currentUser.unlockedPieceSets, isNot(contains('neo_geometric')));
    });

    test('shop offers are bought on the server and a daily deal is marked taken', () async {
      final shop = ShopService();
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/shop/buy');
        expect(jsonDecode(request.body)['offerId'], 'deal_tactician_cache');
        return _res(jsonEncode({'success': false, 'code': 'already_claimed', 'user': _serverUser(coins: 1100, gems: 35)}),
          409,
        );
      }));
      final deal = shop.dailyDeals.firstWhere((d) => d.id == 'deal_tactician_cache');
      final ok = await shop.purchaseOffer(deal, auth);
      expect(ok, isFalse);
      expect(auth.currentUser.coins, 1100);
      expect(shop.dailyDeals.firstWhere((d) => d.id == 'deal_tactician_cache').isClaimed, isTrue);
    });

    test('the daily bonus is paid by the server once', () async {
      var calls = 0;
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/user/daily-bonus/claim');
        calls++;
        if (calls == 1) {
          return _res(jsonEncode({'success': true, 'user': _serverUser(coins: 800)}), 200);
        }
        return _res(jsonEncode({'success': false, 'code': 'already_claimed', 'user': _serverUser(coins: 800)}),
          409,
        );
      }));
      expect((await auth.claimDailyBonus()).ok, isTrue);
      expect(auth.currentUser.coins, 800);
      final again = await auth.claimDailyBonus();
      expect(again.ok, isFalse);
      expect(again.code, 'already_claimed');
      expect(auth.currentUser.coins, 800);
    });

    test('the puzzle reward is not paid on the phone when the server refuses', () async {
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/user/daily-puzzle/claim');
        return _res(jsonEncode({'success': false, 'code': 'already_claimed', 'user': _serverUser()}),
          409,
        );
      }));
      final paid = await auth.awardPuzzle();
      expect(paid, isFalse);
      expect(auth.currentUser.coins, 600);
    });
  });

  group('Phone sign-in uses a code from the server', () {
    test('a wrong code is refused and nothing is signed in', () async {
      await auth.logout();
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/auth/login');
        return _res(jsonEncode({'success': false, 'message': 'That code is not right. Check it and try again.'}),
          400,
        );
      }));
      final error = await auth.verifyOtp(phoneNumber: '+91 99999 88888', otp: '1234');
      expect(error, 'That code is not right. Check it and try again.');
      expect(auth.isLoggedIn, isFalse);
      expect(auth.authToken, isNull);
    });

    test('no offline sign-in when the server cannot be reached', () async {
      await auth.logout();
      auth.debugUseHttpClient(MockClient((request) async => throw Exception('offline')));
      final error = await auth.verifyOtp(phoneNumber: '+91 99999 88888', otp: '123456');
      expect(error, isNotNull);
      expect(auth.isLoggedIn, isFalse);
    });

    test('the server message is shown when phone sign-in is off', () async {
      auth.debugUseHttpClient(MockClient((request) async {
        expect(request.url.path, '/api/auth/otp/request');
        return _res(jsonEncode({'success': false, 'message': 'Phone sign-in is not available yet. You can play as a guest.'}),
          503,
        );
      }));
      final result = await auth.requestOtp('+91 99999 88888');
      expect(result.sent, isFalse);
      expect(result.error, contains('not available'));
    });
  });
}
