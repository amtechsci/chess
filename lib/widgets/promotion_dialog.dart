import 'package:flutter/material.dart';
import '../engine/chess_piece.dart';
import 'piece_widget.dart';

class PromotionDialog extends StatelessWidget {
  final PieceColor color;

  const PromotionDialog({super.key, required this.color});

  static Future<PieceType?> show(BuildContext context, PieceColor color) {
    return showDialog<PieceType>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PromotionDialog(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pieces = [
      PieceType.queen,
      PieceType.knight,
      PieceType.rook,
      PieceType.bishop,
    ];

    return Dialog(
      backgroundColor: const Color(0xFF1E232B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pawn Promotion',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose a piece to promote your pawn:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: pieces.map((type) {
                return InkWell(
                  onTap: () => Navigator.of(context).pop(type),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B323D),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF45AAF2), width: 1.5),
                    ),
                    child: PieceWidget(
                      piece: ChessPiece(type: type, color: color),
                      size: 50,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
