import '../engine/chess_piece.dart';
import 'puzzle_data.dart';

/// What the solver has to achieve in a puzzle.
enum PuzzleKind { mate, material, advantage }

/// One puzzle in the daily set.
///
/// Uses the same layout as the Lichess puzzle format: [fen] is the position
/// *before* the opponent's last move, and [moves] starts with that move. The
/// solver plays the other side, and moves alternate from there. The line
/// always ends on a solver move.
class ChessPuzzle {
  final int id;
  final String fen;
  final List<String> moves;
  final PuzzleKind kind;
  final int? mateIn;

  const ChessPuzzle({
    required this.id,
    required this.fen,
    required this.moves,
    required this.kind,
    this.mateIn,
  });

  /// The colour that moves first in [fen], which is the opponent.
  PieceColor get opponentColor =>
      fen.split(' ')[1] == 'w' ? PieceColor.white : PieceColor.black;

  /// The colour the player solves for.
  PieceColor get solverColor =>
      opponentColor == PieceColor.white ? PieceColor.black : PieceColor.white;

  /// How many moves the player has to find.
  int get solverMoveCount => moves.length ~/ 2;

  String get sideName => solverColor == PieceColor.white ? 'White' : 'Black';

  /// Short goal, such as "Mate in 2".
  String get goal {
    switch (kind) {
      case PuzzleKind.mate:
        return 'Mate in ${mateIn ?? solverMoveCount}';
      case PuzzleKind.material:
        return 'Win material';
      case PuzzleKind.advantage:
        return 'Find the winning move';
    }
  }

  /// Full heading, such as "Black to move: Mate in 2".
  String get title => '$sideName to move: $goal';

  /// One short line under the title.
  String get subtitle {
    final n = solverMoveCount;
    switch (kind) {
      case PuzzleKind.mate:
        return n == 1 ? 'One move to checkmate' : 'Force checkmate';
      case PuzzleKind.material:
        return n == 1 ? 'One move wins material' : '$n-move combination';
      case PuzzleKind.advantage:
        return n == 1 ? 'One strong move' : '$n-move combination';
    }
  }

  /// Rough difficulty from 1 (easy) to 3 (hard), used for the stars.
  int get difficulty {
    final n = solverMoveCount;
    if (n >= 3) return 3;
    if (n == 2) return 2;
    return 1;
  }
}

/// Picks the puzzle for a calendar day.
///
/// Every player gets the same puzzle on the same calendar date: day 1 is
/// [epoch], and the set repeats after [all] runs out. Only the date matters,
/// never the time, so the puzzle changes at local midnight.
class DailyPuzzles {
  static final DateTime epoch = DateTime.utc(2026, 1, 1);

  static List<ChessPuzzle> get all => kDailyPuzzles;

  /// Day number for [date], counting [epoch] as day 1. Dates before the
  /// epoch count backwards, but always map into the set.
  static int dayNumber(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    return day.difference(epoch).inDays + 1;
  }

  static ChessPuzzle forDate(DateTime date) {
    final index = (dayNumber(date) - 1) % all.length;
    return all[index < 0 ? index + all.length : index];
  }

  static ChessPuzzle today() => forDate(DateTime.now());

  /// The date as yyyy-MM-dd, used to remember when a reward was taken.
  static String dateKey(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}
