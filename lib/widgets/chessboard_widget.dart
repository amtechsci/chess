import 'package:flutter/material.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../engine/board_position.dart';
import '../models/board_theme.dart';
import 'piece_widget.dart';

/// How long a piece takes to slide to its new square.
const Duration kPieceMoveDuration = Duration(milliseconds: 190);

class ChessboardWidget extends StatefulWidget {
  final ChessEngine engine;
  final BoardThemeData theme;
  final bool isFlipped; // True if viewing from Black's perspective
  final Square? selectedSquare;
  final List<Move> legalMovesForSelected;
  final Move? lastMove;
  final Square? mistakeSquare;
  final void Function(Square square) onSquareTapped;
  final void Function(Square from, Square to)? onPieceDropped;

  const ChessboardWidget({
    super.key,
    required this.engine,
    required this.theme,
    this.isFlipped = false,
    required this.selectedSquare,
    required this.legalMovesForSelected,
    this.lastMove,
    this.mistakeSquare,
    required this.onSquareTapped,
    this.onPieceDropped,
  });

  @override
  State<ChessboardWidget> createState() => _ChessboardWidgetState();
}

/// One piece sliding from one square to another.
class _Slide {
  final Square from;
  final Square to;
  const _Slide(this.from, this.to);
}

class _ChessboardWidgetState extends State<ChessboardWidget> {
  int _seenHistoryLength = 0;
  List<_Slide> _slides = const [];
  int _slideId = 0;
  Square? _droppedOn;

  @override
  void initState() {
    super.initState();
    _seenHistoryLength = widget.engine.moveHistory.length;
  }

  @override
  void didUpdateWidget(covariant ChessboardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final length = widget.engine.moveHistory.length;
    final move = widget.lastMove;

    // Animate only a move that was just played (not undo, redo jumps or resets).
    if (length == _seenHistoryLength + 1 && move != null) {
      final draggedThere = _droppedOn == move.to;
      final slides = <_Slide>[];
      if (!draggedThere) slides.add(_Slide(move.from, move.to));
      if (move.isCastle) {
        final rank = move.from.rank;
        final kingSide = move.to.file > move.from.file;
        slides.add(_Slide(Square(kingSide ? 7 : 0, rank), Square(kingSide ? 5 : 3, rank)));
      }
      _slides = slides;
      _slideId++;
    } else if (length != _seenHistoryLength) {
      _slides = const [];
    }
    _droppedOn = null;
    _seenHistoryLength = length;
  }

  Offset _offsetOf(Square square, double squareSize) {
    final col = widget.isFlipped ? 7 - square.file : square.file;
    final row = widget.isFlipped ? square.rank : 7 - square.rank;
    return Offset(col * squareSize, row * squareSize);
  }

  bool _isSliding(Square square) => _slides.any((s) => s.to == square);

  void _onSlidesDone(int id) {
    if (!mounted || id != _slideId) return;
    setState(() => _slides = const []);
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        final squareSize = boardSize / 8;
        final labelSize = (squareSize * 0.21).clamp(9.0, 15.0);

        final checkedKingSquare = engine.status == GameStatus.check ||
                engine.status == GameStatus.checkmate
            ? engine.findKing(engine.activeColor)
            : null;

        final squares = <Widget>[];
        for (var index = 0; index < 64; index++) {
          final row = index ~/ 8;
          final col = index % 8;
          final file = widget.isFlipped ? (7 - col) : col;
          final rank = widget.isFlipped ? row : (7 - row);
          final square = Square(file, rank);

          squares.add(Positioned(
            left: col * squareSize,
            top: row * squareSize,
            width: squareSize,
            height: squareSize,
            child: _buildSquare(
              square: square,
              squareSize: squareSize,
              labelSize: labelSize,
              isCheckedKing: checkedKingSquare == square,
            ),
          ));
        }

        // Pieces sliding to their new squares sit above the board so they are
        // never hidden behind a neighbouring square.
        final sliding = <Widget>[];
        for (final slide in _slides) {
          final piece = engine.pieceAt(slide.to);
          if (piece == null) continue;
          final begin = _offsetOf(slide.from, squareSize);
          final end = _offsetOf(slide.to, squareSize);
          sliding.add(TweenAnimationBuilder<Offset>(
            key: ValueKey('slide-$_slideId-${slide.to.file}-${slide.to.rank}'),
            tween: Tween(begin: begin, end: end),
            duration: kPieceMoveDuration,
            curve: Curves.easeOutCubic,
            onEnd: () => _onSlidesDone(_slideId),
            builder: (context, offset, child) => Positioned(
              left: offset.dx,
              top: offset.dy,
              width: squareSize,
              height: squareSize,
              child: child!,
            ),
            child: IgnorePointer(
              child: Center(child: PieceWidget(piece: piece, size: squareSize * 0.9)),
            ),
          ));
        }

        return Center(
          child: Container(
            width: boardSize,
            height: boardSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              clipBehavior: Clip.none,
              children: [...squares, ...sliding],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSquare({
    required Square square,
    required double squareSize,
    required double labelSize,
    required bool isCheckedKing,
  }) {
    final engine = widget.engine;
    final theme = widget.theme;
    final piece = engine.pieceAt(square);
    final isLight = square.isLightSquare;

    final isSelected = widget.selectedSquare == square;
    final lastMove = widget.lastMove;
    final isLastMoveSquare = lastMove?.from == square || lastMove?.to == square;
    final isMistakeSquare = widget.mistakeSquare == square;

    Move? matchingMove;
    for (final m in widget.legalMovesForSelected) {
      if (m.to == square) {
        matchingMove = m;
        break;
      }
    }
    final isLegalTarget = matchingMove != null;
    final isCaptureTarget = isLegalTarget && (piece != null || matchingMove.isEnPassant);

    final baseColor = isLight ? theme.lightSquareColor : theme.darkSquareColor;
    Color squareColor = baseColor;
    if (isMistakeSquare) {
      squareColor = Color.alphaBlend(const Color(0xFFFF4757).withValues(alpha: 0.35), squareColor);
    } else if (isSelected) {
      squareColor = Color.alphaBlend(theme.selectedSquareColor, baseColor);
    } else if (isLastMoveSquare) {
      squareColor = Color.alphaBlend(theme.lastMoveColor, squareColor);
    }

    final labelColor = isLight ? theme.darkSquareColor : theme.lightSquareColor;
    final showFileLabel = widget.isFlipped ? (square.rank == 7) : (square.rank == 0);
    final showRankLabel = widget.isFlipped ? (square.file == 7) : (square.file == 0);
    final hidePiece = piece == null || _isSliding(square);

    return DragTarget<Square>(
      onWillAcceptWithDetails: (details) {
        final moves = engine.getLegalMovesForSquare(details.data);
        return moves.any((m) => m.to == square);
      },
      onAcceptWithDetails: (details) {
        _droppedOn = square;
        widget.onPieceDropped?.call(details.data, square);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onSquareTapped(square),
          child: Container(
            color: squareColor,
            child: Stack(
              children: [
                // King in check: a red glow under the king.
                if (isCheckedKing)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            theme.checkColor.withValues(alpha: 1.0),
                            theme.checkColor.withValues(alpha: 0.55),
                            theme.checkColor.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ),

                if (showRankLabel)
                  Positioned(
                    top: squareSize * 0.03,
                    left: squareSize * 0.05,
                    child: Text(
                      '${square.rank + 1}',
                      style: TextStyle(
                        fontSize: labelSize,
                        height: 1.0,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                  ),

                if (showFileLabel)
                  Positioned(
                    bottom: squareSize * 0.03,
                    right: squareSize * 0.06,
                    child: Text(
                      Square(square.file, 0).algebraic[0],
                      style: TextStyle(
                        fontSize: labelSize,
                        height: 1.0,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                  ),

                if (isMistakeSquare)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFFF4757), width: squareSize * 0.05),
                      ),
                    ),
                  ),

                // Square under a dragged piece that can be moved to.
                if (isHovered)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.75),
                          width: squareSize * 0.05,
                        ),
                      ),
                    ),
                  ),

                if (!hidePiece)
                  Center(child: _buildDraggablePiece(square, piece, squareSize)),

                // Legal move marker: dot for an empty square, ring for a capture.
                if (isLegalTarget)
                  IgnorePointer(
                    child: Center(
                      child: isCaptureTarget
                          ? Container(
                              width: squareSize * 0.92,
                              height: squareSize * 0.92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.validMoveDotColor,
                                  width: squareSize * 0.08,
                                ),
                              ),
                            )
                          : Container(
                              width: squareSize * 0.3,
                              height: squareSize * 0.3,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.validMoveDotColor,
                              ),
                            ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDraggablePiece(Square square, ChessPiece piece, double squareSize) {
    final pieceSize = squareSize * 0.9;
    final dragSize = squareSize * 1.35;
    return Draggable<Square>(
      data: square,
      // Keep the dragged piece centred above the finger so it stays visible.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Transform.translate(
          offset: Offset(-dragSize / 2, -dragSize * 0.8),
          child: PieceWidget(piece: piece, size: dragSize),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: PieceWidget(piece: piece, size: pieceSize, showShadow: false),
      ),
      child: PieceWidget(piece: piece, size: pieceSize),
    );
  }
}
