import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/main.dart';
import 'package:chess_app/models/board_theme.dart';
import 'package:chess_app/services/auth_service.dart';
import 'package:chess_app/services/community_service.dart';
import 'package:chess_app/services/shop_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService().logout();
  });

  group('Gateway & Onboarding Architecture Tests', () {
    testWidgets('Gating: unauthenticated user sees WelcomeGatewayScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ChessApp());
      await tester.pumpAndSettle();

      expect(find.text('GRANDMASTER CHESS'), findsOneWidget);
      expect(find.text('Enter the Arena of Champions'), findsOneWidget);
      expect(find.text('⚡ Quick Guest'), findsOneWidget);
      expect(find.text('📱 Mobile Login'), findsOneWidget);
      expect(find.text('⚔️ ENTER THE ARENA (GUEST)'), findsOneWidget);
    });

    testWidgets('Quick Guest Setup: awards 600 coins, persists, and unlocks MainGamingScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ChessApp());
      await tester.pumpAndSettle();

      // Enter nickname
      final nicknameField = find.byType(TextField).first;
      await tester.enterText(nicknameField, 'Grandmaster_Tester');
      await tester.pumpAndSettle();

      // Tap Enter Arena
      final enterButton = find.text('⚔️ ENTER THE ARENA (GUEST)');
      await tester.ensureVisible(enterButton);
      await tester.tap(enterButton);
      await tester.pumpAndSettle();

      // Verified unlocked main gaming screen
      expect(AuthService().hasProfileStored, isTrue);
      expect(AuthService().currentUser.name, 'Grandmaster_Tester');
      expect(AuthService().currentUser.coins, 600);
      expect(AuthService().currentUser.gems, 50);
      expect(find.text('BATTLE'), findsOneWidget);
      expect(find.text('BATTLE NOW'), findsOneWidget);
      expect(find.text('Online • Blitz'), findsOneWidget);
    });

    testWidgets('Mobile Login: demo OTP 1234 verifies and unlocks app', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ChessApp());
      await tester.pumpAndSettle();

      // Switch to Mobile Login
      await tester.tap(find.text('📱 Mobile Login'));
      await tester.pumpAndSettle();

      // Enter phone
      final phoneField = find.byType(TextField).first;
      await tester.enterText(phoneField, '+91 99999 88888');
      await tester.pumpAndSettle();

      // Request OTP
      final getOtpButton = find.text('GET DEMO OTP');
      await tester.ensureVisible(getOtpButton);
      await tester.tap(getOtpButton);
      await tester.pumpAndSettle();

      expect(find.text('Demo OTP Generated: 1234'), findsOneWidget);

      // Verify OTP
      final verifyButton = find.text('VERIFY & PLAY NOW');
      await tester.ensureVisible(verifyButton);
      await tester.tap(verifyButton);
      await tester.pumpAndSettle();

      expect(AuthService().hasProfileStored, isTrue);
      expect(AuthService().isLoggedIn, isTrue);
      expect(AuthService().currentUser.phoneNumber, '+91 99999 88888');
      expect(find.text('BATTLE NOW'), findsOneWidget);
    });
  });

  group('5-Tab Supercell Navigation Tests', () {
    testWidgets('Navigates across all 5 tabs cleanly via bottom bar', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await AuthService().setupGuestProfile(nickname: 'TabNavigator', avatar: '🦁');

      await tester.pumpWidget(const ChessApp());
      await tester.pumpAndSettle();

      // Initial tab is Play tab (Index 2)
      expect(find.text('Grandmaster Citadel'), findsWidgets);
      expect(find.textContaining('Daily Puzzle • '), findsOneWidget);

      // Tab 0: Shop
      await tester.tap(find.text('Shop'));
      await tester.pumpAndSettle();
      expect(find.text('THE ROYAL TREASURY'), findsOneWidget);
      expect(find.text('🎁 DAILY DEALS'), findsOneWidget);
      expect(find.text('Daily Free Gift'), findsOneWidget);

      // Tab 1: Inventory
      await tester.tap(find.text('Inventory'));
      await tester.pumpAndSettle();
      expect(find.text('Themes'), findsOneWidget);
      expect(find.text('Piece Sets'), findsOneWidget);
      expect(find.text('Avatars'), findsOneWidget);
      expect(find.text(BoardThemeData.emeraldGreen.name), findsOneWidget);
      expect(find.text(BoardThemeData.classicWood.name), findsOneWidget);

      // Tab 3: Community
      await tester.tap(find.text('Community'));
      await tester.pumpAndSettle();
      expect(find.text('Global'), findsOneWidget);
      expect(find.text('Friends'), findsWidgets);
      expect(find.text('Magnus_V'), findsOneWidget);
      expect(find.text('Hikaru_N'), findsOneWidget);
      expect(find.text('Gukesh_D'), findsOneWidget);

      // Tab 4: Profile
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('TabNavigator'), findsWidgets);
      expect(find.text('Rating (ELO) Trend'), findsOneWidget);
      expect(find.text('Sound FX'), findsOneWidget);
      expect(find.text('Haptic Feedback'), findsOneWidget);
      expect(find.text('FIDE Chess Rules Guide'), findsOneWidget);

      // Return to Tab 2: Play
      await tester.tap(find.text('BATTLE'));
      await tester.pumpAndSettle();
      expect(find.text('Grandmaster Citadel'), findsWidgets);
      expect(find.text('BATTLE NOW'), findsOneWidget);
    });
  });

  group('Autonomous Client-Side State Services Tests', () {
    test('ShopService handles daily deals, bundles and purchases', () async {
      final auth = AuthService();
      await auth.setupGuestProfile(nickname: 'ShopTester', avatar: '♚');
      final shop = ShopService();

      expect(shop.dailyDeals.length, greaterThanOrEqualTo(3));
      expect(shop.coinBundles.length, greaterThanOrEqualTo(5));
      expect(shop.cosmeticPacks.length, greaterThanOrEqualTo(3));

      // Claim daily free deal
      final freeDeal = shop.dailyDeals.firstWhere((d) => d.id == 'deal_daily_free');
      final initialCoins = auth.currentUser.coins;
      final success = await shop.purchaseOffer(freeDeal, auth);

      expect(success, isTrue);
      expect(auth.currentUser.coins, initialCoins + freeDeal.coinsReward);

      // Cannot claim again on the same day
      final duplicate = await shop.purchaseOffer(freeDeal, auth);
      expect(duplicate, isFalse);
    });

    test('CommunityService provides top champions and club management', () async {
      final comm = CommunityService();
      expect(comm.globalLeaderboard.length, 20);
      expect(comm.globalLeaderboard[0].name, 'Magnus_V');
      expect(comm.globalLeaderboard[1].name, 'Hikaru_N');
      expect(comm.globalLeaderboard[2].name, 'Gukesh_D');

      expect(comm.clubs.length, greaterThanOrEqualTo(5));
      await comm.joinClub('club_royal_knights');
      expect(comm.joinedClubId, 'club_royal_knights');

      await comm.leaveClub();
      expect(comm.joinedClubId, isNull);
    });

    test('Logout clears local storage and sets hasProfileStored to false', () async {
      final auth = AuthService();
      await auth.setupGuestProfile(nickname: 'LogoutTester', avatar: '♚');
      expect(auth.hasProfileStored, isTrue);

      await auth.logout();
      expect(auth.hasProfileStored, isFalse);
    });
  });
}
