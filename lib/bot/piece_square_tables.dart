import '../engine/board_position.dart';
import '../engine/chess_piece.dart';

class PieceSquareTables {
  // Pawns: Encourage central control and pushing advanced pawns; discourage moving rook pawns
  static const List<int> pawnTable = [
     0,   0,   0,   0,   0,   0,   0,   0, // Rank 1 (cannot have pawns here)
     5,  10,  10, -20, -20,  10,  10,   5, // Rank 2
     5,  -5, -10,   0,   0, -10,  -5,   5, // Rank 3
     0,   0,   0,  20,  20,   0,   0,   0, // Rank 4
     5,   5,  10,  25,  25,  10,   5,   5, // Rank 5
    10,  10,  20,  30,  30,  20,  10,  10, // Rank 6
    50,  50,  50,  50,  50,  50,  50,  50, // Rank 7 (ready to promote)
     0,   0,   0,   0,   0,   0,   0,   0  // Rank 8
  ];

  // Knights: Strongly penalized on rim ("knight on the rim is dim"), highly rewarded in center
  static const List<int> knightTable = [
    -50, -40, -30, -30, -30, -30, -40, -50, // Rank 1
    -40, -20,   0,   5,   5,   0, -20, -40, // Rank 2
    -30,   5,  10,  15,  15,  10,   5, -30, // Rank 3
    -30,   0,  15,  20,  20,  15,   0, -30, // Rank 4
    -30,   5,  15,  20,  20,  15,   5, -30, // Rank 5
    -30,   0,  10,  15,  15,  10,   0, -30, // Rank 6
    -40, -20,   0,   0,   0,   0, -20, -40, // Rank 7
    -50, -40, -30, -30, -30, -30, -40, -50  // Rank 8
  ];

  // Bishops: Avoid edges, reward long diagonals and center
  static const List<int> bishopTable = [
    -20, -10, -10, -10, -10, -10, -10, -20,
    -10,   5,   0,   0,   0,   0,   5, -10,
    -10,  10,  10,  10,  10,  10,  10, -10,
    -10,   0,  10,  10,  10,  10,   0, -10,
    -10,   5,   5,  10,  10,   5,   5, -10,
    -10,  10,  10,  10,  10,  10,  10, -10,
    -10,   5,   0,   0,   0,   0,   5, -10,
    -20, -10, -10, -10, -10, -10, -10, -20
  ];

  // Rooks: Prefer 7th rank and central files
  static const List<int> rookTable = [
      0,   0,   0,   5,   5,   0,   0,   0,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
      5,  10,  10,  10,  10,  10,  10,   5,
      0,   0,   0,   0,   0,   0,   0,   0
  ];

  // Queens: Keep relatively safe in opening, moderate central dominance
  static const List<int> queenTable = [
    -20, -10, -10,  -5,  -5, -10, -10, -20,
    -10,   0,   5,   0,   0,   0,   0, -10,
    -10,   5,   5,   5,   5,   5,   0, -10,
      0,   0,   5,   5,   5,   5,   0,  -5,
     -5,   0,   5,   5,   5,   5,   0,  -5,
    -10,   0,   5,   5,   5,   5,   0, -10,
    -10,   0,   0,   0,   0,   0,   0, -10,
    -20, -10, -10,  -5,  -5, -10, -10, -20
  ];

  // King Middle Game: Castle safely on g1/c1 behind pawn shield
  static const List<int> kingMiddleGameTable = [
     20,  30,  10,   0,   0,  10,  30,  20,
     20,  20,   0,   0,   0,   0,  20,  20,
    -10, -20, -20, -20, -20, -20, -20, -10,
    -20, -30, -30, -40, -40, -30, -30, -20,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30
  ];

  // King End Game: Active king in the center
  static const List<int> kingEndGameTable = [
    -50, -30, -30, -30, -30, -30, -30, -50,
    -30, -10,   0,   0,   0,   0, -10, -30,
    -30, -10,  20,  30,  30,  20, -10, -30,
    -30, -10,  30,  40,  40,  30, -10, -30,
    -30, -10,  30,  40,  40,  30, -10, -30,
    -30, -10,  20,  30,  30,  20, -10, -30,
    -30, -20,   0,   0,   0,   0, -20, -30,
    -50, -40, -30, -20, -20, -30, -40, -50
  ];

  static int getPositionalScore(ChessPiece piece, Square square, {bool isEndgame = false}) {
    final effectiveRank = piece.isWhite ? square.rank : (7 - square.rank);
    final idx = effectiveRank * 8 + square.file;

    switch (piece.type) {
      case PieceType.pawn:
        return pawnTable[idx];
      case PieceType.knight:
        return knightTable[idx];
      case PieceType.bishop:
        return bishopTable[idx];
      case PieceType.rook:
        return rookTable[idx];
      case PieceType.queen:
        return queenTable[idx];
      case PieceType.king:
        return isEndgame ? kingEndGameTable[idx] : kingMiddleGameTable[idx];
    }
  }
}
