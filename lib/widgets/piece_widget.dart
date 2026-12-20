import 'package:flutter/material.dart';
import '../engine/chess_piece.dart';

/// Draws a chess piece in a Staunton style.
///
/// The artwork is vector paths in a 45 x 45 box, so pieces stay sharp at any
/// size, from the 14 px captured-piece row to a full-screen board.
class PieceWidget extends StatelessWidget {
  final ChessPiece piece;
  final double size;

  /// Optional colours for special looks (for example a gold king on the home
  /// arena). When null, the standard white or black palette is used.
  final Color? fillColor;
  final Color? outlineColor;
  final Color? detailColor;

  /// Draws a soft shadow under the piece so it sits on the square.
  final bool showShadow;

  const PieceWidget({
    super.key,
    required this.piece,
    this.size = 48,
    this.fillColor,
    this.outlineColor,
    this.detailColor,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PiecePainter(
          piece: piece,
          fillColor: fillColor,
          outlineColor: outlineColor,
          detailColor: detailColor,
          showShadow: showShadow && size >= 20,
        ),
      ),
    );
  }
}

enum _LayerKind { body, circle, dot, detail }

class _Layer {
  final _LayerKind kind;
  final String? path;
  final double cx;
  final double cy;
  final double r;

  const _Layer.body(this.path)
      : kind = _LayerKind.body,
        cx = 0,
        cy = 0,
        r = 0;
  const _Layer.detail(this.path)
      : kind = _LayerKind.detail,
        cx = 0,
        cy = 0,
        r = 0;
  const _Layer.circle(this.cx, this.cy, this.r)
      : kind = _LayerKind.circle,
        path = null;
  const _Layer.dot(this.cx, this.cy, this.r)
      : kind = _LayerKind.dot,
        path = null;
}

const String _base =
    'M 9.5 39.5 C 9.5 37.3 11 36 13 36 L 32 36 C 34 36 35.5 37.3 35.5 39.5 Z';

const Map<PieceType, List<_Layer>> _artwork = {
  PieceType.pawn: [
    _Layer.body('M 12.5 39.5 C 12.5 37.6 13.8 36.4 15.5 36.4 L 29.5 36.4 C 31.2 36.4 32.5 37.6 32.5 39.5 Z'),
    _Layer.body('M 15 36.4 C 15.8 31.5 18.3 28.6 19.8 25.8 L 25.2 25.8 C 26.7 28.6 29.2 31.5 30 36.4 Z'),
    _Layer.body('M 16.8 26.2 C 16.8 23.6 28.2 23.6 28.2 26.2 C 28.2 27.4 16.8 27.4 16.8 26.2 Z'),
    _Layer.circle(22.5, 18.2, 5.6),
  ],
  PieceType.rook: [
    _Layer.body(_base),
    _Layer.body('M 12 36 L 12 33 L 33 33 L 33 36 Z'),
    _Layer.body('M 14 33 L 15.2 19.5 L 29.8 19.5 L 31 33 Z'),
    _Layer.body('M 13.5 19.5 L 12.5 16.5 L 32.5 16.5 L 31.5 19.5 Z'),
    _Layer.body(
        'M 12.5 16.5 L 12.5 10 L 16.8 10 L 16.8 12.8 L 20.4 12.8 L 20.4 10 L 24.6 10 L 24.6 12.8 L 28.2 12.8 L 28.2 10 L 32.5 10 L 32.5 16.5 Z'),
  ],
  PieceType.bishop: [
    _Layer.body(_base),
    _Layer.body('M 15.5 36 C 17.2 33 18.4 30.5 18.8 27.6 L 26.2 27.6 C 26.6 30.5 27.8 33 29.5 36 Z'),
    _Layer.body('M 16.3 27.8 C 16.3 25.6 28.7 25.6 28.7 27.8 C 28.7 29.4 16.3 29.4 16.3 27.8 Z'),
    _Layer.body('M 17.2 26 C 14.2 22 14.8 17 22.5 10.6 C 30.2 17 30.8 22 27.8 26 C 24.5 27.1 20.5 27.1 17.2 26 Z'),
    _Layer.circle(22.5, 8.4, 2.3),
    _Layer.detail('M 25.2 14.6 L 20.6 20.6'),
  ],
  PieceType.knight: [
    _Layer.body(_base),
    _Layer.body(
        'M 13.2 36 L 32.6 36 C 33.8 28 33.2 20.5 28.8 14 L 27 7 L 23.4 10.4 C 18.4 10.8 13.8 14.6 11.6 19.6 C 10.1 22.6 9.6 24.6 10.6 25.9 C 11.6 27.3 14.1 27.3 15.9 26.1 C 17.6 25.1 19.4 24.5 21.2 24.3 C 17.4 28.4 14.3 31.6 13.2 36 Z'),
    _Layer.dot(19.4, 15.6, 1.25),
    _Layer.dot(12.3, 23.4, 0.75),
    _Layer.detail('M 29.8 16.5 C 31.4 22 31.6 28 31 34'),
  ],
  PieceType.queen: [
    _Layer.body(_base),
    _Layer.body(
        'M 13.2 36 C 15.2 31.5 16.2 27.5 15.4 22.6 L 11 13.6 L 16.4 18.6 L 17.6 11 L 20.6 18 L 22.5 9.8 L 24.4 18 L 27.4 11 L 28.6 18.6 L 34 13.6 L 29.6 22.6 C 28.8 27.5 29.8 31.5 31.8 36 Z'),
    _Layer.circle(11, 12.6, 2.1),
    _Layer.circle(17.6, 10, 2.1),
    _Layer.circle(22.5, 8.6, 2.1),
    _Layer.circle(27.4, 10, 2.1),
    _Layer.circle(34, 12.6, 2.1),
    _Layer.detail('M 15.6 23.4 C 20 21.8 25 21.8 29.4 23.4'),
    _Layer.detail('M 14.6 32 C 19.8 30.4 25.2 30.4 30.4 32'),
  ],
  PieceType.king: [
    _Layer.body(_base),
    _Layer.body(
        'M 21.3 5 L 23.7 5 L 23.7 7.6 L 26.2 7.6 L 26.2 10 L 23.7 10 L 23.7 14 L 21.3 14 L 21.3 10 L 18.8 10 L 18.8 7.6 L 21.3 7.6 Z'),
    _Layer.body(
        'M 13.2 36 C 14.8 31.5 15.8 28 15.2 25 C 9 22.2 9.8 14.8 16 15.2 C 19.2 15.6 21.2 18 22.5 21 C 23.8 18 25.8 15.6 29 15.2 C 35.2 14.8 36 22.2 29.8 25 C 29.2 28 30.2 31.5 31.8 36 Z'),
    _Layer.body('M 22.5 21.5 C 20.2 18 20.6 14.6 22.5 13.6 C 24.4 14.6 24.8 18 22.5 21.5 Z'),
    _Layer.detail('M 15.2 25 C 19.8 23.2 25.2 23.2 29.8 25'),
    _Layer.detail('M 14.6 32 C 19.8 30.4 25.2 30.4 30.4 32'),
  ],
};

/// Parses the small path language used above (absolute M, L, C and Z).
Path _parsePath(String data) {
  final tokens = RegExp(r'[MLCZ]|-?\d+(?:\.\d+)?').allMatches(data).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  String? command;
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    final t = tokens[i];
    if (t == 'M' || t == 'L' || t == 'C' || t == 'Z') {
      command = t;
      i++;
      if (command == 'Z') {
        path.close();
        continue;
      }
    }
    switch (command) {
      case 'M':
        path.moveTo(next(), next());
        command = 'L';
        break;
      case 'L':
        path.lineTo(next(), next());
        break;
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
        break;
      default:
        i++;
    }
  }
  return path;
}

final Map<String, Path> _pathCache = {};
Path _cachedPath(String data) => _pathCache.putIfAbsent(data, () => _parsePath(data));

class _PiecePainter extends CustomPainter {
  final ChessPiece piece;
  final Color? fillColor;
  final Color? outlineColor;
  final Color? detailColor;
  final bool showShadow;

  _PiecePainter({
    required this.piece,
    this.fillColor,
    this.outlineColor,
    this.detailColor,
    required this.showShadow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 45.0;
    final isWhite = piece.isWhite;

    final baseFill = fillColor ?? (isWhite ? const Color(0xFFFAF8F2) : const Color(0xFF3A3A40));
    final outline = outlineColor ?? (isWhite ? const Color(0xFF1E1E1E) : const Color(0xFF0A0A0C));
    final detail = detailColor ?? (isWhite ? const Color(0xFF1E1E1E) : const Color(0xFFE1E1E1));

    // Soft contact shadow under the base.
    if (showShadow) {
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.035);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.885),
          width: size.width * 0.62,
          height: size.height * 0.08,
        ),
        shadowPaint,
      );
    }

    canvas.save();
    canvas.scale(scale);

    // Light from the top left: a gentle gradient gives the pieces depth.
    final highlight = Color.lerp(baseFill, Colors.white, isWhite ? 0.6 : 0.22)!;
    final shade = Color.lerp(baseFill, Colors.black, isWhite ? 0.14 : 0.45)!;
    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [highlight, baseFill, shade],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(const Rect.fromLTWH(5, 4, 35, 37));

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final detailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = detail
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = detail;

    final layers = _artwork[piece.type]!;

    // Dark pieces get a faint light rim so they stay readable on dark squares,
    // dark boards and the dark player cards.
    if (!isWhite && outlineColor == null) {
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white.withValues(alpha: 0.42)
        ..strokeWidth = 3.4
        ..strokeJoin = StrokeJoin.round;
      for (final layer in layers) {
        if (layer.kind == _LayerKind.body) {
          canvas.drawPath(_cachedPath(layer.path!), rimPaint);
        } else if (layer.kind == _LayerKind.circle) {
          canvas.drawCircle(Offset(layer.cx, layer.cy), layer.r, rimPaint);
        }
      }
    }

    for (final layer in layers) {
      switch (layer.kind) {
        case _LayerKind.body:
          final path = _cachedPath(layer.path!);
          canvas.drawPath(path, fillPaint);
          canvas.drawPath(path, outlinePaint);
          break;
        case _LayerKind.circle:
          final c = Offset(layer.cx, layer.cy);
          canvas.drawCircle(c, layer.r, fillPaint);
          canvas.drawCircle(c, layer.r, outlinePaint);
          break;
        case _LayerKind.dot:
          canvas.drawCircle(Offset(layer.cx, layer.cy), layer.r, dotPaint);
          break;
        case _LayerKind.detail:
          canvas.drawPath(_cachedPath(layer.path!), detailPaint);
          break;
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PiecePainter oldDelegate) {
    return oldDelegate.piece.type != piece.type ||
        oldDelegate.piece.color != piece.color ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.detailColor != detailColor ||
        oldDelegate.showShadow != showShadow;
  }
}
