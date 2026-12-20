import 'package:flutter_test/flutter_test.dart';
import 'package:chess_app/engine/board_position.dart';
import 'package:chess_app/engine/chess_engine.dart';
import 'package:chess_app/bot/chess_bot.dart';

void main() {
  group('ChessBot Tests', () {
    test('Bot picks a legal move from initial position', () async {
      final engine = ChessEngine();
      final bot = ChessBot(difficulty: BotDifficulty.easy);
      final move = await bot.getBestMove(engine);

      expect(move, isNotNull);
      final legalMoves = engine.generateLegalMoves();
      expect(legalMoves.contains(move), true);
    });

    test('Bot finds mate-in-1 move as White', () async {
      final engine = ChessEngine();
      // Setup position where White can deliver Scholar's mate with Qxf7#
      // 1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6. White has Qxf7#
      engine.makeMove(Move(from: Square.fromAlgebraic('e2'), to: Square.fromAlgebraic('e4')));
      engine.makeMove(Move(from: Square.fromAlgebraic('e7'), to: Square.fromAlgebraic('e5')));
      engine.makeMove(Move(from: Square.fromAlgebraic('d1'), to: Square.fromAlgebraic('h5')));
      engine.makeMove(Move(from: Square.fromAlgebraic('b8'), to: Square.fromAlgebraic('c6')));
      engine.makeMove(Move(from: Square.fromAlgebraic('f1'), to: Square.fromAlgebraic('c4')));
      engine.makeMove(Move(from: Square.fromAlgebraic('g8'), to: Square.fromAlgebraic('f6')));

      final bot = ChessBot(difficulty: BotDifficulty.medium);
      final bestMove = await bot.getBestMove(engine);

      expect(bestMove, isNotNull);
      expect(bestMove!.from, Square.fromAlgebraic('h5'));
      expect(bestMove.to, Square.fromAlgebraic('f7'));
    });

    test('Bot captures undefended queen', () async {
      final engine = ChessEngine();
      // Setup position where black leaves Queen hanging on e5
      engine.loadFen('rnb1kbnr/pppp1ppp/8/4q3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 0 1');
      final bot = ChessBot(difficulty: BotDifficulty.medium);
      final bestMove = await bot.getBestMove(engine);

      expect(bestMove, isNotNull);
      // Knight on f3 captures queen on e5
      expect(bestMove!.from, Square.fromAlgebraic('f3'));
      expect(bestMove.to, Square.fromAlgebraic('e5'));
    });
  });
}
