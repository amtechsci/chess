import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../engine/board_position.dart';
import 'piece_square_tables.dart';

class Evaluator {
  static const int checkmateValue = 100000;

  static int evaluate(ChessEngine engine) {
    if (engine.status == GameStatus.checkmate) {
      return engine.winner == PieceColor.white ? checkmateValue : -checkmateValue;
    }
    if (engine.status == GameStatus.stalemate ||
        engine.status == GameStatus.draw50MoveRule ||
        engine.status == GameStatus.drawThreefoldRepetition ||
        engine.status == GameStatus.drawInsufficientMaterial) {
      return 0;
    }

    int whiteMaterial = 0;
    int blackMaterial = 0;
    int whitePositional = 0;
    int blackPositional = 0;

    int whiteQueens = 0;
    int blackQueens = 0;
    int whiteMinors = 0;
    int blackMinors = 0;

    for (int i = 0; i < 64; i++) {
      final piece = engine.board[i];
      if (piece == null) continue;

      if (piece.type == PieceType.queen) {
        if (piece.isWhite) {
          whiteQueens++;
        } else {
          blackQueens++;
        }
      } else if (piece.type == PieceType.knight || piece.type == PieceType.bishop) {
        if (piece.isWhite) {
          whiteMinors++;
        } else {
          blackMinors++;
        }
      }
    }

    // Endgame is when queens are gone or queen + at most 1 minor piece remains
    final isEndgame = (whiteQueens == 0 && blackQueens == 0) ||
        (whiteQueens <= 1 && whiteMinors <= 1 && blackQueens <= 1 && blackMinors <= 1);

    for (int i = 0; i < 64; i++) {
      final piece = engine.board[i];
      if (piece == null) continue;

      final square = Square.fromIndex(i);
      final material = piece.baseValue;
      final positional = PieceSquareTables.getPositionalScore(piece, square, isEndgame: isEndgame);

      if (piece.isWhite) {
        whiteMaterial += material;
        whitePositional += positional;
      } else {
        blackMaterial += material;
        blackPositional += positional;
      }
    }

    final totalScore = (whiteMaterial + whitePositional) - (blackMaterial + blackPositional);
    return totalScore;
  }
}
