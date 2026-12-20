import 'package:flutter/material.dart';
import '../engine/chess_engine.dart';
import '../engine/board_position.dart';
import '../models/board_theme.dart';
import 'piece_widget.dart';

class ChessboardWidget extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        final squareSize = boardSize / 8;

        final checkedKingSquare = engine.status == GameStatus.check ||
                engine.status == GameStatus.checkmate
            ? engine.findKing(engine.activeColor)
            : null;

        return Center(
          child: Container(
            width: boardSize,
            height: boardSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                )
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
              ),
              itemCount: 64,
              itemBuilder: (context, index) {
                // Map grid index (0 to 63) to Square based on orientation
                final row = index ~/ 8;
                final col = index % 8;

                final file = isFlipped ? (7 - col) : col;
                final rank = isFlipped ? row : (7 - row);
                final square = Square(file, rank);

                final piece = engine.pieceAt(square);
                final isLight = square.isLightSquare;

                // Move and selection states
                final isSelected = selectedSquare == square;
                final isLastMoveSource = lastMove?.from == square;
                final isLastMoveTarget = lastMove?.to == square;
                final isCheckedKing = checkedKingSquare == square;
                final isMistakeSquare = mistakeSquare == square;

                final matchingMove = legalMovesForSelected.cast<Move?>().firstWhere(
                      (m) => m!.to == square,
                      orElse: () => null,
                    );
                final isLegalTarget = matchingMove != null;
                final isCaptureTarget = isLegalTarget && (piece != null || matchingMove.isEnPassant);

                // Determine background color
                Color squareColor = isLight ? theme.lightSquareColor : theme.darkSquareColor;
                if (isCheckedKing) {
                  squareColor = theme.checkColor;
                } else if (isMistakeSquare) {
                  squareColor = Color.alphaBlend(const Color(0xFFFF4757).withValues(alpha: 0.35), squareColor);
                } else if (isSelected) {
                  squareColor = theme.selectedSquareColor;
                } else if (isLastMoveSource || isLastMoveTarget) {
                  squareColor = Color.alphaBlend(theme.lastMoveColor, squareColor);
                }

                // Coordinate label flags
                final showFileLabel = isFlipped ? (rank == 7) : (rank == 0);
                final showRankLabel = isFlipped ? (file == 7) : (file == 0);

                return DragTarget<Square>(
                  onWillAcceptWithDetails: (details) {
                    final fromSquare = details.data;
                    final moves = engine.getLegalMovesForSquare(fromSquare);
                    return moves.any((m) => m.to == square);
                  },
                  onAcceptWithDetails: (details) {
                    final fromSquare = details.data;
                    if (onPieceDropped != null) {
                      onPieceDropped!(fromSquare, square);
                    }
                  },
                  builder: (context, candidateData, rejectedData) {
                    return GestureDetector(
                      onTap: () => onSquareTapped(square),
                      child: Container(
                        color: squareColor,
                        child: Stack(
                          children: [
                            // Coordinate label: Rank (top-left)
                            if (showRankLabel)
                              Positioned(
                                top: 2,
                                left: 3,
                                child: Text(
                                  '${rank + 1}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isLight ? theme.darkSquareColor : theme.lightSquareColor,
                                  ),
                                ),
                              ),

                            // Coordinate label: File (bottom-right)
                            if (showFileLabel)
                              Positioned(
                                bottom: 1,
                                right: 3,
                                child: Text(
                                  Square(file, 0).algebraic[0],
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isLight ? theme.darkSquareColor : theme.lightSquareColor,
                                  ),
                                ),
                              ),

                            // Mistake alert border
                            if (isMistakeSquare)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: const Color(0xFFFF4757), width: 2.5),
                                  ),
                                ),
                              ),

                            // Piece or drag target
                            if (piece != null)
                              Center(
                                child: Draggable<Square>(
                                  data: square,
                                  feedback: Material(
                                    color: Colors.transparent,
                                    child: PieceWidget(piece: piece, size: squareSize * 1.15),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.3,
                                    child: PieceWidget(piece: piece, size: squareSize * 0.85),
                                  ),
                                  child: PieceWidget(piece: piece, size: squareSize * 0.85),
                                ),
                              ),

                            // Legal move indicator: dot for vacant, ring for capture
                            if (isLegalTarget)
                              Center(
                                child: isCaptureTarget
                                    ? Container(
                                        width: squareSize * 0.85,
                                        height: squareSize * 0.85,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: theme.validMoveDotColor,
                                            width: squareSize * 0.08,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        width: squareSize * 0.28,
                                        height: squareSize * 0.28,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: theme.validMoveDotColor,
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
