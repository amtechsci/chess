import '../engine/board_position.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import 'chess_puzzle.dart';

/// What happened after the player tried a move.
enum PuzzleMoveResult {
  /// The move is not legal here, nothing changed.
  illegal,

  /// Legal but not the solution. The move stays on the board until
  /// [PuzzleSession.takeBackWrongMove] is called.
  wrong,

  /// Right move, and the puzzle goes on. Call [PuzzleSession.playReply].
  correct,

  /// Right move, and the puzzle is finished.
  solved,
}

/// Runs one puzzle on a [ChessEngine], with no UI.
class PuzzleSession {
  final ChessPuzzle puzzle;
  final ChessEngine engine = ChessEngine();

  /// Index into [ChessPuzzle.moves] of the next move to be played.
  int _cursor = 0;
  int mistakes = 0;
  int hintsUsed = 0;
  bool solutionShown = false;
  bool _waitingForTakeBack = false;
  Move? lastMove;

  PuzzleSession(this.puzzle) {
    restart();
  }

  bool get isSolved => _cursor >= puzzle.moves.length;
  bool get isPlayersTurn =>
      !isSolved && !_waitingForTakeBack && _cursor.isOdd && engine.activeColor == puzzle.solverColor;
  bool get opponentHasMoved => _cursor > 0;
  bool get waitingForTakeBack => _waitingForTakeBack;

  /// True when the player solved it with no mistakes, hints or peeking.
  bool get isClean => isSolved && mistakes == 0 && hintsUsed == 0 && !solutionShown;

  /// Back to the start: the opponent's move has not been played yet.
  void restart() {
    engine.loadFen(puzzle.fen);
    _cursor = 0;
    _waitingForTakeBack = false;
    lastMove = null;
  }

  /// Plays the opponent's move that sets up the puzzle.
  void playOpeningMove() {
    if (_cursor == 0) _playScripted();
  }

  /// Plays the opponent's answer after a correct move.
  void playReply() {
    if (!isSolved && _cursor.isEven && _cursor > 0) _playScripted();
  }

  /// The square of the piece the player should move next.
  Square? hintSquare() {
    if (!isPlayersTurn) return null;
    return Square.fromAlgebraic(puzzle.moves[_cursor].substring(0, 2));
  }

  Square? useHint() {
    final square = hintSquare();
    if (square != null) hintsUsed++;
    return square;
  }

  /// The move the player is looking for, as UCI.
  String? get expectedMove => isSolved ? null : puzzle.moves[_cursor];

  /// Tries the player's move from [from] to [to].
  PuzzleMoveResult tryMove(Square from, Square to, {PieceType? promotion}) {
    if (!isPlayersTurn) return PuzzleMoveResult.illegal;
    final candidates = engine
        .generateLegalMoves()
        .where((m) => m.from == from && m.to == to)
        .toList();
    if (candidates.isEmpty) return PuzzleMoveResult.illegal;

    final expected = puzzle.moves[_cursor];
    Move move;
    if (promotion != null) {
      move = candidates.firstWhere((m) => m.promotion == promotion, orElse: () => candidates.first);
    } else {
      // On a promotion square, take the piece the solution wants, else a queen.
      move = candidates.firstWhere(
        (m) => m.uci == expected,
        orElse: () => candidates.firstWhere(
          (m) => m.promotion == null || m.promotion == PieceType.queen,
          orElse: () => candidates.first,
        ),
      );
    }

    engine.makeMove(move);
    lastMove = move;

    // Any checkmate solves the puzzle, even if it is not the stored move.
    final matesNow = engine.status == GameStatus.checkmate;
    if (move.uci == expected || matesNow) {
      _cursor = matesNow ? puzzle.moves.length : _cursor + 1;
      return isSolved ? PuzzleMoveResult.solved : PuzzleMoveResult.correct;
    }

    mistakes++;
    _waitingForTakeBack = true;
    return PuzzleMoveResult.wrong;
  }

  /// Undoes a wrong move so the player can try again.
  void takeBackWrongMove() {
    if (!_waitingForTakeBack) return;
    engine.undo();
    _waitingForTakeBack = false;
    final history = engine.moveHistory;
    lastMove = history.isEmpty ? null : history.last;
  }

  /// Plays the next move of the solution for whoever is to move. Returns
  /// false when the puzzle is already over.
  bool stepSolution() {
    if (_waitingForTakeBack) takeBackWrongMove();
    if (isSolved) return false;
    solutionShown = true;
    _playScripted();
    return true;
  }

  void _playScripted() {
    final uci = puzzle.moves[_cursor];
    final move = engine.generateLegalMoves().firstWhere((m) => m.uci == uci);
    engine.makeMove(move);
    lastMove = move;
    _cursor++;
  }
}
