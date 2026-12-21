import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:chuphinh/shared/animations/ambient_loop.dart';
import 'package:chuphinh/shared/animations/radar_icon.dart';

class AnimatedGlassActionButton extends StatefulWidget {
  final VoidCallback? onTap;
  final IconData icon;
  final Color iconColor;
  final Color? backgroundColor;
  final double size;
  final EdgeInsets padding;
  final bool enabled;

  /// animation control
  final bool autoAnimate; // tự động chạy
  final Duration duration;

  const AnimatedGlassActionButton({
    super.key,
    required this.icon,
    this.onTap,
    this.iconColor = const Color(0xFFCBD5E1),
    this.backgroundColor,
    this.size = 22,
    this.padding = const EdgeInsets.all(6),
    this.enabled = true,
    this.autoAnimate = true,
    this.duration = const Duration(milliseconds: 1200),
  });

  @override
  State<AnimatedGlassActionButton> createState() =>
      _AnimatedGlassActionButtonState();
}

class _AnimatedGlassActionButtonState extends State<AnimatedGlassActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _rotate;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(vsync: this, duration: widget.duration);

    _scale = Tween<double>(
      begin: 1.0,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));

    _rotate = Tween<double>(
      begin: -0.06,
      end: 0.06,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));

    if (widget.autoAnimate && widget.enabled) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedGlassActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!widget.enabled || !widget.autoAnimate) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color:
                widget.backgroundColor ??
                Colors.white.withValues(alpha: widget.enabled ? 0.08 : 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          padding: const EdgeInsets.all(8),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) {
              return Transform.rotate(
                angle: _rotate.value,
                child: Transform.scale(
                  scale: _scale.value,
                  child: Icon(
                    widget.icon,
                    size: widget.size,
                    color: widget.enabled
                        ? widget.iconColor
                        : widget.iconColor.withValues(alpha: 0.4),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Nút quét QR ở màn home: viền có vệt sáng chạy + vạch quét trên icon.
///
/// Không BackdropFilter: nút nằm trên nền có hạt chuyển động nên blur phải
/// tính lại mỗi frame (rất nặng trên Flutter Web). Animation chạy theo
/// [AmbientClock] (~30fps) và chỉ repaint lớp viền, không rebuild cây con.
class QrScanGlassButton extends StatefulWidget {
  final VoidCallback? onTap;
  final bool enabled;

  /// UI
  final EdgeInsets padding;
  final double radius;
  final double iconSize;
  final double innerPadding;

  final Color iconColor;
  final Color? backgroundColor;

  /// Scan line
  final Color lineColor;
  final Duration duration;

  /// Nhịp dùng chung (12s) của màn cha. Có giá trị -> vẽ vạch quét
  /// mảnh bằng [ScanLinePainter].
  final Animation<double>? scanAnimation;

  /// Border animation
  final Color borderColor;
  final double borderWidth;

  const QrScanGlassButton({
    super.key,
    required this.onTap,
    this.enabled = true,
    this.padding = const EdgeInsets.all(6),
    this.radius = 14,
    this.iconSize = 40,
    this.innerPadding = 10,
    this.iconColor = const Color(0xFFCBD5E1),
    this.backgroundColor,
    this.lineColor = const Color(0xFF7CF8D6),
    this.duration = const Duration(milliseconds: 1400),
    this.scanAnimation,
    this.borderColor = const Color(0xFF7CF8D6),
    this.borderWidth = 1.4,
  });

  @override
  State<QrScanGlassButton> createState() => _QrScanGlassButtonState();
}

class _QrScanGlassButtonState extends State<QrScanGlassButton>
    with AmbientLoopStateMixin {
  late final AmbientLoop _border = ambientLoop(widget.duration, reverse: true);

  @override
  Widget build(BuildContext context) {
    // Nền đậm hơn một chút để bù cho việc bỏ blur.
    final bg =
        widget.backgroundColor ??
        Colors.white.withValues(alpha: widget.enabled ? 0.12 : 0.05);

    return Padding(
      padding: widget.padding,
      child: InkWell(
        borderRadius: BorderRadius.circular(widget.radius),
        onTap: widget.enabled ? widget.onTap : null,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _AnimatedBorderPainter(
              animation: widget.enabled ? _border : null,
              radius: widget.radius,
              borderWidth: widget.borderWidth,
              color: widget.borderColor,
              enabled: widget.enabled,
            ),
            child: Container(
              padding: EdgeInsets.all(widget.innerPadding),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
              child: SizedBox(
                width: widget.iconSize,
                height: widget.iconSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_rounded,
                      size: widget.iconSize,
                      color: widget.enabled
                          ? widget.iconColor
                          : widget.iconColor.withValues(alpha: 0.4),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: ScanLinePainter(
                            animation: widget.scanAnimation ?? _border,
                            color: widget.enabled
                                ? widget.lineColor
                                : widget.lineColor.withValues(alpha: 0.35),
                            cycles: widget.scanAnimation == null ? 1 : 6,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBorderPainter extends CustomPainter {
  /// 0..1 (ping-pong). null: viền tĩnh.
  final Animation<double>? animation;
  final double radius;
  final double borderWidth;
  final Color color;
  final bool enabled;

  _AnimatedBorderPainter({
    required this.animation,
    required this.radius,
    required this.borderWidth,
    required this.color,
    required this.enabled,
  }) : super(repaint: animation);

  final Paint _basePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _glowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation?.value ?? 0;
    final c = color.withValues(alpha: 1);

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );

    // 1) border nền
    _basePaint
      ..strokeWidth = borderWidth
      ..color = c.withValues(alpha: enabled ? 0.35 : 0.18);
    canvas.drawRRect(rrect, _basePaint);

    if (!enabled) return;

    // 2) highlight chạy quanh viền (sweep gradient)
    final sweep = SweepGradient(
      transform: GradientRotation(math.pi * 2 * t),
      colors: [Colors.transparent, c, c, c, Colors.transparent],
      stops: const [0.0, 0.44, 0.50, 0.56, 1.0],
    );

    _glowPaint
      ..strokeWidth = borderWidth * 0.9
      ..shader = sweep.createShader(Offset.zero & size);

    canvas.drawRRect(rrect.deflate(borderWidth / 2), _glowPaint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedBorderPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.radius != radius ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.color != color ||
        oldDelegate.enabled != enabled;
  }
}