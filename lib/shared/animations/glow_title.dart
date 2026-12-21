import 'package:flutter/material.dart';

import 'package:chuphinh/shared/animations/ambient_loop.dart';

class EmbossGlowTitle extends StatefulWidget {
  final String text;
  final double fontSize;

  /// false: glow cố định, không tạo controller (dùng khi màn cha tự animate).
  final bool animate;

  const EmbossGlowTitle({
    super.key,
    required this.text,
    this.fontSize = 26, // default size nếu không truyền
    this.animate = true,
  });

  @override
  State<EmbossGlowTitle> createState() => _EmbossGlowTitleState();
}

class _EmbossGlowTitleState extends State<EmbossGlowTitle>
    with AmbientLoopStateMixin {
  static const _staticGlow = 10.0;
  static const _maxGlow = 28.0;

  /// Nhịp chung ~30fps (xem [AmbientClock]).
  late final AmbientLoop _loop = ambientLoop(
    const Duration(seconds: 3),
    reverse: true,
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return _buildText(_staticGlow);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _loop,
        builder: (_, __) => _buildText(
          _staticGlow +
              (_maxGlow - _staticGlow) *
                  Curves.easeInOutSine.transform(_loop.value),
        ),
      ),
    );
  }

  Widget _buildText(double glow) {
    return Text(
      widget.text,
      style: TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.5,
        color: Colors.white,
        shadows: [
          Shadow(
            offset: Offset(-1, -1),
            color: Color(0xFF4F8CFF),
          ), // trên trái
          Shadow(
            offset: Offset(1, -1),
            color: Color(0xFF4F8CFF),
          ), // trên phải
          Shadow(
            offset: Offset(-1, 1),
            color: Color(0xFF4F8CFF),
          ), // dưới trái
          Shadow(
            offset: Offset(1, 1),
            color: Color(0xFF4F8CFF),
          ), // dưới phải
          // Glow (động khi animate = true)
          Shadow(
            blurRadius: glow,
            color: Color(0xFF4F8CFF).withValues(alpha: 0.8),
          ),
          Shadow(
            blurRadius: glow * 1.5,
            color: Color(0xFF4F8CFF).withValues(alpha: 0.4),
          ),

          // Bóng đổ dưới
          Shadow(
            offset: Offset(0, 3),
            blurRadius: 6,
            color: Colors.black.withValues(alpha: 0.6),
          ),
        ],
      ),
    );
  }
}
