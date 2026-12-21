import 'package:flutter/material.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../models/user_profile.dart';

class GameOverDialog extends StatelessWidget {
  final GameStatus status;
  final PieceColor? winner;
  final PieceColor? playerColor;
  final VoidCallback onRematch;
  final VoidCallback onHome;
  final VoidCallback? onUndo;
  final String? detail;
  final bool serverRated;

  /// Set for unrated games played only on this phone (vs the bot, pass and
  /// play): shows what they actually paid, and no rating change.
  final PracticeReward? practiceReward;

  const GameOverDialog({
    super.key,
    required this.status,
    required this.winner,
    this.playerColor,
    required this.onRematch,
    required this.onHome,
    this.onUndo,
    this.detail,
    this.serverRated = false,
    this.practiceReward,
  });

  String get _coinsLabel {
    final practice = practiceReward;
    if (practice != null) return '+${practice.coins}';
    return _isPlayerWinner ? '+100' : (_isDraw ? '+30' : '+10');
  }

  String get _xpLabel {
    final practice = practiceReward;
    if (practice != null) return '+${practice.xp} XP';
    return _isPlayerWinner ? '+80 XP' : (_isDraw ? '+30 XP' : '+15 XP');
  }

  String get _ratingLabel {
    if (practiceReward != null) return 'Unrated';
    return serverRated ? 'ELO rated' : (_isPlayerWinner ? '+15 ELO' : (_isDraw ? '+0 ELO' : '-15 ELO'));
  }

  bool get _isPlayerWinner => playerColor != null && winner == playerColor;
  bool get _isDraw => winner == null;

  String get _title {
    if (playerColor != null) {
      if (_isPlayerWinner) return 'Victory! 🎉';
      if (_isDraw) return 'Draw Game';
      return 'Defeat';
    }

    switch (status) {
      case GameStatus.checkmate:
        return 'Checkmate!';
      case GameStatus.stalemate:
        return 'Stalemate!';
      case GameStatus.draw50MoveRule:
        return 'Draw (50-Move Rule)';
      case GameStatus.drawThreefoldRepetition:
        return 'Draw (Threefold Repetition)';
      case GameStatus.drawInsufficientMaterial:
        return 'Draw (Insufficient Material)';
      case GameStatus.drawAgreed:
        return 'Draw Agreed';
      case GameStatus.resigned:
        return 'Resignation';
      default:
        return 'Game Over';
    }
  }

  String get _subtitle {
    if (detail != null && detail!.isNotEmpty) return detail!;
    if (winner != null) {
      final winnerName = winner == PieceColor.white ? 'White' : 'Black';
      return '$winnerName won the match!';
    }
    return 'Game ended peacefully in a draw.';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1E232B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _isPlayerWinner
                    ? const Color(0xFF2ED573).withValues(alpha: 0.15)
                    : (_isDraw
                        ? const Color(0xFF45AAF2).withValues(alpha: 0.15)
                        : Colors.redAccent.withValues(alpha: 0.15)),
              ),
              child: Icon(
                _isPlayerWinner
                    ? Icons.emoji_events
                    : (_isDraw ? Icons.handshake : Icons.sentiment_dissatisfied),
                size: 54,
                color: _isPlayerWinner
                    ? const Color(0xFFF7B731)
                    : (_isDraw ? const Color(0xFF45AAF2) : Colors.redAccent),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _title,
              style: TextStyle(
                color: _isPlayerWinner
                    ? const Color(0xFF2ED573)
                    : (_isDraw ? Colors.white : Colors.redAccent),
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _subtitle,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // Rewards Breakdown Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF14181F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF2B323D)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Row(
                    children: [
                      const Text('🪙', style: TextStyle(fontSize: 14)),
                      const SizedBox(width: 4),
                      Text(
                        _coinsLabel,
                        style: const TextStyle(
                          color: Color(0xFFF7B731),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 16, color: Colors.white24),
                  Row(
                    children: [
                      const Text('⭐', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 4),
                      Text(
                        _xpLabel,
                        style: const TextStyle(
                          color: Color(0xFF2ED573),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 16, color: Colors.white24),
                  Text(
                    _ratingLabel,
                    style: TextStyle(
                      color: practiceReward != null
                          ? Colors.white70
                          : _isPlayerWinner ? const Color(0xFF2ED573) : (_isDraw ? Colors.white70 : Colors.redAccent),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onHome();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Color(0xFF4B6584)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Home'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onRematch();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2ED573),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Rematch',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            if (onUndo != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onUndo!();
                  },
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Undo Move & Review Mistake',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF7B731),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
