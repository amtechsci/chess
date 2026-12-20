import 'package:flutter_test/flutter_test.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/engine/board_position.dart';
import 'package:chess_app/engine/chess_engine.dart';

void main() {
  group('ChessEngine Core Rules', () {
    test('Initial Position has 20 legal moves for White', () {
      final engine = ChessEngine();
      final moves = engine.generateLegalMoves();
      expect(moves.length, 20); // 8*2 pawn moves + 2*2 knight moves
      expect(engine.status, GameStatus.active);
      expect(engine.isGameOver, false);
    });

    test("Scholar's Mate leads to Checkmate and White win", () {
      final engine = ChessEngine();
      // 1. e4 e5
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('e2'), to: Square.fromAlgebraic('e4'))), true);
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('e7'), to: Square.fromAlgebraic('e5'))), true);

      // 2. Qh5 Nc6
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('d1'), to: Square.fromAlgebraic('h5'))), true);
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('b8'), to: Square.fromAlgebraic('c6'))), true);

      // 3. Bc4 Nf6
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('f1'), to: Square.fromAlgebraic('c4'))), true);
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('g8'), to: Square.fromAlgebraic('f6'))), true);

      // 4. Qxf7#
      expect(engine.makeMove(Move(from: Square.fromAlgebraic('h5'), to: Square.fromAlgebraic('f7'))), true);

      expect(engine.status, GameStatus.checkmate);
      expect(engine.winner, PieceColor.white);
      expect(engine.isGameOver, true);
      expect(engine.generateLegalMoves().isEmpty, true);
    });

    test('En Passant capture works correctly', () {
      final engine = ChessEngine();
      // 1. e4 a6
      engine.makeMove(Move(from: Square.fromAlgebraic('e2'), to: Square.fromAlgebraic('e4')));
      engine.makeMove(Move(from: Square.fromAlgebraic('a7'), to: Square.fromAlgebraic('a6')));

      // 2. e5 d5 (Black pushes pawn 2 squares adjacent to White's e5 pawn)
      engine.makeMove(Move(from: Square.fromAlgebraic('e4'), to: Square.fromAlgebraic('e5')));
      engine.makeMove(Move(from: Square.fromAlgebraic('d7'), to: Square.fromAlgebraic('d5')));

      expect(engine.enPassantTarget, Square.fromAlgebraic('d6'));

      // 3. exd6 (En Passant capture)
      final epMove = Move(
        from: Square.fromAlgebraic('e5'),
        to: Square.fromAlgebraic('d6'),
        isEnPassant: true,
      );

      final legalMoves = engine.generateLegalMoves();
      final canCaptureEp = legalMoves.any((m) => m.from == epMove.from && m.to == epMove.to);
      expect(canCaptureEp, true);

      expect(engine.makeMove(epMove), true);
      // The d5 pawn must now be gone!
      expect(engine.pieceAt(Square.fromAlgebraic('d5')), isNull);
      expect(engine.pieceAt(Square.fromAlgebraic('d6'))?.type, PieceType.pawn);
      expect(engine.pieceAt(Square.fromAlgebraic('d6'))?.color, PieceColor.white);
    });

    test('Castling Kingside and Queenside work when unobstructed', () {
      final engine = ChessEngine();
      // Setup position for Kingside castling: clear f1, g1
      // 1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. O-O
      engine.makeMove(Move(from: Square.fromAlgebraic('e2'), to: Square.fromAlgebraic('e4')));
      engine.makeMove(Move(from: Square.fromAlgebraic('e7'), to: Square.fromAlgebraic('e5')));
      engine.makeMove(Move(from: Square.fromAlgebraic('g1'), to: Square.fromAlgebraic('f3')));
      engine.makeMove(Move(from: Square.fromAlgebraic('b8'), to: Square.fromAlgebraic('c6')));
      engine.makeMove(Move(from: Square.fromAlgebraic('f1'), to: Square.fromAlgebraic('c4')));
      engine.makeMove(Move(from: Square.fromAlgebraic('f8'), to: Square.fromAlgebraic('c5')));

      // White castles kingside: e1 -> g1
      final castleMove = Move(
        from: Square.fromAlgebraic('e1'),
        to: Square.fromAlgebraic('g1'),
        isCastle: true,
      );
      expect(engine.makeMove(castleMove), true);

      // Verify King is at g1 and Rook is at f1
      expect(engine.pieceAt(Square.fromAlgebraic('g1'))?.type, PieceType.king);
      expect(engine.pieceAt(Square.fromAlgebraic('f1'))?.type, PieceType.rook);
      expect(engine.pieceAt(Square.fromAlgebraic('e1')), isNull);
      expect(engine.pieceAt(Square.fromAlgebraic('h1')), isNull);
      expect(engine.whiteKingSide, false);
      expect(engine.whiteQueenSide, false);
    });

    test('Pawn promotion transforms into selected piece', () {
      final engine = ChessEngine();
      // Load a FEN where white pawn is on e7 ready to promote on e8
      // 8/4P3/8/8/8/8/8/k6K w - - 0 1
      engine.loadFen('8/4P3/8/8/8/8/8/k6K w - - 0 1');

      final promoMove = Move(
        from: Square.fromAlgebraic('e7'),
        to: Square.fromAlgebraic('e8'),
        promotion: PieceType.queen,
      );

      expect(engine.makeMove(promoMove), true);
      expect(engine.pieceAt(Square.fromAlgebraic('e8'))?.type, PieceType.queen);
      expect(engine.pieceAt(Square.fromAlgebraic('e8'))?.color, PieceColor.white);
      expect(engine.pieceAt(Square.fromAlgebraic('e7')), isNull);
    });

    test('Stalemate detection when no legal moves and not in check', () {
      final engine = ChessEngine();
      // Famous stalemate FEN: Black king at a8, White king at c7, White queen at c8 (check) or c6
      // Standard stalemate: White King at c7, White Pawn at a7, Black King at a8. Black to move.
      // 7k/P7/2K5/8/8/8/8/8 b - - 0 1 (Black King at h8 not a8)
      // Correct stalemate position: k7/8/1K6/8/8/8/8/8 b - - 0 1 (only king, not stalemate yet)
      // Position: 7k/5Q2/6K1/8/8/8/8/8 b - - 0 1
      // Black king is on h8. White queen is on f7. White king is on g6.
      // Black is to move. White Queen controls g8, h7, g7. White King controls g7, h7.
      // Black king on h8 has no legal moves and is NOT in check!
      engine.loadFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');

      expect(engine.isKingInCheck(PieceColor.black), false);
      expect(engine.generateLegalMoves().isEmpty, true);
      expect(engine.status, GameStatus.stalemate);
      expect(engine.isGameOver, true);
      expect(engine.winner, isNull);
    });

    test('Insufficient material draws', () {
      final engine = ChessEngine();
      // King vs King
      engine.loadFen('8/8/4k3/8/8/4K3/8/8 w - - 0 1');
      expect(engine.status, GameStatus.drawInsufficientMaterial);

      // King + Knight vs King
      final engine2 = ChessEngine();
      engine2.loadFen('8/8/4k3/8/8/4KN2/8/8 w - - 0 1');
      expect(engine2.status, GameStatus.drawInsufficientMaterial);

      // King + Bishop vs King
      final engine3 = ChessEngine();
      engine3.loadFen('8/8/4k3/8/8/4KB2/8/8 w - - 0 1');
      expect(engine3.status, GameStatus.drawInsufficientMaterial);
    });
  });
}
