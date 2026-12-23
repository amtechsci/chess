import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/main.dart';
import 'package:chess_app/multiplayer/multiplayer_client.dart';
import 'package:chess_app/screens/game_screen.dart';
import 'package:chess_app/screens/tabs/play_tab.dart';
import 'package:chess_app/services/auth_service.dart';

/// A game server stand-in: the test pushes server messages into the game.
class _FakeClient extends MultiplayerClient {
  final StreamController<Map<String, dynamic>> events =
      StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get eventStream => events.stream;
}

Finder _newsDot() => find.descendant(
      of: find.byTooltip('News'),
      matching: find.byWidgetPredicate((w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle),
    );

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await AuthService().setupGuestProfile(nickname: 'Tester', avatar: '♚');
  await tester.pumpWidget(const ChessApp());
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService().logout();
  });

  test('each online mode starts its own clock', () {
    expect(onlineSecondsForMode(SelectedBattleMode.onlineBullet), 60);
    expect(onlineSecondsForMode(SelectedBattleMode.onlineBlitz), 180);
    expect(onlineSecondsForMode(SelectedBattleMode.onlineRapid), 600);
    expect(onlineSecondsForMode(SelectedBattleMode.onlineNoTime), 0);
  });

  testWidgets('the top bar shows the real level and XP, not a made-up pass', (tester) async {
    await _pumpHome(tester);
    final user = AuthService().currentUser;
    expect(find.text('CHESS PASS'), findsNothing);
    expect(find.text('7 / 10'), findsNothing);
    expect(find.text('LEVEL'), findsOneWidget);
    expect(find.text('${user.currentLevelXp} / ${user.xpForNextLevel} XP'), findsOneWidget);
  });

  testWidgets('the News dot shows until the news is read, then stays off', (tester) async {
    await _pumpHome(tester);
    expect(_newsDot(), findsOneWidget);

    await tester.tap(find.byTooltip('News'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    expect(_newsDot(), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(kNewsSeenKey), kNewsVersion);
  });

  testWidgets('the News dot is off when the news was already read', (tester) async {
    SharedPreferences.setMockInitialValues({kNewsSeenKey: kNewsVersion});
    await _pumpHome(tester);
    expect(_newsDot(), findsNothing);
  });

  testWidgets('the tournament button promises no prize or start time', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('Tourney'));
    await tester.pumpAndSettle();
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.textContaining('Prize'), findsNothing);
    expect(find.textContaining('Saturday'), findsNothing);
  });

  testWidgets('the daily puzzle card shows its one real reward', (tester) async {
    await _pumpHome(tester);
    expect(find.text('+150 today'), findsOneWidget);
    expect(find.text('+150'), findsNothing);
  });

  testWidgets('BATTLE NOW online looks for a real person and offers no color pick', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('BATTLE NOW'));
    await tester.pumpAndSettle();
    expect(find.text('START MATCH'), findsOneWidget);
    expect(find.textContaining('real person'), findsOneWidget);
    expect(find.text('Play As'), findsNothing);
  });

  testWidgets('an unrated online game records nothing and says Unrated', (tester) async {
    await AuthService().setupGuestProfile(nickname: 'Tester', avatar: '♚');
    final before = AuthService().currentUser;
    final wins = before.wins;
    final rating = before.rating;
    final coins = before.coins;

    final client = _FakeClient();
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        mode: GameMode.online,
        playerColor: PieceColor.white,
        initialTimeSeconds: 180,
        multiplayerClient: client,
      ),
    ));
    await tester.pump();

    client.events.add({
      'type': 'game_over',
      'reason': 'resignation',
      'winner': 'white',
      'rated': false,
      'persisted': false,
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Unrated'), findsOneWidget);
    final after = AuthService().currentUser;
    expect(after.wins, wins);
    expect(after.rating, rating);
    expect(after.coins, coins);
    await client.events.close();
  });
}
