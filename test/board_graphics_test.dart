import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_app/engine/board_position.dart';
import 'package:chess_app/engine/chess_engine.dart';
import 'package:chess_app/engine/chess_piece.dart';
import 'package:chess_app/models/board_theme.dart';
import 'package:chess_app/widgets/chessboard_widget.dart';
import 'package:chess_app/widgets/piece_widget.dart';

/// Hosts a board whose engine and last move the test controls.
class _BoardHost extends StatefulWidget {
  final ChessEngine engine;
  const _BoardHost({super.key, required this.engine});

  @override
  State<_BoardHost> createState() => _BoardHostState();
}

class _BoardHostState extends State<_BoardHost> {
  void play(Move move) {
    widget.engine.makeMove(move);
    setState(() {});
  }

  void undo() {
    widget.engine.undo();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.engine.moveHistory;
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 400,
          child: ChessboardWidget(
            engine: widget.engine,
            theme: BoardThemeData.emeraldGreen,
            selectedSquare: null,
            legalMovesForSelected: const [],
            lastMove: history.isNotEmpty ? history.last : null,
            onSquareTapped: (_) {},
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('All 12 pieces paint without errors at small and large sizes', (tester) async {
    final pieces = [
      for (final color in PieceColor.values)
        for (final type in PieceType.values) ChessPiece(type: type, color: color),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Wrap(
          children: [
            for (final p in pieces) PieceWidget(piece: p, size: 14),
            for (final p in pieces) PieceWidget(piece: p, size: 96),
          ],
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(PieceWidget), findsNWidgets(24));
  });

  testWidgets('A played move slides the piece, then it settles on its square', (tester) async {
    final key = GlobalKey<_BoardHostState>();
    final engine = ChessEngine();
    await tester.pumpWidget(_BoardHost(key: key, engine: engine));
    expect(find.byType(PieceWidget), findsNWidgets(32));

    key.currentState!.play(const Move(from: Square(4, 1), to: Square(4, 3))); // e4
    await tester.pump();

    // Mid-slide: the pawn is drawn once, in the moving layer above the board.
    expect(find.byType(TweenAnimationBuilder<Offset>), findsOneWidget);
    expect(find.byType(PieceWidget), findsNWidgets(32));

    await tester.pump(kPieceMoveDuration + const Duration(milliseconds: 50));
    expect(find.byType(TweenAnimationBuilder<Offset>), findsNothing);
    expect(find.byType(PieceWidget), findsNWidgets(32));
  });

  testWidgets('Castling slides both the king and the rook', (tester) async {
    final key = GlobalKey<_BoardHostState>();
    final engine = ChessEngine();
    engine.loadFen('r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1');
    await tester.pumpWidget(_BoardHost(key: key, engine: engine));

    final castle = engine
        .getLegalMovesForSquare(const Square(4, 0))
        .firstWhere((m) => m.to == const Square(6, 0));
    key.currentState!.play(castle);
    await tester.pump();
    expect(find.byType(TweenAnimationBuilder<Offset>), findsNWidgets(2));

    await tester.pump(kPieceMoveDuration + const Duration(milliseconds: 50));
    expect(find.byType(TweenAnimationBuilder<Offset>), findsNothing);
  });

  testWidgets('Undo does not replay a slide', (tester) async {
    final key = GlobalKey<_BoardHostState>();
    final engine = ChessEngine();
    await tester.pumpWidget(_BoardHost(key: key, engine: engine));
    key.currentState!.play(const Move(from: Square(4, 1), to: Square(4, 3)));
    await tester.pump(kPieceMoveDuration + const Duration(milliseconds: 50));

    key.currentState!.undo();
    await tester.pump();
    expect(find.byType(TweenAnimationBuilder<Offset>), findsNothing);
  });
}
