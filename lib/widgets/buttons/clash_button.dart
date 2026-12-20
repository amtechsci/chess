import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/audio_service.dart';

enum ClashButtonStyle {
  gold,
  blue,
  green,
  ruby,
}

class ClashButton extends StatefulWidget {
  final String text;
  final String? subtitle;
  final Widget? icon;
  final ClashButtonStyle style;
  final VoidCallback? onPressed;
  final double height;
  final double? width;
  final double borderRadius;
  final double fontSize;
  final bool enabled;

  const ClashButton({
    super.key,
    required this.text,
    this.subtitle,
    this.icon,
    this.style = ClashButtonStyle.gold,
    this.onPressed,
    this.height = 52,
    this.width,
    this.borderRadius = 14,
    this.fontSize = 16,
    this.enabled = true,
  });

  @override
  State<ClashButton> createState() => _ClashButtonState();
}

class _ClashButtonState extends State<ClashButton> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails details) {
    if (!widget.enabled || widget.onPressed == null) return;
    setState(() => _isPressed = true);
    try {
      HapticFeedback.lightImpact();
      AudioService().playMove();
    } catch (_) {}
  }

  void _handleTapUp(TapUpDetails details) {
    if (!widget.enabled || widget.onPressed == null) return;
    setState(() => _isPressed = false);
    widget.onPressed?.call();
  }

  void _handleTapCancel() {
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  _ColorSet _getColorSet() {
    switch (widget.style) {
      case ClashButtonStyle.gold:
        return const _ColorSet(
          topHighlight: Color(0xFFFFF7A8),
          faceStart: Color(0xFFFFC72C),
          faceEnd: Color(0xFFFF8F00),
          bevelLip: Color(0xFFB25000),
          border: Color(0xFF4A2300),
          textColor: Colors.white,
          textShadow: Color(0xFF4A2300),
        );
      case ClashButtonStyle.blue:
        return const _ColorSet(
          topHighlight: Color(0xFFBAE6FD),
          faceStart: Color(0xFF38BDF8),
          faceEnd: Color(0xFF0284C7),
          bevelLip: Color(0xFF0369A1),
          border: Color(0xFF0C2461),
          textColor: Colors.white,
          textShadow: Color(0xFF034166),
        );
      case ClashButtonStyle.green:
        return const _ColorSet(
          topHighlight: Color(0xFFBBF7D0),
          faceStart: Color(0xFF4ADE80),
          faceEnd: Color(0xFF16A34A),
          bevelLip: Color(0xFF15803D),
          border: Color(0xFF052E16),
          textColor: Colors.white,
          textShadow: Color(0xFF0B4619),
        );
      case ClashButtonStyle.ruby:
        return const _ColorSet(
          topHighlight: Color(0xFFFECDD3),
          faceStart: Color(0xFFFB7185),
          faceEnd: Color(0xFFE11D48),
          bevelLip: Color(0xFF9F1239),
          border: Color(0xFF4C0519),
          textColor: Colors.white,
          textShadow: Color(0xFF4C0519),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _getColorSet();
    final effectiveHeight = widget.height;
    const double bevelDepth = 5.0;
    final double pressOffset = _isPressed ? 4.0 : 0.0;

    return GestureDetector(
      onTapDown: widget.enabled && widget.onPressed != null ? _handleTapDown : null,
      onTapUp: widget.enabled && widget.onPressed != null ? _handleTapUp : null,
      onTapCancel: _handleTapCancel,
      child: Opacity(
        opacity: widget.enabled && widget.onPressed != null ? 1.0 : 0.5,
        child: SizedBox(
          width: widget.width,
          height: effectiveHeight + bevelDepth,
          child: Stack(
            children: [
              // Bottom 3D Bevel Lip & Shadow
              Positioned(
                top: bevelDepth,
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.bevelLip,
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    border: Border.all(color: colors.border, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 6,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),

              // Top Face with Gradient & Specular Top Highlight
              Positioned(
                top: pressOffset,
                left: 0,
                right: 0,
                height: effectiveHeight,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [colors.faceStart, colors.faceEnd],
                    ),
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    border: Border.all(color: colors.border, width: 2),
                  ),
                  child: Stack(
                    children: [
                      // Specular top highlight line
                      Positioned(
                        top: 2,
                        left: 8,
                        right: 8,
                        height: 2.5,
                        child: Container(
                          decoration: BoxDecoration(
                            color: colors.topHighlight.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Content: Icon + Text + Subtitle
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.icon != null) ...[
                                widget.icon!,
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.text,
                                      style: TextStyle(
                                        color: colors.textColor,
                                        fontSize: widget.fontSize,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.6,
                                        shadows: [
                                          Shadow(
                                            color: colors.textShadow,
                                            offset: const Offset(0, 2),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (widget.subtitle != null) ...[
                                      const SizedBox(height: 1),
                                      Text(
                                        widget.subtitle!,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.9),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSet {
  final Color topHighlight;
  final Color faceStart;
  final Color faceEnd;
  final Color bevelLip;
  final Color border;
  final Color textColor;
  final Color textShadow;

  const _ColorSet({
    required this.topHighlight,
    required this.faceStart,
    required this.faceEnd,
    required this.bevelLip,
    required this.border,
    required this.textColor,
    required this.textShadow,
  });
}
