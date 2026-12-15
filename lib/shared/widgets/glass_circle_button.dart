import 'package:flutter/material.dart';

/// Nút tròn kiểu kính đặt trên khung camera.
///
/// Không dùng BackdropFilter: trên Flutter Web, <video> của camera là
/// HtmlElementView nên blur không áp được lên hình camera (nhìn y như không
/// blur), nhưng vẫn tốn 1 lớp blur mỗi frame cho mỗi nút. Gradient + viền
/// giữ nguyên cảm giác kính.
class GlassCircleButton extends StatelessWidget {
  final double size;
  final Widget? child;
  final bool showProgress;
  final VoidCallback? onTap;

  const GlassCircleButton({
    super.key,
    required this.size,
    this.child,
    this.showProgress = false,
    this.onTap,
  });

  static final _glass = BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: 0.35),
        Colors.white.withValues(alpha: 0.10),
      ],
    ),
  );

  static final _highlight = BoxDecoration(
    shape: BoxShape.circle,
    gradient: RadialGradient(
      center: const Alignment(-0.4, -0.4),
      radius: 1.1,
      colors: [Colors.white.withValues(alpha: 0.35), Colors.transparent],
    ),
    border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.5),
  );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: showProgress ? null : onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: _glass,
          child: DecoratedBox(
            decoration: _highlight,
            child: Center(
              child: showProgress
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Colors.white,
                      ),
                    )
                  : child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
