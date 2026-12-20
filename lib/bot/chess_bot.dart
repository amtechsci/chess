import 'dart:math';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../engine/board_position.dart';
import 'evaluator.dart';

enum BotDifficulty {
  easy,
  medium,
  hard;

  String get displayName {
    switch (this) {
      case BotDifficulty.easy:
        return 'Beginner (~800)';
      case BotDifficulty.medium:
        return 'Casual (~1300)';
      case BotDifficulty.hard:
        return 'Master (~1700+)';
    }
  }

  int get searchDepth {
    switch (this) {
      case BotDifficulty.easy:
        return 1;
      case BotDifficulty.medium:
        return 3;
      case BotDifficulty.hard:
        return 4;
    }
  }
}

class ChessBot {
  final BotDifficulty difficulty;
  final Random _random = Random();

  ChessBot({this.difficulty = BotDifficulty.medium});

  Future<Move?> getBestMove(ChessEngine engine) async {
    final legalMoves = engine.generateLegalMoves();
    if (legalMoves.isEmpty) return null;

    // Easy mode: 25% chance of picking a random move, otherwise depth 1
    if (difficulty == BotDifficulty.easy && _random.nextDouble() < 0.25) {
      return legalMoves[_random.nextInt(legalMoves.length)];
    }

    final isMaximizing = engine.activeColor == PieceColor.white;
    final depth = difficulty.searchDepth;

    Move? bestMove;
    int bestScore = isMaximizing ? -9999999 : 9999999;

    // Order moves for optimal alpha-beta pruning
    final orderedMoves = _orderMoves(legalMoves, engine);

    for (final move in orderedMoves) {
      final simEngine = engine.clone();
      simEngine.makeMove(move);

      final score = _minimax(
        simEngine,
        depth - 1,
        -9999999,
        9999999,
        !isMaximizing,
      );

      if (isMaximizing) {
        if (score > bestScore) {
          bestScore = score;
          bestMove = move;
        }
      } else {
        if (score < bestScore) {
          bestScore = score;
          bestMove = move;
        }
      }
    }

    return bestMove ?? legalMoves.first;
  }

  int _minimax(
    ChessEngine engine,
    int depth,
    int alpha,
    int beta,
    bool isMaximizing,
  ) {
    if (engine.isGameOver || depth == 0) {
      if (difficulty == BotDifficulty.hard && !engine.isGameOver) {
        return _quiescence(engine, alpha, beta, isMaximizing, 2);
      }
      return Evaluator.evaluate(engine);
    }

    final legalMoves = engine.generateLegalMoves();
    final orderedMoves = _orderMoves(legalMoves, engine);

    if (isMaximizing) {
      int maxEval = -9999999;
      for (final move in orderedMoves) {
        final sim = engine.clone();
        sim.makeMove(move);
        final eval = _minimax(sim, depth - 1, alpha, beta, false);
        maxEval = max(maxEval, eval);
        alpha = max(alpha, eval);
        if (beta <= alpha) break; // Beta cutoff
      }
      return maxEval;
    } else {
      int minEval = 9999999;
      for (final move in orderedMoves) {
        final sim = engine.clone();
        sim.makeMove(move);
        final eval = _minimax(sim, depth - 1, alpha, beta, true);
        minEval = min(minEval, eval);
        beta = min(beta, eval);
        if (beta <= alpha) break; // Alpha cutoff
      }
      return minEval;
    }
  }

  int _quiescence(
    ChessEngine engine,
    int alpha,
    int beta,
    bool isMaximizing,
    int maxQDepth,
  ) {
    final standPat = Evaluator.evaluate(engine);
    if (maxQDepth <= 0 || engine.isGameOver) return standPat;

    if (isMaximizing) {
      if (standPat >= beta) return beta;
      if (standPat > alpha) alpha = standPat;

      final captures = engine.generateLegalMoves().where((m) => m.isCapture).toList();
      final ordered = _orderMoves(captures, engine);

      for (final move in ordered) {
        final sim = engine.clone();
        sim.makeMove(move);
        final score = _quiescence(sim, alpha, beta, false, maxQDepth - 1);
        if (score >= beta) return beta;
        if (score > alpha) alpha = score;
      }
      return alpha;
    } else {
      if (standPat <= alpha) return alpha;
      if (standPat < beta) beta = standPat;

      final captures = engine.generateLegalMoves().where((m) => m.isCapture).toList();
      final ordered = _orderMoves(captures, engine);

      for (final move in ordered) {
        final sim = engine.clone();
        sim.makeMove(move);
        final score = _quiescence(sim, alpha, beta, true, maxQDepth - 1);
        if (score <= alpha) return alpha;
        if (score < beta) beta = score;
      }
      return beta;
    }
  }

  List<Move> _orderMoves(List<Move> moves, ChessEngine engine) {
    final scoredMoves = moves.map((move) {
      int score = 0;
      final piece = engine.pieceAt(move.from);

      // 1. MVV-LVA (Most Valuable Victim - Least Valuable Attacker)
      if (move.isCapture) {
        final victim = move.capturedPiece ?? engine.pieceAt(move.to);
        final victimVal = victim?.baseValue ?? 100;
        final attackerVal = piece?.baseValue ?? 100;
        score += 10000 + (victimVal * 10 - attackerVal);
      }

      // 2. Promotion bonus
      if (move.promotion != null) {
        score += 9000;
      }

      return MapEntry(move, score);
    }).toList();

    scoredMoves.sort((a, b) => b.value.compareTo(a.value));
    return scoredMoves.map((e) => e.key).toList();
  }
}
