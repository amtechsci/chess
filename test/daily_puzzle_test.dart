import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chess_app/engine/board_position.dart';
import 'package:chess_app/engine/chess_engine.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/puzzles/chess_puzzle.dart';
import 'package:chess_app/puzzles/puzzle_data.dart';
import 'package:chess_app/puzzles/puzzle_session.dart';
import 'package:chess_app/screens/daily_puzzle_screen.dart';
import 'package:chess_app/services/auth_service.dart';
import 'package:chess_app/services/daily_puzzle_service.dart';

Square sq(String s) => Square.fromAlgebraic(s);

/// Plays the player's side of [session] perfectly, opponent replies included.
void solve(PuzzleSession session) {
  session.playOpeningMove();
  while (!session.isSolved) {
    final uci = session.expectedMove!;
    final result = session.tryMove(sq(uci.substring(0, 2)), sq(uci.substring(2, 4)));
    expect(result, anyOf(PuzzleMoveResult.correct, PuzzleMoveResult.solved));
    session.playReply();
  }
}

/// A legal move for the player that is not the expected one, if any.
Move? wrongMove(PuzzleSession session) {
  final expected = session.expectedMove;
  for (final m in session.engine.generateLegalMoves()) {
    if (m.uci == expected) continue;
    final probe = ChessEngine()..loadFen(session.engine.fen);
    probe.makeMove(m);
    if (probe.status != GameStatus.checkmate) return m;
  }
  return null;
}

void main() {
  group('Puzzle set', () {
    test('has a puzzle for every day of a year', () {
      expect(kDailyPuzzles.length, greaterThanOrEqualTo(365));
    });

    test('ids are unique and positions are not repeated', () {
      expect(kDailyPuzzles.map((p) => p.id).toSet().length, kDailyPuzzles.length);
      final boards = kDailyPuzzles.map((p) => p.fen.split(' ').first).toSet();
      expect(boards.length, kDailyPuzzles.length);
    });

    test('every line is legal in the game engine and ends as described', () {
      for (final p in kDailyPuzzles) {
        final engine = ChessEngine()..loadFen(p.fen);
        expect(p.moves.length.isEven, isTrue, reason: 'puzzle ${p.id} must end on the solver move');
        expect(p.moves.length, greaterThanOrEqualTo(2));
        for (var i = 0; i < p.moves.length; i++) {
          final uci = p.moves[i];
          final move = engine.generateLegalMoves().where((m) => m.uci == uci).toList();
          expect(move, hasLength(1), reason: 'puzzle ${p.id} move $i ($uci) is not legal');
          expect(engine.makeMove(move.single), isTrue);
          if (i < p.moves.length - 1) {
            expect(engine.isGameOver, isFalse, reason: 'puzzle ${p.id} ends early at move $i');
          }
        }
        if (p.kind == PuzzleKind.mate) {
          expect(engine.status, GameStatus.checkmate, reason: 'puzzle ${p.id} should end in mate');
          expect(p.mateIn, p.solverMoveCount);
        }
      }
    });

    test('has a mix of mates and other tactics', () {
      final mates = kDailyPuzzles.where((p) => p.kind == PuzzleKind.mate).length;
      final longer = kDailyPuzzles.where((p) => p.solverMoveCount >= 2).length;
      expect(mates, greaterThan(kDailyPuzzles.length ~/ 5));
      expect(longer, greaterThan(kDailyPuzzles.length ~/ 5));
    });
  });

  group('Puzzle of the day', () {
    test('day 1 is the first puzzle and the set repeats after it runs out', () {
      expect(DailyPuzzles.dayNumber(DateTime(2026, 1, 1)), 1);
      expect(DailyPuzzles.forDate(DateTime(2026, 1, 1)).id, kDailyPuzzles.first.id);
      final wrap = DateTime(2026, 1, 1 + kDailyPuzzles.length);
      expect(DailyPuzzles.forDate(wrap).id, kDailyPuzzles.first.id);
      expect(DailyPuzzles.forDate(DateTime(2025, 12, 31)).id, kDailyPuzzles.last.id);
    });

    test('the time of day does not change the puzzle', () {
      final morning = DailyPuzzles.forDate(DateTime(2026, 12, 20, 0, 1));
      final night = DailyPuzzles.forDate(DateTime(2026, 12, 20, 23, 59));
      expect(morning.id, night.id);
    });

    test('a new day brings a new puzzle', () {
      final ids = <int>{};
      for (var d = 0; d < 365; d++) {
        ids.add(DailyPuzzles.forDate(DateTime(2027, 1, 1 + d)).id);
      }
      expect(ids.length, 365);
    });

    test('date keys are yyyy-MM-dd', () {
      expect(DailyPuzzles.dateKey(DateTime(2026, 3, 7, 22)), '2026-03-07');
    });
  });

  group('Puzzle session', () {
    test('every puzzle can be solved by playing its line', () {
      for (final p in kDailyPuzzles) {
        final s = PuzzleSession(p);
        solve(s);
        expect(s.isSolved, isTrue);
        expect(s.isClean, isTrue);
      }
    });

    test('the opponent moves first and then it is the player\'s turn', () {
      final p = kDailyPuzzles.first;
      final s = PuzzleSession(p);
      expect(s.isPlayersTurn, isFalse);
      s.playOpeningMove();
      expect(s.isPlayersTurn, isTrue);
      expect(s.engine.activeColor, p.solverColor);
      expect(s.lastMove?.uci, p.moves.first);
    });

    test('a wrong move is counted and can be taken back', () {
      for (final p in kDailyPuzzles.take(40)) {
        final s = PuzzleSession(p)..playOpeningMove();
        final fen = s.engine.fen;
        final wrong = wrongMove(s);
        if (wrong == null) continue;
        expect(s.tryMove(wrong.from, wrong.to, promotion: wrong.promotion), PuzzleMoveResult.wrong);
        expect(s.mistakes, 1);
        expect(s.isPlayersTurn, isFalse);
        s.takeBackWrongMove();
        expect(s.engine.fen, fen);
        expect(s.isPlayersTurn, isTrue);
      }
    });

    test('moving the other side\'s piece is ignored', () {
      final p = kDailyPuzzles.first;
      final s = PuzzleSession(p)..playOpeningMove();
      final enemy = List.generate(64, Square.fromIndex).firstWhere((square) {
        final piece = s.engine.pieceAt(square);
        return piece != null && piece.color != p.solverColor;
      });
      final target = List.generate(64, Square.fromIndex).firstWhere((t) => s.engine.pieceAt(t) == null);
      expect(s.tryMove(enemy, target), PuzzleMoveResult.illegal);
      expect(s.mistakes, 0);
      expect(s.isPlayersTurn, isTrue);
    });

    test('hint points at the piece to move and is counted', () {
      final p = kDailyPuzzles.first;
      final s = PuzzleSession(p);
      expect(s.useHint(), isNull);
      s.playOpeningMove();
      expect(s.useHint(), sq(p.moves[1].substring(0, 2)));
      expect(s.hintsUsed, 1);
      solve(s);
      expect(s.isClean, isFalse);
    });

    test('showing the solution plays it out', () {
      final p = kDailyPuzzles.firstWhere((p) => p.solverMoveCount >= 2);
      final s = PuzzleSession(p);
      while (s.stepSolution()) {}
      expect(s.isSolved, isTrue);
      expect(s.solutionShown, isTrue);
      expect(s.isClean, isFalse);
    });

    test('any checkmate counts, not only the stored one', () {
      // Two rooks: both Ra8 and Rb8 mate. The stored line uses Ra8.
      const p = ChessPuzzle(
        id: 0,
        fen: '6k1/8/6K1/8/8/8/R7/1R6 b - - 0 1',
        moves: ['g8h8', 'b1b8'],
        kind: PuzzleKind.mate,
        mateIn: 1,
      );
      final s = PuzzleSession(p)..playOpeningMove();
      expect(s.tryMove(sq('a2'), sq('a8')), PuzzleMoveResult.solved);
      expect(s.engine.status, GameStatus.checkmate);
    });

    test('promotion uses the piece the solution asks for', () {
      const p = ChessPuzzle(
        id: 0,
        fen: 'k7/2P5/8/1K6/8/8/8/8 b - - 0 1',
        moves: ['a8a7', 'c7c8n'],
        kind: PuzzleKind.advantage,
      );
      final s = PuzzleSession(p)..playOpeningMove();
      expect(s.tryMove(sq('c7'), sq('c8')), PuzzleMoveResult.solved);
      expect(s.engine.pieceAt(sq('c8'))?.type, PieceType.knight);
    });
  });

  group('Daily reward', () {
    final service = DailyPuzzleService();
    var day = DateTime(2026, 12, 20, 9);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AuthService().logout();
      await AuthService().setupGuestProfile(nickname: 'PuzzleTester', avatar: '♚');
      service.resetForTest();
      day = DateTime(2026, 12, 20, 9);
      service.clock = () => day;
    });

    test('pays once per day, even if solved again', () async {
      final coins = AuthService().currentUser.coins;
      final xp = AuthService().currentUser.xp;

      final first = await service.recordSolved();
      expect(first.isPaid, isTrue);
      expect(AuthService().currentUser.coins, coins + DailyPuzzleService.rewardCoins);
      expect(AuthService().currentUser.xp, xp + DailyPuzzleService.rewardXp);
      expect(AuthService().currentUser.puzzlesSolved, 1);
      expect(service.rewardClaimedToday, isTrue);

      final again = await service.recordSolved();
      expect(again.isPaid, isFalse);
      expect(AuthService().currentUser.coins, coins + DailyPuzzleService.rewardCoins);
      expect(AuthService().currentUser.puzzlesSolved, 1);
    });

    test('two solves at the same moment pay only once', () async {
      final coins = AuthService().currentUser.coins;
      await Future.wait([service.recordSolved(), service.recordSolved()]);
      expect(AuthService().currentUser.coins, coins + DailyPuzzleService.rewardCoins);
      expect(AuthService().currentUser.puzzlesSolved, 1);
    });

    test('the claim survives a restart of the app', () async {
      await service.recordSolved();
      service.resetForTest();
      service.clock = () => day;
      await service.load();
      expect(service.rewardClaimedToday, isTrue);
      final again = await service.recordSolved();
      expect(again.isPaid, isFalse);
    });

    test('the next day pays again and grows the streak', () async {
      final coins = AuthService().currentUser.coins;
      expect((await service.recordSolved()).streak, 1);
      day = DateTime(2026, 12, 21, 8);
      final next = await service.recordSolved();
      expect(next.isPaid, isTrue);
      expect(next.streak, 2);
      expect(AuthService().currentUser.coins, coins + 2 * DailyPuzzleService.rewardCoins);
    });

    test('missing a day resets the streak', () async {
      await service.recordSolved();
      day = DateTime(2026, 12, 21);
      await service.recordSolved();
      day = DateTime(2026, 12, 23);
      expect(service.progress.streakOn(day), 0);
      final r = await service.recordSolved();
      expect(r.streak, 1);
      expect(service.progress.bestStreak, 2);
    });

    test('looking at the solution first means no reward that day', () async {
      final coins = AuthService().currentUser.coins;
      await service.markSolutionRevealed();
      final r = await service.recordSolved();
      expect(r.isPaid, isFalse);
      expect(r.streak, 1);
      expect(AuthService().currentUser.coins, coins);
      day = DateTime(2026, 12, 21);
      expect((await service.recordSolved()).isPaid, isTrue);
    });
  });

  group('Daily puzzle screen', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AuthService().logout();
      await AuthService().setupGuestProfile(nickname: 'PuzzleTester', avatar: '♚');
      DailyPuzzleService().resetForTest();
    });

    Future<void> pumpScreen(WidgetTester tester, {ChessPuzzle? puzzle}) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MaterialApp(home: DailyPuzzleScreen(puzzle: puzzle)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800)); // opponent's move
    }

    testWidgets('shows today\'s puzzle and its reward', (tester) async {
      await pumpScreen(tester);
      final p = DailyPuzzleService().todaysPuzzle;
      expect(find.text('Daily Puzzle #${DailyPuzzleService().todaysNumber}'), findsOneWidget);
      expect(find.text(p.title), findsOneWidget);
      expect(find.text('+150'), findsOneWidget);
      expect(find.text('Your move as ${p.sideName}'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('solving pays the reward and shows the solved card', (tester) async {
      final service = DailyPuzzleService();
      final p = service.todaysPuzzle;
      final coins = AuthService().currentUser.coins;
      await pumpScreen(tester);

      final state = tester.state(find.byType(DailyPuzzleScreen)) as dynamic;
      for (var i = 1; i < p.moves.length; i += 2) {
        final uci = p.moves[i];
        // ignore: avoid_dynamic_calls
        await state.debugPlay(sq(uci.substring(0, 2)), sq(uci.substring(2, 4)));
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('puzzle_solved_card')), findsOneWidget);
      expect(find.text('Puzzle solved!'), findsOneWidget);
      expect(find.textContaining('You earned +150 coins'), findsOneWidget);
      expect(AuthService().currentUser.coins, coins + 150);
      expect(find.text('Claimed'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('hint highlights a piece and Solution asks before playing it', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Hint'));
      await tester.pump();
      expect(find.text('Hint: move the highlighted piece'), findsOneWidget);

      await tester.tap(find.text('Solution'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Show the solution?'), findsOneWidget);
      await tester.tap(find.text('Show it'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 900));
      }
      expect(find.text('Solution shown'), findsOneWidget);
      expect(find.text('No reward'), findsOneWidget);
    });
  });
}
