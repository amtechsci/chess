import 'dart:math';
import 'package:flutter/material.dart';
import '../engine/chess_piece.dart';
import '../models/elo_division.dart';
import 'piece_widget.dart';

class IsometricArenaWidget extends StatefulWidget {
  final int currentTrophies;
  final int? maxArenaTrophies;
  final String? arenaName;
  final double scale;

  const IsometricArenaWidget({
    super.key,
    this.currentTrophies = 1200,
    this.maxArenaTrophies,
    this.arenaName,
    this.scale = 1.0,
  });

  @override
  State<IsometricArenaWidget> createState() => _IsometricArenaWidgetState();
}

class _IsometricArenaWidgetState extends State<IsometricArenaWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      _animCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final division = EloDivision.getDivision(widget.currentTrophies);
    final displayName = widget.arenaName ?? division.name;
    final maxTrophies = widget.maxArenaTrophies ?? division.maxTrophies;
    final progress = EloDivision.getProgress(widget.currentTrophies);

    Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 3D Isometric Platform Stage
        SizedBox(
          width: 250,
          height: 165,
          child: AnimatedBuilder(
            animation: _animCtrl,
            builder: (context, _) {
              final floatOffset = sin(_animCtrl.value * 2 * pi) * 3;
              return Transform.translate(
                offset: Offset(0, floatOffset),
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Base Platform Painter
                    CustomPaint(
                      size: const Size(240, 150),
                      painter: _IsometricBoardPainter(),
                    ),

                    // Golden King Piece (Left / Center-Left)
                    Positioned(
                      top: 26,
                      left: 78,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFFD700).withValues(alpha: 0.45),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        // Drawn piece instead of a font symbol, so it looks the
                        // same on every phone and in the browser.
                        child: const PieceWidget(
                          piece: ChessPiece(type: PieceType.king, color: PieceColor.white),
                          size: 44,
                          fillColor: Color(0xFFFFD34D),
                          outlineColor: Color(0xFF7A5200),
                          detailColor: Color(0xFF7A5200),
                        ),
                      ),
                    ),

                    // Silver/White Knight Piece (Right / Center-Right)
                    Positioned(
                      top: 36,
                      right: 76,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00D2D3).withValues(alpha: 0.4),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const PieceWidget(
                          piece: ChessPiece(type: PieceType.knight, color: PieceColor.white),
                          size: 40,
                          fillColor: Color(0xFFE6EAEE),
                          outlineColor: Color(0xFF4A5560),
                          detailColor: Color(0xFF4A5560),
                        ),
                      ),
                    ),

                    // Floating sparkle particles
                    Positioned(
                      top: 14,
                      left: 45,
                      child: _buildSparkle(size: 8, color: const Color(0xFFFFD700)),
                    ),
                    Positioned(
                      top: 22,
                      right: 50,
                      child: _buildSparkle(size: 10, color: const Color(0xFF00D2D3)),
                    ),
                    Positioned(
                      bottom: 45,
                      left: 30,
                      child: _buildSparkle(size: 6, color: Colors.white70),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 4),

        // Elo Division Progress Pill Bar
        Container(
          width: 260,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF131C2D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: division.primaryColor.withValues(alpha: 0.6), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Division Icon Badge
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: division.accentColor.withValues(alpha: 0.15),
                  border: Border.all(color: division.accentColor, width: 1),
                ),
                child: Center(
                  child: Text(division.icon, style: const TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 8),

              // Progress info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${widget.currentTrophies}/$maxTrophies',
                              maxLines: 1,
                              style: TextStyle(
                                color: division.accentColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 6,
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: const Color(0xFF090D16),
                          valueColor: AlwaysStoppedAnimation<Color>(division.accentColor),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Division Tier Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: division.primaryColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  division.tierBadge,
                  style: TextStyle(color: division.accentColor, fontSize: 8, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.scale != 1.0) {
      return Transform.scale(
        scale: widget.scale,
        child: content,
      );
    }
    return content;
  }

  Widget _buildSparkle({required double size, required Color color}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(color: color, blurRadius: 6, spreadRadius: 1),
        ],
      ),
    );
  }
}

class _IsometricBoardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.44;
    final rx = size.width * 0.46;
    final ry = size.height * 0.28;
    final depth = size.height * 0.22;

    // Diamond points
    final top = Offset(cx, cy - ry);
    final right = Offset(cx + rx, cy);
    final bottom = Offset(cx, cy + ry);
    final left = Offset(cx - rx, cy);

    // 1. Shadow underneath
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    final shadowPath = Path()
      ..moveTo(left.dx, bottom.dy + depth * 0.8)
      ..lineTo(right.dx, bottom.dy + depth * 0.8)
      ..lineTo(bottom.dx, bottom.dy + depth + 14)
      ..close();
    canvas.drawPath(shadowPath, shadowPaint);

    // 2. 3D Left side extrusion
    final leftSidePath = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + depth)
      ..lineTo(left.dx, left.dy + depth)
      ..close();
    final leftSidePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3A2414), Color(0xFF22150B)],
      ).createShader(leftSidePath.getBounds());
    canvas.drawPath(leftSidePath, leftSidePaint);

    // 3. 3D Right side extrusion
    final rightSidePath = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + depth)
      ..lineTo(bottom.dx, bottom.dy + depth)
      ..close();
    final rightSidePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF28170C), Color(0xFF160D06)],
      ).createShader(rightSidePath.getBounds());
    canvas.drawPath(rightSidePath, rightSidePaint);

    // 4. Tournament Ribbons / Banners hanging on front
    // Red Banner on Left
    final redBanner = Path()
      ..moveTo(cx - rx * 0.55, cy + ry * 0.45)
      ..lineTo(cx - rx * 0.2, cy + ry * 0.8)
      ..lineTo(cx - rx * 0.2, cy + ry * 0.8 + depth * 0.9)
      ..lineTo(cx - rx * 0.38, cy + ry * 0.8 + depth * 0.72)
      ..lineTo(cx - rx * 0.55, cy + ry * 0.45 + depth * 0.9)
      ..close();
    final redPaint = Paint()..color = const Color(0xFFE74C3C);
    canvas.drawPath(redBanner, redPaint);

    // Blue Banner on Right
    final blueBanner = Path()
      ..moveTo(cx + rx * 0.2, cy + ry * 0.8)
      ..lineTo(cx + rx * 0.55, cy + ry * 0.45)
      ..lineTo(cx + rx * 0.55, cy + ry * 0.45 + depth * 0.9)
      ..lineTo(cx + rx * 0.38, cy + ry * 0.8 + depth * 0.72)
      ..lineTo(cx + rx * 0.2, cy + ry * 0.8 + depth * 0.9)
      ..close();
    final bluePaint = Paint()..color = const Color(0xFF3498DB);
    canvas.drawPath(blueBanner, bluePaint);

    // 5. Gold Rim Bevel around top board
    final rimPath = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    final rimPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawPath(rimPath, rimPaint);

    // 6. Draw 4x4 Checkered Diamond Surface
    const int n = 4;
    for (int i = 0; i < n; i++) {
      for (int j = 0; j < n; j++) {
        final isDark = (i + j) % 2 == 1;

        Offset getPt(double u, double v) {
          // u goes from top to right, v goes from top to left
          final pU = Offset(
            top.dx + (right.dx - top.dx) * u,
            top.dy + (right.dy - top.dy) * u,
          );
          final pV = Offset(
            (left.dx - top.dx) * v,
            (left.dy - top.dy) * v,
          );
          return Offset(pU.dx + pV.dx, pU.dy + pV.dy);
        }

        final p1 = getPt(i / n, j / n);
        final p2 = getPt((i + 1) / n, j / n);
        final p3 = getPt((i + 1) / n, (j + 1) / n);
        final p4 = getPt(i / n, (j + 1) / n);

        final sqPath = Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy)
          ..lineTo(p4.dx, p4.dy)
          ..close();

        final sqPaint = Paint()
          ..color = isDark ? const Color(0xFF2C394E) : const Color(0xFFE2E8F0);
        canvas.drawPath(sqPath, sqPaint);
      }
    }

    // 7. Corner Spotlights (Small metallic posts with glow)
    final postPaint = Paint()..color = const Color(0xFFFFD700);
    final glowPaint = Paint()
      ..color = const Color(0xFFFFD700).withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    void drawLight(Offset pt) {
      canvas.drawCircle(pt, 5, glowPaint);
      canvas.drawCircle(pt, 2.5, postPaint);
    }

    drawLight(Offset(top.dx, top.dy - 3));
    drawLight(Offset(left.dx - 3, left.dy));
    drawLight(Offset(right.dx + 3, right.dy));
    drawLight(Offset(bottom.dx, bottom.dy + 3));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
