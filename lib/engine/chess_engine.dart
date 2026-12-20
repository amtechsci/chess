import 'chess_piece.dart';
import 'board_position.dart';

enum GameStatus {
  active,
  check,
  checkmate,
  stalemate,
  draw50MoveRule,
  drawThreefoldRepetition,
  drawInsufficientMaterial,
  drawAgreed,
  resigned,
}

class _EngineSnapshot {
  final List<ChessPiece?> board;
  final PieceColor activeColor;
  final bool whiteKingSide;
  final bool whiteQueenSide;
  final bool blackKingSide;
  final bool blackQueenSide;
  final Square? enPassantTarget;
  final int halfMoveClock;
  final int fullMoveNumber;
  final GameStatus status;
  final PieceColor? winner;

  _EngineSnapshot({
    required this.board,
    required this.activeColor,
    required this.whiteKingSide,
    required this.whiteQueenSide,
    required this.blackKingSide,
    required this.blackQueenSide,
    required this.enPassantTarget,
    required this.halfMoveClock,
    required this.fullMoveNumber,
    required this.status,
    required this.winner,
  });
}

class ChessEngine {
  late List<ChessPiece?> _board;
  PieceColor _activeColor = PieceColor.white;

  bool _whiteKingSide = true;
  bool _whiteQueenSide = true;
  bool _blackKingSide = true;
  bool _blackQueenSide = true;

  Square? _enPassantTarget;
  int _halfMoveClock = 0;
  int _fullMoveNumber = 1;

  GameStatus _status = GameStatus.active;
  PieceColor? _winner;

  final List<Move> _moveHistory = [];
  final Map<String, int> _positionHistory = {};
  final List<_EngineSnapshot> _snapshots = [];
  final List<_EngineSnapshot> _redoSnapshots = [];
  final List<Move> _redoMoves = [];

  ChessEngine() {
    reset();
  }

  // Getters
  List<ChessPiece?> get board => List.unmodifiable(_board);
  PieceColor get activeColor => _activeColor;
  bool get whiteKingSide => _whiteKingSide;
  bool get whiteQueenSide => _whiteQueenSide;
  bool get blackKingSide => _blackKingSide;
  bool get blackQueenSide => _blackQueenSide;
  Square? get enPassantTarget => _enPassantTarget;
  int get halfMoveClock => _halfMoveClock;
  int get fullMoveNumber => _fullMoveNumber;
  GameStatus get status => _status;
  PieceColor? get winner => _winner;
  List<Move> get moveHistory => List.unmodifiable(_moveHistory);
  bool get canUndo => _snapshots.isNotEmpty && _moveHistory.isNotEmpty;
  bool get canRedo => _redoSnapshots.isNotEmpty && _redoMoves.isNotEmpty;
  bool get isGameOver =>
      _status == GameStatus.checkmate ||
      _status == GameStatus.stalemate ||
      _status == GameStatus.draw50MoveRule ||
      _status == GameStatus.drawThreefoldRepetition ||
      _status == GameStatus.drawInsufficientMaterial ||
      _status == GameStatus.drawAgreed ||
      _status == GameStatus.resigned;

  ChessPiece? pieceAt(Square square) => _board[square.index];
  ChessPiece? pieceAtCoords(int file, int rank) => _board[rank * 8 + file];

  void reset() {
    _board = List<ChessPiece?>.filled(64, null);
    _setupInitialPosition();
    _activeColor = PieceColor.white;
    _whiteKingSide = true;
    _whiteQueenSide = true;
    _blackKingSide = true;
    _blackQueenSide = true;
    _enPassantTarget = null;
    _halfMoveClock = 0;
    _fullMoveNumber = 1;
    _status = GameStatus.active;
    _winner = null;
    _moveHistory.clear();
    _positionHistory.clear();
    _snapshots.clear();
    _redoSnapshots.clear();
    _redoMoves.clear();
    _recordPosition();
  }

  void _setupInitialPosition() {
    // White pieces
    _board[0] = const ChessPiece(type: PieceType.rook, color: PieceColor.white);
    _board[1] = const ChessPiece(type: PieceType.knight, color: PieceColor.white);
    _board[2] = const ChessPiece(type: PieceType.bishop, color: PieceColor.white);
    _board[3] = const ChessPiece(type: PieceType.queen, color: PieceColor.white);
    _board[4] = const ChessPiece(type: PieceType.king, color: PieceColor.white);
    _board[5] = const ChessPiece(type: PieceType.bishop, color: PieceColor.white);
    _board[6] = const ChessPiece(type: PieceType.knight, color: PieceColor.white);
    _board[7] = const ChessPiece(type: PieceType.rook, color: PieceColor.white);
    for (int i = 8; i < 16; i++) {
      _board[i] = const ChessPiece(type: PieceType.pawn, color: PieceColor.white);
    }

    // Black pieces
    for (int i = 48; i < 56; i++) {
      _board[i] = const ChessPiece(type: PieceType.pawn, color: PieceColor.black);
    }
    _board[56] = const ChessPiece(type: PieceType.rook, color: PieceColor.black);
    _board[57] = const ChessPiece(type: PieceType.knight, color: PieceColor.black);
    _board[58] = const ChessPiece(type: PieceType.bishop, color: PieceColor.black);
    _board[59] = const ChessPiece(type: PieceType.queen, color: PieceColor.black);
    _board[60] = const ChessPiece(type: PieceType.king, color: PieceColor.black);
    _board[61] = const ChessPiece(type: PieceType.bishop, color: PieceColor.black);
    _board[62] = const ChessPiece(type: PieceType.knight, color: PieceColor.black);
    _board[63] = const ChessPiece(type: PieceType.rook, color: PieceColor.black);
  }

  Square? findKing(PieceColor color) {
    for (int i = 0; i < 64; i++) {
      final p = _board[i];
      if (p != null && p.type == PieceType.king && p.color == color) {
        return Square.fromIndex(i);
      }
    }
    return null;
  }

  bool isKingInCheck(PieceColor color) {
    final kingSquare = findKing(color);
    if (kingSquare == null) return false;
    return isSquareAttackedBy(kingSquare, color.opposite);
  }

  bool isSquareAttackedBy(Square square, PieceColor attackerColor) {
    // 1. Knight attacks
    final knightOffsets = [
      [-2, -1], [-2, 1], [-1, -2], [-1, 2],
      [1, -2], [1, 2], [2, -1], [2, 1]
    ];
    for (final offset in knightOffsets) {
      final f = square.file + offset[0];
      final r = square.rank + offset[1];
      if (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final p = pieceAtCoords(f, r);
        if (p != null && p.color == attackerColor && p.type == PieceType.knight) {
          return true;
        }
      }
    }

    // 2. Pawn attacks
    final pawnRankDir = attackerColor == PieceColor.white ? -1 : 1;
    final pawnRank = square.rank + pawnRankDir;
    if (pawnRank >= 0 && pawnRank < 8) {
      for (final fOffset in [-1, 1]) {
        final pawnFile = square.file + fOffset;
        if (pawnFile >= 0 && pawnFile < 8) {
          final p = pieceAtCoords(pawnFile, pawnRank);
          if (p != null && p.color == attackerColor && p.type == PieceType.pawn) {
            return true;
          }
        }
      }
    }

    // 3. King attacks (adjacent squares)
    for (int df = -1; df <= 1; df++) {
      for (int dr = -1; dr <= 1; dr++) {
        if (df == 0 && dr == 0) continue;
        final f = square.file + df;
        final r = square.rank + dr;
        if (f >= 0 && f < 8 && r >= 0 && r < 8) {
          final p = pieceAtCoords(f, r);
          if (p != null && p.color == attackerColor && p.type == PieceType.king) {
            return true;
          }
        }
      }
    }

    // 4. Straight rays (Rook / Queen)
    final straightDirs = [
      [0, 1], [0, -1], [1, 0], [-1, 0]
    ];
    for (final dir in straightDirs) {
      int f = square.file + dir[0];
      int r = square.rank + dir[1];
      while (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final p = pieceAtCoords(f, r);
        if (p != null) {
          if (p.color == attackerColor &&
              (p.type == PieceType.rook || p.type == PieceType.queen)) {
            return true;
          }
          break; // Blocked
        }
        f += dir[0];
        r += dir[1];
      }
    }

    // 5. Diagonal rays (Bishop / Queen)
    final diagDirs = [
      [1, 1], [1, -1], [-1, 1], [-1, -1]
    ];
    for (final dir in diagDirs) {
      int f = square.file + dir[0];
      int r = square.rank + dir[1];
      while (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final p = pieceAtCoords(f, r);
        if (p != null) {
          if (p.color == attackerColor &&
              (p.type == PieceType.bishop || p.type == PieceType.queen)) {
            return true;
          }
          break; // Blocked
        }
        f += dir[0];
        r += dir[1];
      }
    }

    return false;
  }

  List<Move> getLegalMovesForSquare(Square square) {
    return generateLegalMoves().where((m) => m.from == square).toList();
  }

  List<Move> generateLegalMoves() {
    if (isGameOver) return [];
    final pseudoMoves = _generatePseudoLegalMoves(_activeColor);
    final legalMoves = <Move>[];

    for (final move in pseudoMoves) {
      if (_isMoveLegal(move, _activeColor)) {
        legalMoves.add(move);
      }
    }
    return legalMoves;
  }

  bool _isMoveLegal(Move move, PieceColor color) {
    // 1. Castling special checks: King cannot castle out of, through, or into check
    if (move.isCastle) {
      if (isKingInCheck(color)) return false;
      final rank = color == PieceColor.white ? 0 : 7;
      if (move.to.file == 6) {
        // Kingside: e-file to g-file (f-file must not be attacked)
        if (isSquareAttackedBy(Square(5, rank), color.opposite)) return false;
        if (isSquareAttackedBy(Square(6, rank), color.opposite)) return false;
      } else if (move.to.file == 2) {
        // Queenside: e-file to c-file (d-file and c-file must not be attacked)
        if (isSquareAttackedBy(Square(3, rank), color.opposite)) return false;
        if (isSquareAttackedBy(Square(2, rank), color.opposite)) return false;
      }
    }

    // 2. Perform move on clone/temp board and check if king is in check
    final savedBoard = List<ChessPiece?>.from(_board);
    final savedEnPassant = _enPassantTarget;

    _applyMoveInternal(move);
    final kingSquare = findKing(color);
    final inCheck = kingSquare != null && isSquareAttackedBy(kingSquare, color.opposite);

    // Restore
    _board = savedBoard;
    _enPassantTarget = savedEnPassant;

    return !inCheck;
  }

  List<Move> _generatePseudoLegalMoves(PieceColor color) {
    final moves = <Move>[];
    for (int i = 0; i < 64; i++) {
      final piece = _board[i];
      if (piece == null || piece.color != color) continue;
      final square = Square.fromIndex(i);

      switch (piece.type) {
        case PieceType.pawn:
          _generatePawnMoves(square, color, moves);
          break;
        case PieceType.knight:
          _generateKnightMoves(square, color, moves);
          break;
        case PieceType.bishop:
          _generateBishopMoves(square, color, moves);
          break;
        case PieceType.rook:
          _generateRookMoves(square, color, moves);
          break;
        case PieceType.queen:
          _generateQueenMoves(square, color, moves);
          break;
        case PieceType.king:
          _generateKingMoves(square, color, moves);
          break;
      }
    }
    return moves;
  }

  void _generatePawnMoves(Square square, PieceColor color, List<Move> moves) {
    final forwardDir = color == PieceColor.white ? 1 : -1;
    final startRank = color == PieceColor.white ? 1 : 6;
    final promoRank = color == PieceColor.white ? 7 : 0;

    // Single step forward
    final nextRank = square.rank + forwardDir;
    if (nextRank >= 0 && nextRank < 8) {
      if (pieceAtCoords(square.file, nextRank) == null) {
        final toSquare = Square(square.file, nextRank);
        if (nextRank == promoRank) {
          for (final promo in [PieceType.queen, PieceType.rook, PieceType.bishop, PieceType.knight]) {
            moves.add(Move(from: square, to: toSquare, promotion: promo));
          }
        } else {
          moves.add(Move(from: square, to: toSquare));
          // Double step forward from starting rank
          if (square.rank == startRank) {
            final doubleRank = square.rank + 2 * forwardDir;
            if (pieceAtCoords(square.file, doubleRank) == null) {
              moves.add(Move(from: square, to: Square(square.file, doubleRank)));
            }
          }
        }
      }
    }

    // Diagonal captures & En Passant
    for (final df in [-1, 1]) {
      final capFile = square.file + df;
      if (capFile >= 0 && capFile < 8 && nextRank >= 0 && nextRank < 8) {
        final targetSquare = Square(capFile, nextRank);
        final targetPiece = pieceAt(targetSquare);

        if (targetPiece != null && targetPiece.color == color.opposite) {
          if (nextRank == promoRank) {
            for (final promo in [PieceType.queen, PieceType.rook, PieceType.bishop, PieceType.knight]) {
              moves.add(Move(
                from: square,
                to: targetSquare,
                promotion: promo,
                capturedPiece: targetPiece,
              ));
            }
          } else {
            moves.add(Move(from: square, to: targetSquare, capturedPiece: targetPiece));
          }
        } else if (_enPassantTarget != null && targetSquare == _enPassantTarget) {
          final capturedPawn = pieceAtCoords(capFile, square.rank);
          moves.add(Move(
            from: square,
            to: targetSquare,
            isEnPassant: true,
            capturedPiece: capturedPawn,
          ));
        }
      }
    }
  }

  void _generateKnightMoves(Square square, PieceColor color, List<Move> moves) {
    final offsets = [
      [-2, -1], [-2, 1], [-1, -2], [-1, 2],
      [1, -2], [1, 2], [2, -1], [2, 1]
    ];
    for (final off in offsets) {
      final f = square.file + off[0];
      final r = square.rank + off[1];
      if (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final p = pieceAtCoords(f, r);
        if (p == null) {
          moves.add(Move(from: square, to: Square(f, r)));
        } else if (p.color == color.opposite) {
          moves.add(Move(from: square, to: Square(f, r), capturedPiece: p));
        }
      }
    }
  }

  void _generateRayMoves(Square square, PieceColor color, List<List<int>> dirs, List<Move> moves) {
    for (final dir in dirs) {
      int f = square.file + dir[0];
      int r = square.rank + dir[1];
      while (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final p = pieceAtCoords(f, r);
        if (p == null) {
          moves.add(Move(from: square, to: Square(f, r)));
        } else {
          if (p.color == color.opposite) {
            moves.add(Move(from: square, to: Square(f, r), capturedPiece: p));
          }
          break; // Stop at first piece encountered
        }
        f += dir[0];
        r += dir[1];
      }
    }
  }

  void _generateBishopMoves(Square square, PieceColor color, List<Move> moves) {
    _generateRayMoves(square, color, [
      [1, 1], [1, -1], [-1, 1], [-1, -1]
    ], moves);
  }

  void _generateRookMoves(Square square, PieceColor color, List<Move> moves) {
    _generateRayMoves(square, color, [
      [0, 1], [0, -1], [1, 0], [-1, 0]
    ], moves);
  }

  void _generateQueenMoves(Square square, PieceColor color, List<Move> moves) {
    _generateBishopMoves(square, color, moves);
    _generateRookMoves(square, color, moves);
  }

  void _generateKingMoves(Square square, PieceColor color, List<Move> moves) {
    for (int df = -1; df <= 1; df++) {
      for (int dr = -1; dr <= 1; dr++) {
        if (df == 0 && dr == 0) continue;
        final f = square.file + df;
        final r = square.rank + dr;
        if (f >= 0 && f < 8 && r >= 0 && r < 8) {
          final p = pieceAtCoords(f, r);
          if (p == null) {
            moves.add(Move(from: square, to: Square(f, r)));
          } else if (p.color == color.opposite) {
            moves.add(Move(from: square, to: Square(f, r), capturedPiece: p));
          }
        }
      }
    }

    // Castling pseudo-moves
    final rank = color == PieceColor.white ? 0 : 7;
    if (square.file == 4 && square.rank == rank) {
      final ksAllowed = color == PieceColor.white ? _whiteKingSide : _blackKingSide;
      final qsAllowed = color == PieceColor.white ? _whiteQueenSide : _blackQueenSide;

      // Kingside castle: squares f and g empty
      if (ksAllowed && pieceAtCoords(5, rank) == null && pieceAtCoords(6, rank) == null) {
        final rook = pieceAtCoords(7, rank);
        if (rook != null && rook.type == PieceType.rook && rook.color == color) {
          moves.add(Move(from: square, to: Square(6, rank), isCastle: true));
        }
      }

      // Queenside castle: squares b, c, d empty
      if (qsAllowed &&
          pieceAtCoords(1, rank) == null &&
          pieceAtCoords(2, rank) == null &&
          pieceAtCoords(3, rank) == null) {
        final rook = pieceAtCoords(0, rank);
        if (rook != null && rook.type == PieceType.rook && rook.color == color) {
          moves.add(Move(from: square, to: Square(2, rank), isCastle: true));
        }
      }
    }
  }

  void _applyMoveInternal(Move move) {
    final movingPiece = _board[move.from.index];
    if (movingPiece == null) return;

    _board[move.from.index] = null;

    if (move.isEnPassant) {
      // Remove captured pawn
      final capRank = move.from.rank;
      final capFile = move.to.file;
      _board[capRank * 8 + capFile] = null;
    } else if (move.isCastle) {
      final rank = move.to.rank;
      if (move.to.file == 6) {
        // Kingside: Rook moves from h to f
        final rook = _board[rank * 8 + 7];
        _board[rank * 8 + 7] = null;
        _board[rank * 8 + 5] = rook;
      } else if (move.to.file == 2) {
        // Queenside: Rook moves from a to d
        final rook = _board[rank * 8 + 0];
        _board[rank * 8 + 0] = null;
        _board[rank * 8 + 3] = rook;
      }
    }

    if (move.promotion != null) {
      _board[move.to.index] = ChessPiece(type: move.promotion!, color: movingPiece.color);
    } else {
      _board[move.to.index] = movingPiece;
    }
  }

  bool makeMove(Move move) {
    final legalMoves = generateLegalMoves();
    final matchingMove = legalMoves.cast<Move?>().firstWhere(
          (m) =>
              m!.from == move.from &&
              m.to == move.to &&
              (move.promotion == null || m.promotion == move.promotion),
          orElse: () => null,
        );

    if (matchingMove == null) {
      return false; // Illegal move!
    }

    // A new move invalidates previous redo history
    _redoSnapshots.clear();
    _redoMoves.clear();

    // Save snapshot before mutating engine state for undo support
    _snapshots.add(_EngineSnapshot(
      board: List<ChessPiece?>.from(_board),
      activeColor: _activeColor,
      whiteKingSide: _whiteKingSide,
      whiteQueenSide: _whiteQueenSide,
      blackKingSide: _blackKingSide,
      blackQueenSide: _blackQueenSide,
      enPassantTarget: _enPassantTarget,
      halfMoveClock: _halfMoveClock,
      fullMoveNumber: _fullMoveNumber,
      status: _status,
      winner: _winner,
    ));

    final piece = _board[matchingMove.from.index]!;
    final isCapture = matchingMove.capturedPiece != null || matchingMove.isEnPassant;
    final isPawnMove = piece.type == PieceType.pawn;

    // Update half-move clock
    if (isCapture || isPawnMove) {
      _halfMoveClock = 0;
    } else {
      _halfMoveClock++;
    }

    // Update castling rights if King or Rook moved
    if (piece.type == PieceType.king) {
      if (piece.color == PieceColor.white) {
        _whiteKingSide = false;
        _whiteQueenSide = false;
      } else {
        _blackKingSide = false;
        _blackQueenSide = false;
      }
    } else if (piece.type == PieceType.rook) {
      if (piece.color == PieceColor.white) {
        if (matchingMove.from == const Square(0, 0)) _whiteQueenSide = false;
        if (matchingMove.from == const Square(7, 0)) _whiteKingSide = false;
      } else {
        if (matchingMove.from == const Square(0, 7)) _blackQueenSide = false;
        if (matchingMove.from == const Square(7, 7)) _blackKingSide = false;
      }
    }

    // If opponent rook is captured in corner, revoke corresponding castling right
    if (matchingMove.to == const Square(0, 0)) _whiteQueenSide = false;
    if (matchingMove.to == const Square(7, 0)) _whiteKingSide = false;
    if (matchingMove.to == const Square(0, 7)) _blackQueenSide = false;
    if (matchingMove.to == const Square(7, 7)) _blackKingSide = false;

    // Set new en passant target if double pawn push
    if (isPawnMove && (matchingMove.to.rank - matchingMove.from.rank).abs() == 2) {
      final midRank = (matchingMove.from.rank + matchingMove.to.rank) ~/ 2;
      _enPassantTarget = Square(matchingMove.from.file, midRank);
    } else {
      _enPassantTarget = null;
    }

    // Apply move to board
    _applyMoveInternal(matchingMove);

    // Compute SAN (Standard Algebraic Notation)
    final san = _computeSan(matchingMove, piece, legalMoves);
    final recordedMove = matchingMove.copyWith(san: san);
    _moveHistory.add(recordedMove);

    // Switch active player
    if (_activeColor == PieceColor.black) {
      _fullMoveNumber++;
    }
    _activeColor = _activeColor.opposite;

    // Record position for threefold repetition
    _recordPosition();

    // Check game status
    _updateGameStatus();

    return true;
  }

  String _computeSan(Move move, ChessPiece piece, List<Move> allLegalMoves) {
    if (move.isCastle) {
      return move.to.file == 6 ? 'O-O' : 'O-O-O';
    }

    final buffer = StringBuffer();

    if (piece.type == PieceType.pawn) {
      if (move.isCapture) {
        buffer.write(move.from.algebraic[0]); // e.g. "e" in "exd5"
        buffer.write('x');
      }
      buffer.write(move.to.algebraic);
      if (move.promotion != null) {
        buffer.write('=${move.promotion!.name[0].toUpperCase()}');
      }
    } else {
      buffer.write(piece.notationLetter);

      // Disambiguation if multiple pieces of same type can reach target
      final ambiguous = allLegalMoves.where(
        (m) =>
            m.to == move.to &&
            m.from != move.from &&
            _board[m.from.index]?.type == piece.type &&
            _board[m.from.index]?.color == piece.color,
      ).toList();

      if (ambiguous.isNotEmpty) {
        final sameFile = ambiguous.any((m) => m.from.file == move.from.file);
        final sameRank = ambiguous.any((m) => m.from.rank == move.from.rank);
        if (!sameFile) {
          buffer.write(move.from.algebraic[0]); // file letter
        } else if (!sameRank) {
          buffer.write(move.from.algebraic[1]); // rank number
        } else {
          buffer.write(move.from.algebraic); // full square
        }
      }

      if (move.isCapture) {
        buffer.write('x');
      }
      buffer.write(move.to.algebraic);
    }

    // Check or Checkmate symbol
    final oppColor = piece.color.opposite;
    final inCheck = isKingInCheck(oppColor);
    if (inCheck) {
      // Temporarily check if opponent has legal moves
      final nextMoves = generateLegalMoves();
      if (nextMoves.isEmpty) {
        buffer.write('#');
      } else {
        buffer.write('+');
      }
    }

    return buffer.toString();
  }

  void _recordPosition() {
    final key = _generatePositionKey();
    _positionHistory[key] = (_positionHistory[key] ?? 0) + 1;
  }

  String _generatePositionKey() {
    final buffer = StringBuffer();
    for (int i = 0; i < 64; i++) {
      final p = _board[i];
      buffer.write(p == null ? '.' : p.fenChar);
    }
    buffer.write(' ${_activeColor.name[0]}');
    buffer.write(' ${_whiteKingSide ? 'K' : ''}${_whiteQueenSide ? 'Q' : ''}${_blackKingSide ? 'k' : ''}${_blackQueenSide ? 'q' : ''}');
    buffer.write(' ${_enPassantTarget?.algebraic ?? '-'}');
    return buffer.toString();
  }

  void _updateGameStatus() {
    final legalMoves = generateLegalMoves();
    final inCheck = isKingInCheck(_activeColor);

    if (legalMoves.isEmpty) {
      if (inCheck) {
        _status = GameStatus.checkmate;
        _winner = _activeColor.opposite;
      } else {
        _status = GameStatus.stalemate;
      }
      return;
    }

    if (inCheck) {
      _status = GameStatus.check;
    } else {
      _status = GameStatus.active;
    }

    // Check draw conditions
    if (_halfMoveClock >= 100) {
      _status = GameStatus.draw50MoveRule;
    } else if ((_positionHistory[_generatePositionKey()] ?? 0) >= 3) {
      _status = GameStatus.drawThreefoldRepetition;
    } else if (_isInsufficientMaterial()) {
      _status = GameStatus.drawInsufficientMaterial;
    }
  }

  bool _isInsufficientMaterial() {
    final pieces = <ChessPiece>[];
    Square? whiteBishopSquare;
    Square? blackBishopSquare;

    for (int i = 0; i < 64; i++) {
      final p = _board[i];
      if (p != null) {
        pieces.add(p);
        if (p.type == PieceType.bishop) {
          if (p.isWhite) whiteBishopSquare = Square.fromIndex(i);
          if (p.isBlack) blackBishopSquare = Square.fromIndex(i);
        }
      }
    }

    // 1. King vs King
    if (pieces.length == 2) return true;

    // 2. King + Knight vs King OR King + Bishop vs King
    if (pieces.length == 3) {
      return pieces.any((p) => p.type == PieceType.knight || p.type == PieceType.bishop);
    }

    // 3. King + Bishop vs King + Bishop with bishops on same color squares
    if (pieces.length == 4) {
      final whiteBishops = pieces.where((p) => p.isWhite && p.type == PieceType.bishop).length;
      final blackBishops = pieces.where((p) => p.isBlack && p.type == PieceType.bishop).length;
      if (whiteBishops == 1 && blackBishops == 1) {
        if (whiteBishopSquare != null && blackBishopSquare != null) {
          return whiteBishopSquare.isLightSquare == blackBishopSquare.isLightSquare;
        }
      }
    }

    return false;
  }

  void resign(PieceColor color) {
    if (!isGameOver) {
      _status = GameStatus.resigned;
      _winner = color.opposite;
    }
  }

  void agreeDraw() {
    if (!isGameOver) {
      _status = GameStatus.drawAgreed;
    }
  }

  String get fen {
    final buffer = StringBuffer();
    // 1. Board ranks 8 down to 1 (rank 7 down to 0)
    for (int r = 7; r >= 0; r--) {
      int emptyCount = 0;
      for (int f = 0; f < 8; f++) {
        final p = pieceAtCoords(f, r);
        if (p == null) {
          emptyCount++;
        } else {
          if (emptyCount > 0) {
            buffer.write(emptyCount);
            emptyCount = 0;
          }
          buffer.write(p.fenChar);
        }
      }
      if (emptyCount > 0) {
        buffer.write(emptyCount);
      }
      if (r > 0) buffer.write('/');
    }

    // 2. Active color
    buffer.write(' ${_activeColor == PieceColor.white ? 'w' : 'b'} ');

    // 3. Castling
    final castling = StringBuffer();
    if (_whiteKingSide) castling.write('K');
    if (_whiteQueenSide) castling.write('Q');
    if (_blackKingSide) castling.write('k');
    if (_blackQueenSide) castling.write('q');
    buffer.write(castling.isEmpty ? '-' : castling.toString());

    // 4. En passant
    buffer.write(' ${_enPassantTarget?.algebraic ?? '-'} ');

    // 5. Half-move clock and full move number
    buffer.write('$_halfMoveClock $_fullMoveNumber');

    return buffer.toString();
  }

  void loadFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    if (parts.length < 4) {
      throw ArgumentError('Invalid FEN format: $fen');
    }

    _board = List<ChessPiece?>.filled(64, null);
    final ranks = parts[0].split('/');
    if (ranks.length != 8) throw ArgumentError('Invalid ranks in FEN');

    for (int r = 7; r >= 0; r--) {
      final rankStr = ranks[7 - r];
      int f = 0;
      for (int i = 0; i < rankStr.length; i++) {
        final char = rankStr[i];
        final num = int.tryParse(char);
        if (num != null) {
          f += num;
        } else {
          _board[r * 8 + f] = ChessPiece.fromFenChar(char);
          f++;
        }
      }
    }

    _activeColor = parts[1] == 'w' ? PieceColor.white : PieceColor.black;

    _whiteKingSide = parts[2].contains('K');
    _whiteQueenSide = parts[2].contains('Q');
    _blackKingSide = parts[2].contains('k');
    _blackQueenSide = parts[2].contains('q');

    _enPassantTarget = parts[3] != '-' ? Square.fromAlgebraic(parts[3]) : null;
    _halfMoveClock = parts.length > 4 ? int.parse(parts[4]) : 0;
    _fullMoveNumber = parts.length > 5 ? int.parse(parts[5]) : 1;

    _moveHistory.clear();
    _positionHistory.clear();
    _snapshots.clear();
    _redoSnapshots.clear();
    _redoMoves.clear();
    _winner = null;
    _status = GameStatus.active;
    _recordPosition();
    _updateGameStatus();
  }

  Move? undo() {
    if (!canUndo) return null;

    final currentKey = _generatePositionKey();
    if (_positionHistory.containsKey(currentKey)) {
      if (_positionHistory[currentKey]! <= 1) {
        _positionHistory.remove(currentKey);
      } else {
        _positionHistory[currentKey] = _positionHistory[currentKey]! - 1;
      }
    }

    final undoneMove = _moveHistory.removeLast();
    final snapshot = _snapshots.removeLast();

    // Push current forward position to redo stack
    _redoSnapshots.add(_EngineSnapshot(
      board: List<ChessPiece?>.from(_board),
      activeColor: _activeColor,
      whiteKingSide: _whiteKingSide,
      whiteQueenSide: _whiteQueenSide,
      blackKingSide: _blackKingSide,
      blackQueenSide: _blackQueenSide,
      enPassantTarget: _enPassantTarget,
      halfMoveClock: _halfMoveClock,
      fullMoveNumber: _fullMoveNumber,
      status: _status,
      winner: _winner,
    ));
    _redoMoves.add(undoneMove);

    _board = List<ChessPiece?>.from(snapshot.board);
    _activeColor = snapshot.activeColor;
    _whiteKingSide = snapshot.whiteKingSide;
    _whiteQueenSide = snapshot.whiteQueenSide;
    _blackKingSide = snapshot.blackKingSide;
    _blackQueenSide = snapshot.blackQueenSide;
    _enPassantTarget = snapshot.enPassantTarget;
    _halfMoveClock = snapshot.halfMoveClock;
    _fullMoveNumber = snapshot.fullMoveNumber;
    _status = snapshot.status;
    _winner = snapshot.winner;

    return undoneMove;
  }

  Move? redo() {
    if (!canRedo) return null;

    final forwardSnapshot = _redoSnapshots.removeLast();
    final redoneMove = _redoMoves.removeLast();

    // Push backward state for undo
    _snapshots.add(_EngineSnapshot(
      board: List<ChessPiece?>.from(_board),
      activeColor: _activeColor,
      whiteKingSide: _whiteKingSide,
      whiteQueenSide: _whiteQueenSide,
      blackKingSide: _blackKingSide,
      blackQueenSide: _blackQueenSide,
      enPassantTarget: _enPassantTarget,
      halfMoveClock: _halfMoveClock,
      fullMoveNumber: _fullMoveNumber,
      status: _status,
      winner: _winner,
    ));
    _moveHistory.add(redoneMove);

    _board = List<ChessPiece?>.from(forwardSnapshot.board);
    _activeColor = forwardSnapshot.activeColor;
    _whiteKingSide = forwardSnapshot.whiteKingSide;
    _whiteQueenSide = forwardSnapshot.whiteQueenSide;
    _blackKingSide = forwardSnapshot.blackKingSide;
    _blackQueenSide = forwardSnapshot.blackQueenSide;
    _enPassantTarget = forwardSnapshot.enPassantTarget;
    _halfMoveClock = forwardSnapshot.halfMoveClock;
    _fullMoveNumber = forwardSnapshot.fullMoveNumber;
    _status = forwardSnapshot.status;
    _winner = forwardSnapshot.winner;

    _recordPosition();

    return redoneMove;
  }

  ChessEngine clone() {
    final cloned = ChessEngine();
    cloned._board = List<ChessPiece?>.from(_board);
    cloned._activeColor = _activeColor;
    cloned._whiteKingSide = _whiteKingSide;
    cloned._whiteQueenSide = _whiteQueenSide;
    cloned._blackKingSide = _blackKingSide;
    cloned._blackQueenSide = _blackQueenSide;
    cloned._enPassantTarget = _enPassantTarget;
    cloned._halfMoveClock = _halfMoveClock;
    cloned._fullMoveNumber = _fullMoveNumber;
    cloned._status = _status;
    cloned._winner = _winner;
    return cloned;
  }
}
