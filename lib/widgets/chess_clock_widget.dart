import 'package:flutter/material.dart';
import '../engine/chess_piece.dart';
import 'piece_widget.dart';

class ChessClockWidget extends StatelessWidget {
  final String playerName;
  final PieceColor playerColor;
  final int secondsRemaining;
  final bool isActive;
  final List<ChessPiece> capturedPieces;
  final int materialAdvantage;
  final bool isTop;
  final bool showTimer;

  /// Slimmer card for short screens, so the board gets more room.
  final bool compact;

  const ChessClockWidget({
    super.key,
    required this.playerName,
    required this.playerColor,
    required this.secondsRemaining,
    required this.isActive,
    this.capturedPieces = const [],
    this.materialAdvantage = 0,
    this.isTop = false,
    this.showTimer = true,
    this.compact = false,
  });

  String _formatTime(int totalSeconds) {
    if (totalSeconds <= 0) return '∞';
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isLowTime = showTimer && secondsRemaining <= 30 && secondsRemaining > 0;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: compact ? 10 : 16, vertical: compact ? 3 : 6),
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: compact ? 6 : 10),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF2B323D) : const Color(0xFF1E232B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive
              ? (isLowTime ? const Color(0xFFEB3B5A) : const Color(0xFF45AAF2))
              : const Color(0xFF333B48),
          width: isActive ? 2 : 1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: (isLowTime ? const Color(0xFFEB3B5A) : const Color(0xFF45AAF2))
                      .withValues(alpha: 0.2),
                  blurRadius: 8,
                  spreadRadius: 1,
                )
              ]
            : [],
      ),
      child: Row(
        children: [
          // Player avatar / piece indicator
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: playerColor == PieceColor.white
                  ? const Color(0xFFE0E0E0)
                  : const Color(0xFF262626),
              border: Border.all(
                color: playerColor == PieceColor.white
                    ? const Color(0xFF888888)
                    : const Color(0xFF555555),
                width: 1.5,
              ),
            ),
            child: Center(
              child: PieceWidget(
                piece: ChessPiece(type: PieceType.king, color: playerColor),
                size: 26,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Name and captured pieces
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  playerName,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    // Captured pieces mini display
                    Flexible(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: capturedPieces.take(8).map((p) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 1),
                              child: PieceWidget(piece: p, size: 18),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    if (materialAdvantage > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          '+$materialAdvantage',
                          style: const TextStyle(
                            color: Color(0xFF2ED573),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Digital Timer (only shown when timer is enabled)
          if (showTimer)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isLowTime ? const Color(0xFFEB3B5A) : const Color(0xFF161A20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isActive ? Colors.white24 : Colors.transparent,
                ),
              ),
              child: Text(
                _formatTime(secondsRemaining),
                style: TextStyle(
                  fontFamily: 'Courier',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isLowTime ? Colors.white : (isActive ? Colors.white : Colors.white70),
                  letterSpacing: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
