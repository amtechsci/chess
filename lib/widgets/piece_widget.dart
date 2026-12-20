import 'package:flutter/material.dart';
import '../engine/chess_piece.dart';

class PieceWidget extends StatelessWidget {
  final ChessPiece piece;
  final double size;

  const PieceWidget({
    super.key,
    required this.piece,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PiecePainter(piece: piece),
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  final ChessPiece piece;

  _PiecePainter({required this.piece});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fillPaint = Paint()
      ..color = piece.isWhite ? const Color(0xFFFAFAFA) : const Color(0xFF262626)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = piece.isWhite ? const Color(0xFF222222) : const Color(0xFFD4D4D4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.04
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final accentPaint = Paint()
      ..color = piece.isWhite ? const Color(0x66222222) : const Color(0x66FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..strokeCap = StrokeCap.round;

    switch (piece.type) {
      case PieceType.pawn:
        _drawPawn(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
      case PieceType.knight:
        _drawKnight(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
      case PieceType.bishop:
        _drawBishop(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
      case PieceType.rook:
        _drawRook(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
      case PieceType.queen:
        _drawQueen(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
      case PieceType.king:
        _drawKing(canvas, w, h, fillPaint, strokePaint, accentPaint);
        break;
    }
  }

  void _drawPawn(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Base
    path.moveTo(w * 0.25, h * 0.85);
    path.lineTo(w * 0.75, h * 0.85);
    path.quadraticBezierTo(w * 0.70, h * 0.70, w * 0.60, h * 0.60);
    // Neck collar
    path.lineTo(w * 0.62, h * 0.50);
    path.lineTo(w * 0.38, h * 0.50);
    path.lineTo(w * 0.40, h * 0.60);
    path.quadraticBezierTo(w * 0.30, h * 0.70, w * 0.25, h * 0.85);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Head sphere
    canvas.drawCircle(Offset(w * 0.5, h * 0.32), w * 0.18, fill);
    canvas.drawCircle(Offset(w * 0.5, h * 0.32), w * 0.18, stroke);

    // Base line
    canvas.drawLine(Offset(w * 0.22, h * 0.85), Offset(w * 0.78, h * 0.85), stroke);
  }

  void _drawKnight(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Knight horse silhouette
    path.moveTo(w * 0.22, h * 0.85);
    path.lineTo(w * 0.78, h * 0.85);
    path.lineTo(w * 0.75, h * 0.78);
    path.quadraticBezierTo(w * 0.75, h * 0.55, w * 0.65, h * 0.40);
    // Ear
    path.lineTo(w * 0.62, h * 0.18);
    path.lineTo(w * 0.52, h * 0.25);
    // Forehead and snout
    path.lineTo(w * 0.35, h * 0.32);
    path.quadraticBezierTo(w * 0.20, h * 0.42, w * 0.22, h * 0.55);
    path.lineTo(w * 0.32, h * 0.55);
    // Jaw to chest
    path.quadraticBezierTo(w * 0.45, h * 0.52, w * 0.40, h * 0.65);
    path.lineTo(w * 0.25, h * 0.78);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Eye
    canvas.drawCircle(Offset(w * 0.45, h * 0.35), w * 0.03, stroke);
    // Mane detail
    canvas.drawLine(Offset(w * 0.58, h * 0.30), Offset(w * 0.65, h * 0.45), accent);
    // Base line
    canvas.drawLine(Offset(w * 0.18, h * 0.85), Offset(w * 0.82, h * 0.85), stroke);
  }

  void _drawBishop(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Base
    path.moveTo(w * 0.25, h * 0.85);
    path.lineTo(w * 0.75, h * 0.85);
    path.quadraticBezierTo(w * 0.70, h * 0.68, w * 0.62, h * 0.58);
    // Bishop miter body
    path.quadraticBezierTo(w * 0.72, h * 0.45, w * 0.65, h * 0.28);
    path.quadraticBezierTo(w * 0.50, h * 0.16, w * 0.35, h * 0.28);
    path.quadraticBezierTo(w * 0.28, h * 0.45, w * 0.38, h * 0.58);
    path.quadraticBezierTo(w * 0.30, h * 0.68, w * 0.25, h * 0.85);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Top cross/orb
    canvas.drawCircle(Offset(w * 0.5, h * 0.16), w * 0.05, fill);
    canvas.drawCircle(Offset(w * 0.5, h * 0.16), w * 0.05, stroke);

    // Bishop slit cut
    canvas.drawLine(Offset(w * 0.42, h * 0.30), Offset(w * 0.58, h * 0.42), stroke);
    // Base line
    canvas.drawLine(Offset(w * 0.20, h * 0.85), Offset(w * 0.80, h * 0.85), stroke);
  }

  void _drawRook(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Castle base & tower body
    path.moveTo(w * 0.22, h * 0.85);
    path.lineTo(w * 0.78, h * 0.85);
    path.lineTo(w * 0.73, h * 0.75);
    path.lineTo(w * 0.68, h * 0.42);
    // Battlements
    path.lineTo(w * 0.76, h * 0.40);
    path.lineTo(w * 0.76, h * 0.22);
    path.lineTo(w * 0.63, h * 0.22);
    path.lineTo(w * 0.63, h * 0.28);
    path.lineTo(w * 0.54, h * 0.28);
    path.lineTo(w * 0.54, h * 0.22);
    path.lineTo(w * 0.46, h * 0.22);
    path.lineTo(w * 0.46, h * 0.28);
    path.lineTo(w * 0.37, h * 0.28);
    path.lineTo(w * 0.37, h * 0.22);
    path.lineTo(w * 0.24, h * 0.22);
    path.lineTo(w * 0.24, h * 0.40);
    path.lineTo(w * 0.32, h * 0.42);
    path.lineTo(w * 0.27, h * 0.75);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Decorative horizontal grooves
    canvas.drawLine(Offset(w * 0.30, h * 0.42), Offset(w * 0.70, h * 0.42), stroke);
    canvas.drawLine(Offset(w * 0.28, h * 0.75), Offset(w * 0.72, h * 0.75), stroke);
    // Base line
    canvas.drawLine(Offset(w * 0.18, h * 0.85), Offset(w * 0.82, h * 0.85), stroke);
  }

  void _drawQueen(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Base
    path.moveTo(w * 0.20, h * 0.85);
    path.lineTo(w * 0.80, h * 0.85);
    path.lineTo(w * 0.74, h * 0.75);
    path.quadraticBezierTo(w * 0.66, h * 0.55, w * 0.60, h * 0.45);
    // Crown tips
    path.lineTo(w * 0.82, h * 0.28); // Rightmost tip
    path.lineTo(w * 0.66, h * 0.36);
    path.lineTo(w * 0.65, h * 0.20); // Mid-right tip
    path.lineTo(w * 0.54, h * 0.34);
    path.lineTo(w * 0.50, h * 0.18); // Center tip
    path.lineTo(w * 0.46, h * 0.34);
    path.lineTo(w * 0.35, h * 0.20); // Mid-left tip
    path.lineTo(w * 0.34, h * 0.36);
    path.lineTo(w * 0.18, h * 0.28); // Leftmost tip
    path.lineTo(w * 0.40, h * 0.45);
    path.quadraticBezierTo(w * 0.34, h * 0.55, w * 0.26, h * 0.75);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Little crown pearls
    final pearls = [
      Offset(w * 0.18, h * 0.28),
      Offset(w * 0.35, h * 0.20),
      Offset(w * 0.50, h * 0.18),
      Offset(w * 0.65, h * 0.20),
      Offset(w * 0.82, h * 0.28),
    ];
    for (final p in pearls) {
      canvas.drawCircle(p, w * 0.035, fill);
      canvas.drawCircle(p, w * 0.035, stroke);
    }

    // Base line
    canvas.drawLine(Offset(w * 0.16, h * 0.85), Offset(w * 0.84, h * 0.85), stroke);
  }

  void _drawKing(Canvas canvas, double w, double h, Paint fill, Paint stroke, Paint accent) {
    final path = Path();
    // Base
    path.moveTo(w * 0.20, h * 0.85);
    path.lineTo(w * 0.80, h * 0.85);
    path.lineTo(w * 0.74, h * 0.75);
    path.quadraticBezierTo(w * 0.66, h * 0.55, w * 0.64, h * 0.45);
    // Robe / Crown rim
    path.quadraticBezierTo(w * 0.78, h * 0.35, w * 0.68, h * 0.25);
    path.lineTo(w * 0.50, h * 0.30);
    path.lineTo(w * 0.32, h * 0.25);
    path.quadraticBezierTo(w * 0.22, h * 0.35, w * 0.36, h * 0.45);
    path.quadraticBezierTo(w * 0.34, h * 0.55, w * 0.26, h * 0.75);
    path.close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);

    // Cross atop crown
    // Vertical post
    canvas.drawLine(Offset(w * 0.5, h * 0.12), Offset(w * 0.5, h * 0.25), stroke);
    // Horizontal crossbeam
    canvas.drawLine(Offset(w * 0.42, h * 0.17), Offset(w * 0.58, h * 0.17), stroke);

    // Crown accent band
    canvas.drawLine(Offset(w * 0.32, h * 0.45), Offset(w * 0.68, h * 0.45), stroke);
    // Base line
    canvas.drawLine(Offset(w * 0.16, h * 0.85), Offset(w * 0.84, h * 0.85), stroke);
  }

  @override
  bool shouldRepaint(covariant _PiecePainter oldDelegate) {
    return oldDelegate.piece != piece;
  }
}
