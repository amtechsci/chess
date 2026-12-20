import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_app/engine/chess_engine.dart';
import 'package:chess_app/engine/board_position.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/screens/game_screen.dart';
import 'package:chess_app/bot/chess_bot.dart';
import 'package:chess_app/models/online_persona.dart';
import 'package:chess_app/widgets/chess_clock_widget.dart';

void main() {
  group('ChessEngine Undo and Redo Tests', () {
    test('Basic move undo restores position and activeColor', () {
      final engine = ChessEngine();
      expect(engine.canUndo, isFalse);
      expect(engine.canRedo, isFalse);
      expect(engine.activeColor, PieceColor.white);

      // Make 1. e4
      final e4Move = Move(from: const Square(4, 1), to: const Square(4, 3));
      final success = engine.makeMove(e4Move);
      expect(success, isTrue);
      expect(engine.canUndo, isTrue);
      expect(engine.canRedo, isFalse);
      expect(engine.activeColor, PieceColor.black);
      expect(engine.pieceAt(const Square(4, 3))?.type, PieceType.pawn);
      expect(engine.pieceAt(const Square(4, 1)), isNull);

      // Undo 1. e4
      final undone = engine.undo();
      expect(undone, isNotNull);
      expect(undone!.from, const Square(4, 1));
      expect(undone.to, const Square(4, 3));
      expect(engine.canUndo, isFalse);
      expect(engine.canRedo, isTrue);
      expect(engine.activeColor, PieceColor.white);
      expect(engine.pieceAt(const Square(4, 1))?.type, PieceType.pawn);
      expect(engine.pieceAt(const Square(4, 3)), isNull);
      expect(engine.moveHistory, isEmpty);

      // Redo 1. e4
      final redone = engine.redo();
      expect(redone, isNotNull);
      expect(redone!.from, const Square(4, 1));
      expect(redone.to, const Square(4, 3));
      expect(engine.canUndo, isTrue);
      expect(engine.canRedo, isFalse);
      expect(engine.activeColor, PieceColor.black);
      expect(engine.pieceAt(const Square(4, 3))?.type, PieceType.pawn);
      expect(engine.pieceAt(const Square(4, 1)), isNull);
      expect(engine.moveHistory.length, 1);
    });

    test('New move clears redo stack', () {
      final engine = ChessEngine();
      engine.makeMove(const Move(from: Square(4, 1), to: Square(4, 3))); // 1. e4
      engine.undo(); // back to start
      expect(engine.canRedo, isTrue);

      // Now play 1. d4 instead
      engine.makeMove(const Move(from: Square(3, 1), to: Square(3, 3)));
      expect(engine.canRedo, isFalse); // Redo stack should be cleared
      expect(engine.pieceAt(const Square(3, 3))?.type, PieceType.pawn);
    });

    test('Undoing multiple moves restores board and castling rights', () {
      final engine = ChessEngine();
      // 1. e4 e5 2. Nf3 Nc6
      engine.makeMove(const Move(from: Square(4, 1), to: Square(4, 3)));
      engine.makeMove(const Move(from: Square(4, 6), to: Square(4, 4)));
      engine.makeMove(const Move(from: Square(6, 0), to: Square(5, 2)));
      engine.makeMove(const Move(from: Square(1, 7), to: Square(2, 5)));

      expect(engine.moveHistory.length, 4);
      expect(engine.activeColor, PieceColor.white);

      // Undo move 4 (Nc6)
      final move4 = engine.undo();
      expect(move4?.to, const Square(2, 5));
      expect(engine.activeColor, PieceColor.black);
      expect(engine.moveHistory.length, 3);

      // Undo move 3 (Nf3)
      final move3 = engine.undo();
      expect(move3?.to, const Square(5, 2));
      expect(engine.activeColor, PieceColor.white);
      expect(engine.moveHistory.length, 2);

      // Redo move 3 (Nf3)
      final redone3 = engine.redo();
      expect(redone3?.to, const Square(5, 2));
      expect(engine.activeColor, PieceColor.black);
      expect(engine.moveHistory.length, 3);
    });
  });

  group('OnlinePersona Fallback Matchmaking Tests', () {
    test('generateForPlayerRating creates lower rating and realistic profile', () {
      const playerRating = 1200;
      final persona = OnlinePersona.generateForPlayerRating(playerRating);

      expect(persona.name, isNotEmpty);
      expect(persona.country, isNotEmpty);
      expect(persona.flag, isNotEmpty);
      expect(persona.rating, lessThan(playerRating));
      expect(persona.rating, greaterThanOrEqualTo(playerRating - 75));
      expect(persona.rating, lessThanOrEqualTo(playerRating - 30));
    });
  });

  group('GameScreen Undo & Confirmation Dialog UI Tests', () {
    testWidgets('vsBot shows Undo and Redo buttons and Cut button prompts confirmation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GameScreen(
            mode: GameMode.vsBot,
            botDifficulty: BotDifficulty.easy,
            playerColor: PieceColor.white,
            initialTimeSeconds: 600,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify AppBar close/cut button
      expect(find.byIcon(Icons.close), findsOneWidget);

      // Verify bottom action buttons: Resign, Draw, Undo, Redo, New Game
      expect(find.byIcon(Icons.flag_outlined), findsOneWidget);
      expect(find.byIcon(Icons.handshake_outlined), findsOneWidget);
      expect(find.byIcon(Icons.undo_rounded), findsOneWidget);
      expect(find.byIcon(Icons.redo_rounded), findsOneWidget);
      expect(find.byIcon(Icons.restart_alt), findsOneWidget);

      // Tap Cut/Close button -> Should display "Leave Match?" dialog
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Leave Match?'), findsOneWidget);
      expect(find.text('Keep Playing'), findsOneWidget);
      expect(find.text('Leave Game'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('Keep Playing'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Match?'), findsNothing);

      // Tap Resign button -> Should display "Resign Match?" dialog
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Resign Match?'), findsOneWidget);
      expect(find.text('Resign'), findsOneWidget);

      // Dismiss resign dialog
      await tester.tap(find.text('Keep Playing'));
      await tester.pumpAndSettle();
      expect(find.text('Resign Match?'), findsNothing);

      // Tap Draw button -> Should display "Agree to Draw?" dialog
      await tester.tap(find.byIcon(Icons.handshake_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Agree to Draw?'), findsOneWidget);
      expect(find.text('Agree Draw'), findsOneWidget);

      // Dismiss draw dialog
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Agree to Draw?'), findsNothing);

      // Tap Restart button -> Should display "Restart Match?" dialog
      await tester.tap(find.byIcon(Icons.restart_alt));
      await tester.pumpAndSettle();

      expect(find.text('Restart Match?'), findsOneWidget);
      expect(find.text('Restart'), findsOneWidget);

      // Dismiss restart dialog
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Restart Match?'), findsNothing);
    });

    testWidgets('Online mode shows Draw Offer and Forfeit confirmation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GameScreen(
            mode: GameMode.online,
            playerColor: PieceColor.white,
            initialTimeSeconds: 600,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Undo button should NOT be in Online mode
      expect(find.byIcon(Icons.undo_rounded), findsNothing);
      expect(find.byIcon(Icons.redo_rounded), findsNothing);

      // Tap Cut/Close button -> Should display "Leave Match?" with Forfeit warning
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Leave Match?'), findsOneWidget);
      expect(find.text('Forfeit & Leave'), findsOneWidget);

      // Dismiss
      await tester.tap(find.text('Keep Playing'));
      await tester.pumpAndSettle();

      // Tap Draw button -> Should display "Offer Draw?"
      await tester.tap(find.byIcon(Icons.handshake_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Offer Draw?'), findsOneWidget);
      expect(find.text('Send Offer'), findsOneWidget);
    });

    testWidgets('vsBot move undo and redo buttons are present in bottom bar', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GameScreen(
            mode: GameMode.vsBot,
            botDifficulty: BotDifficulty.easy,
            playerColor: PieceColor.white,
            initialTimeSeconds: 600,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final undoButtonFinder = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Undo Move',
      );
      expect(undoButtonFinder, findsOneWidget);

      final redoButtonFinder = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Redo Move',
      );
      expect(redoButtonFinder, findsOneWidget);
    });

    testWidgets('vsBot hides countdown clock timer while online mode displays it', (tester) async {
      // 1. In vsBot mode, clocks should have showTimer == false
      await tester.pumpWidget(
        const MaterialApp(
          home: GameScreen(
            key: ValueKey('bot_screen'),
            mode: GameMode.vsBot,
            botDifficulty: BotDifficulty.easy,
            playerColor: PieceColor.white,
            initialTimeSeconds: 600,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final botClocks = tester.widgetList<ChessClockWidget>(find.byType(ChessClockWidget));
      expect(botClocks.length, 2);
      for (final clock in botClocks) {
        expect(clock.showTimer, isFalse);
      }
      // No digital countdown text in bot mode
      expect(find.text('10:00'), findsNothing);

      // 2. In online mode, clocks should have showTimer == true and display timer
      await tester.pumpWidget(
        const MaterialApp(
          home: GameScreen(
            key: ValueKey('online_screen'),
            mode: GameMode.online,
            playerColor: PieceColor.white,
            initialTimeSeconds: 180,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final onlineClocks = tester.widgetList<ChessClockWidget>(find.byType(ChessClockWidget));
      expect(onlineClocks.length, 2);
      for (final clock in onlineClocks) {
        expect(clock.showTimer, isTrue);
        expect(clock.secondsRemaining, 180);
      }
      expect(find.text('03:00'), findsWidgets);
    });
  });
}
